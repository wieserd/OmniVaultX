import Foundation

public enum DatabaseBackupTier: String, CaseIterable, Sendable {
    case hourly
    case tenMinute
    case manual

    public var filePrefix: String {
        switch self {
        case .hourly: return "omnivaultx_hourly_"
        case .tenMinute: return "omnivaultx_10min_"
        case .manual: return "omnivaultx_manual_"
        }
    }

    public var maxRetained: Int {
        switch self {
        case .hourly: return 1
        case .tenMinute: return 2
        case .manual: return 10
        }
    }

    public var intervalSeconds: TimeInterval {
        switch self {
        case .hourly: return 3600
        case .tenMinute: return 600
        case .manual: return 0
        }
    }
}

public struct DatabaseBackupResult: Sendable {
    public let url: URL
    public let tier: DatabaseBackupTier
    public let createdAt: Date
    public let prunedCount: Int

    public init(url: URL, tier: DatabaseBackupTier, createdAt: Date, prunedCount: Int) {
        self.url = url
        self.tier = tier
        self.createdAt = createdAt
        self.prunedCount = prunedCount
    }
}

public struct DatabaseBackupInventory: Sendable {
    public let hourly: [URL]
    public let tenMinute: [URL]
    public let manual: [URL]

    public var totalCount: Int {
        hourly.count + tenMinute.count + manual.count
    }

    public init(hourly: [URL] = [], tenMinute: [URL] = [], manual: [URL] = []) {
        self.hourly = hourly
        self.tenMinute = tenMinute
        self.manual = manual
    }
}

public enum DatabaseBackupEngine {
    public static func formattedTimestamp(for date: Date = Date()) -> String {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = TimeZone.current
        fmt.dateFormat = "yyyyMMdd_HHmmss_SSS"
        return fmt.string(from: date)
    }

    public static func uniqueFileURL(in directory: URL, preferredFilename: String) -> URL {
        let fm = FileManager.default
        let candidate = directory.appendingPathComponent(preferredFilename)
        if !fm.fileExists(atPath: candidate.path) {
            return candidate
        }
        let base = (preferredFilename as NSString).deletingPathExtension
        let ext = (preferredFilename as NSString).pathExtension
        for idx in 1...999 {
            let suffix = String(format: "_%02d", idx)
            let name = ext.isEmpty ? "\(base)\(suffix)" : "\(base)\(suffix).\(ext)"
            let url = directory.appendingPathComponent(name)
            if !fm.fileExists(atPath: url.path) {
                return url
            }
        }
        return directory.appendingPathComponent("\(base)_\(UUID().uuidString).\(ext)")
    }

    @discardableResult
    public static func performBackup(
        repository: VaultRepository,
        folderURL: URL,
        tier: DatabaseBackupTier,
        now: Date = Date()
    ) throws -> DatabaseBackupResult {
        let fm = FileManager.default
        try fm.createDirectory(at: folderURL, withIntermediateDirectories: true)
        let resolvedFolder = folderURL.standardizedFileURL.resolvingSymlinksInPath()

        let preferredName = "\(tier.filePrefix)\(formattedTimestamp(for: now)).sqlite"
        let finalURL = uniqueFileURL(in: resolvedFolder, preferredFilename: preferredName)
            .standardizedFileURL
            .resolvingSymlinksInPath()
        let tempURL = resolvedFolder.appendingPathComponent(".\(UUID().uuidString)_backup.tmp.sqlite")

        do {
            try repository.backupDatabase(toPath: tempURL.path)
            if fm.fileExists(atPath: finalURL.path) {
                _ = try fm.replaceItemAt(finalURL, withItemAt: tempURL)
            } else {
                try fm.moveItem(at: tempURL, to: finalURL)
            }
        } catch {
            try? fm.removeItem(at: tempURL)
            throw error
        }

        let prunedCount = pruneOldBackups(in: resolvedFolder, tier: tier)
        return DatabaseBackupResult(url: finalURL, tier: tier, createdAt: now, prunedCount: prunedCount)
    }

    public static func listBackups(in folderURL: URL) -> DatabaseBackupInventory {
        let resolvedFolder = folderURL.standardizedFileURL.resolvingSymlinksInPath()
        return DatabaseBackupInventory(
            hourly: sortedBackupFiles(in: resolvedFolder, prefix: DatabaseBackupTier.hourly.filePrefix),
            tenMinute: sortedBackupFiles(in: resolvedFolder, prefix: DatabaseBackupTier.tenMinute.filePrefix),
            manual: sortedBackupFiles(in: resolvedFolder, prefix: DatabaseBackupTier.manual.filePrefix)
        )
    }

    @discardableResult
    private static func pruneOldBackups(in folderURL: URL, tier: DatabaseBackupTier) -> Int {
        let existing = sortedBackupFiles(in: folderURL, prefix: tier.filePrefix)
        guard existing.count > tier.maxRetained else { return 0 }
        let fm = FileManager.default
        var removed = 0
        for staleURL in existing.dropFirst(tier.maxRetained) {
            if (try? fm.removeItem(at: staleURL)) != nil {
                removed += 1
            }
        }
        return removed
    }

    private static func sortedBackupFiles(in folderURL: URL, prefix: String) -> [URL] {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(
            at: folderURL,
            includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        return entries
            .filter { url in
                url.pathExtension.lowercased() == "sqlite" && url.lastPathComponent.hasPrefix(prefix)
            }
            .sorted { lhs, rhs in
                lhs.lastPathComponent > rhs.lastPathComponent
            }
    }
}
