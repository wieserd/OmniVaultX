import Foundation
import ImageIO

public struct AffinitySyncManifestEntry: Codable, Equatable, Sendable {
    public var relativePath: String
    public var assetId: String
    public var vaultFilePath: String
    public var syncedMtimeMs: Int64
    public var syncedSize: Int64
    public var syncedInode: String
    public var syncedSha256: String

    public init(
        relativePath: String,
        assetId: String,
        vaultFilePath: String,
        syncedMtimeMs: Int64,
        syncedSize: Int64,
        syncedInode: String,
        syncedSha256: String
    ) {
        self.relativePath = relativePath
        self.assetId = assetId
        self.vaultFilePath = vaultFilePath
        self.syncedMtimeMs = syncedMtimeMs
        self.syncedSize = syncedSize
        self.syncedInode = syncedInode
        self.syncedSha256 = syncedSha256
    }
}

public struct AffinitySyncManifest: Codable, Equatable, Sendable {
    public var version: Int = 1
    public var entries: [String: AffinitySyncManifestEntry] = [:]

    public init(version: Int = 1, entries: [String: AffinitySyncManifestEntry] = [:]) {
        self.version = version
        self.entries = entries
    }
}

public struct DivergedAffinityEdit: Sendable {
    public let assetId: String
    public let relativePath: String
    public let affinityFileURL: URL
    public let affinityMtimeMs: Int64
    public let affinitySize: Int64
    public let affinityInode: String
    public let affinitySha256: String
}

public struct AffinitySyncEngine: Sendable {

    private static let manifestFilename = ".omnivaultx_sync_manifest.json"
    private static let supportedExts: Set<String> = ["png", "jpg", "jpeg", "webp"]

    public struct ChapterSyncResult: Sendable {
        public let chapterTitle: String
        public let folderURL: URL
        public let syncedCount: Int
        public let hardlinkedCount: Int
        public let copiedCount: Int
        public let missingCount: Int
    }

    public static func defaultAffinityExportDirectory() -> URL {
        let pictures = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Pictures", isDirectory: true)
        return pictures.appendingPathComponent("OmniVaultX_Affinity", isDirectory: true)
    }

    public static func projectExportURL(exportRoot: URL, project: ComicProject) -> URL {
        let slug = ImageIntegrityEngine.slugify(project.name)
        let folderName = slug.isEmpty ? "project" : slug
        return exportRoot.appendingPathComponent(folderName, isDirectory: true)
    }

    public static func chapterFolderName(chapter: StoryChapter, chapterIndex: Int) -> String {
        let prefix = String(format: "%02d", chapterIndex + 1)
        let slug = ImageIntegrityEngine.slugify(chapter.title)
        return slug.isEmpty ? "\(prefix)_chapter" : "\(prefix)_\(slug)"
    }

    public static func chapterFolderURL(
        exportRoot: URL,
        project: ComicProject,
        chapter: StoryChapter,
        chapterIndex: Int
    ) -> URL {
        projectExportURL(exportRoot: exportRoot, project: project)
            .appendingPathComponent(chapterFolderName(chapter: chapter, chapterIndex: chapterIndex), isDirectory: true)
    }

    // MARK: - File Stats & Manifest Persistence

    public static func fileStat(url: URL) -> (mtimeMs: Int64, size: Int64, inode: String)? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path) else {
            return nil
        }
        let mtimeMs: Int64 = (attrs[.modificationDate] as? Date)
            .map { Int64(($0.timeIntervalSince1970 * 1000.0).rounded()) } ?? 0
        let size = (attrs[.size] as? NSNumber)?.int64Value ?? 0
        let dev = (attrs[.systemNumber] as? NSNumber)?.uint64Value ?? 0
        let ino = (attrs[.systemFileNumber] as? NSNumber)?.uint64Value ?? 0
        return (mtimeMs, size, "\(dev):\(ino)")
    }

    public static func isReadableImage(url: URL) -> Bool {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else {
            return false
        }
        let width = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
        let height = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
        return width > 0 && height > 0
    }

    public static func manifestFileURL(exportRoot: URL) -> URL {
        exportRoot.appendingPathComponent(manifestFilename)
    }

    public static func loadManifest(exportRoot: URL) -> AffinitySyncManifest {
        let url = manifestFileURL(exportRoot: exportRoot)
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(AffinitySyncManifest.self, from: data) else {
            return AffinitySyncManifest()
        }
        return decoded
    }

    public static func saveManifest(_ manifest: AffinitySyncManifest, exportRoot: URL) {
        let fm = FileManager.default
        try? fm.createDirectory(at: exportRoot, withIntermediateDirectories: true)
        let url = manifestFileURL(exportRoot: exportRoot)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(manifest) else { return }
        try? data.write(to: url, options: .atomic)
    }

    // MARK: - Two-Way Affinity Edit Detection & Sync Back

    public static func detectDivergedEdits(
        exportRoot: URL,
        project: ComicProject,
        assetsById: [String: VaultAsset]
    ) -> [DivergedAffinityEdit] {
        let fm = FileManager.default
        let projectDir = projectExportURL(exportRoot: exportRoot, project: project)
        guard fm.fileExists(atPath: projectDir.path) else { return [] }

        let projectSlug = projectDir.lastPathComponent
        let projectPrefix = "\(projectSlug)/"
        let manifest = loadManifest(exportRoot: exportRoot)
        var detectedByAsset: [String: DivergedAffinityEdit] = [:]

        // 1. Check manifest-tracked synced files
        for (relPath, entry) in manifest.entries where relPath.hasPrefix(projectPrefix) {
            let affinityURL = exportRoot.appendingPathComponent(relPath)
            guard fm.fileExists(atPath: affinityURL.path),
                  let asset = assetsById[entry.assetId],
                  let affinityStat = fileStat(url: affinityURL),
                  let vaultStat = fileStat(url: asset.fileURL) else {
                continue
            }

            if affinityStat.inode == vaultStat.inode {
                continue
            }

            let changedFromManifest = affinityStat.inode != entry.syncedInode
                || affinityStat.size != entry.syncedSize
                || abs(affinityStat.mtimeMs - entry.syncedMtimeMs) > 1
            guard changedFromManifest,
                  affinityStat.mtimeMs + 1000 >= vaultStat.mtimeMs,
                  isReadableImage(url: affinityURL),
                  let affinitySha = try? ImageIntegrityEngine.computeFileSHA256(url: affinityURL),
                  affinitySha != entry.syncedSha256,
                  affinitySha != asset.currentSha256 else {
                continue
            }

            let edit = DivergedAffinityEdit(
                assetId: asset.id,
                relativePath: relPath,
                affinityFileURL: affinityURL,
                affinityMtimeMs: affinityStat.mtimeMs,
                affinitySize: affinityStat.size,
                affinityInode: affinityStat.inode,
                affinitySha256: affinitySha
            )
            if let existing = detectedByAsset[asset.id] {
                if edit.affinityMtimeMs > existing.affinityMtimeMs {
                    detectedByAsset[asset.id] = edit
                }
            } else {
                detectedByAsset[asset.id] = edit
            }
        }

        // 2. Legacy fallback for pre-manifest chapter folders already on disk
        if let chapterDirs = try? fm.contentsOfDirectory(
            at: projectDir,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) {
            let allAssets = Array(assetsById.values)
            for chDir in chapterDirs {
                let isDir = (try? chDir.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                guard isDir,
                      let files = try? fm.contentsOfDirectory(
                        at: chDir,
                        includingPropertiesForKeys: [.isRegularFileKey],
                        options: [.skipsHiddenFiles]
                      ) else {
                    continue
                }

                for fileURL in files {
                    let isRegular = (try? fileURL.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) ?? false
                    guard isRegular, supportedExts.contains(fileURL.pathExtension.lowercased()) else {
                        continue
                    }

                    let relPath = "\(projectSlug)/\(chDir.lastPathComponent)/\(fileURL.lastPathComponent)"
                    if manifest.entries[relPath] != nil {
                        continue
                    }

                    guard let matchedAsset = matchLegacyAsset(filename: fileURL.lastPathComponent, in: allAssets),
                          let affinityStat = fileStat(url: fileURL),
                          let vaultStat = fileStat(url: matchedAsset.fileURL) else {
                        continue
                    }

                    if affinityStat.inode == vaultStat.inode {
                        continue
                    }

                    guard affinityStat.mtimeMs > vaultStat.mtimeMs,
                          isReadableImage(url: fileURL),
                          let affinitySha = try? ImageIntegrityEngine.computeFileSHA256(url: fileURL),
                          affinitySha != matchedAsset.currentSha256 else {
                        continue
                    }

                    let edit = DivergedAffinityEdit(
                        assetId: matchedAsset.id,
                        relativePath: relPath,
                        affinityFileURL: fileURL,
                        affinityMtimeMs: affinityStat.mtimeMs,
                        affinitySize: affinityStat.size,
                        affinityInode: affinityStat.inode,
                        affinitySha256: affinitySha
                    )
                    if let existing = detectedByAsset[matchedAsset.id] {
                        if edit.affinityMtimeMs > existing.affinityMtimeMs {
                            detectedByAsset[matchedAsset.id] = edit
                        }
                    } else {
                        detectedByAsset[matchedAsset.id] = edit
                    }
                }
            }
        }

        return Array(detectedByAsset.values)
    }

    private static func matchLegacyAsset(filename: String, in assets: [VaultAsset]) -> VaultAsset? {
        let candidates = assets.filter { asset in
            filename == asset.filename || filename.hasSuffix("_\(asset.filename)")
        }
        guard !candidates.isEmpty else { return nil }
        let maxLen = candidates.map(\.filename.count).max() ?? 0
        let best = candidates.filter { $0.filename.count == maxLen }
        return best.count == 1 ? best.first : nil
    }

    public static func recordPulledEdit(
        _ edit: DivergedAffinityEdit,
        exportRoot: URL,
        vaultFilePath: String
    ) {
        var manifest = loadManifest(exportRoot: exportRoot)
        manifest.entries[edit.relativePath] = AffinitySyncManifestEntry(
            relativePath: edit.relativePath,
            assetId: edit.assetId,
            vaultFilePath: vaultFilePath,
            syncedMtimeMs: edit.affinityMtimeMs,
            syncedSize: edit.affinitySize,
            syncedInode: edit.affinityInode,
            syncedSha256: edit.affinitySha256
        )
        saveManifest(manifest, exportRoot: exportRoot)
    }

    public static func refreshUnmodifiedSyncedCopies(
        for asset: VaultAsset,
        exportRoot: URL
    ) {
        let fm = FileManager.default
        guard fm.fileExists(atPath: asset.fileURL.path) else { return }

        var manifest = loadManifest(exportRoot: exportRoot)
        var didChange = false

        for (relPath, entry) in manifest.entries where entry.assetId == asset.id {
            let destURL = exportRoot.appendingPathComponent(relPath)
            guard fm.fileExists(atPath: destURL.path),
                  let diskStat = fileStat(url: destURL) else {
                continue
            }

            let isUnmodifiedInAffinity = diskStat.inode == entry.syncedInode
                && diskStat.size == entry.syncedSize
                && abs(diskStat.mtimeMs - entry.syncedMtimeMs) <= 1
            guard isUnmodifiedInAffinity else { continue }

            try? fm.removeItem(at: destURL)
            do {
                try fm.linkItem(at: asset.fileURL, to: destURL)
            } catch {
                try? fm.copyItem(at: asset.fileURL, to: destURL)
            }

            if let newStat = fileStat(url: destURL) {
                manifest.entries[relPath] = AffinitySyncManifestEntry(
                    relativePath: relPath,
                    assetId: asset.id,
                    vaultFilePath: asset.filePath,
                    syncedMtimeMs: newStat.mtimeMs,
                    syncedSize: newStat.size,
                    syncedInode: newStat.inode,
                    syncedSha256: asset.currentSha256
                )
                didChange = true
            }
        }

        if didChange {
            saveManifest(manifest, exportRoot: exportRoot)
        }
    }

    // MARK: - Chapter Sync

    public static func syncChapter(
        exportRoot: URL,
        project: ComicProject,
        chapter: StoryChapter,
        chapterIndex: Int,
        beats: [StoryBeat],
        placementsByBeat: [String: [StoryPlacement]],
        assetsById: [String: VaultAsset]
    ) throws -> ChapterSyncResult {
        let fm = FileManager.default
        let projectDir = projectExportURL(exportRoot: exportRoot, project: project)
        let projectSlug = projectDir.lastPathComponent
        let chFolderName = chapterFolderName(chapter: chapter, chapterIndex: chapterIndex)
        let chapterPrefix = "\(projectSlug)/\(chFolderName)/"
        let targetDir = chapterFolderURL(
            exportRoot: exportRoot,
            project: project,
            chapter: chapter,
            chapterIndex: chapterIndex
        )
        try fm.createDirectory(at: targetDir, withIntermediateDirectories: true)

        var manifest = loadManifest(exportRoot: exportRoot)
        manifest.entries = manifest.entries.filter { !$0.key.hasPrefix(chapterPrefix) }

        // Clean stale image files inside this specific chapter folder only
        if let existing = try? fm.contentsOfDirectory(at: targetDir, includingPropertiesForKeys: [.isRegularFileKey]) {
            for itemURL in existing {
                let isRegular = (try? itemURL.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) ?? false
                if isRegular && supportedExts.contains(itemURL.pathExtension.lowercased()) {
                    try? fm.removeItem(at: itemURL)
                }
            }
        }

        let sortedBeats = beats.sorted { $0.sortOrder < $1.sortOrder }
        var orderedEntries: [(beatTitle: String, asset: VaultAsset)] = []
        for beat in sortedBeats {
            let placements = (placementsByBeat[beat.id] ?? []).sorted { $0.sortOrder < $1.sortOrder }
            for placement in placements {
                if let asset = assetsById[placement.assetId] {
                    orderedEntries.append((beat.title, asset))
                }
            }
        }

        let digits = orderedEntries.count >= 100 ? 3 : 2
        var synced = 0
        var hardlinked = 0
        var copied = 0
        var missing = 0

        for (index, entry) in orderedEntries.enumerated() {
            let sourceURL = entry.asset.fileURL
            guard fm.fileExists(atPath: sourceURL.path) else {
                missing += 1
                continue
            }

            let seq = String(format: "%0\(digits)d", index + 1)
            let beatSlugRaw = ImageIntegrityEngine.slugify(entry.beatTitle)
            let beatSlug = beatSlugRaw.isEmpty ? "beat" : String(beatSlugRaw.prefix(24))
            let candidateName = "\(seq)_\(beatSlug)_\(entry.asset.filename)"
            let destURL = uniqueFileURL(in: targetDir, filename: candidateName)

            do {
                try fm.linkItem(at: sourceURL, to: destURL)
                hardlinked += 1
                synced += 1
            } catch {
                try fm.copyItem(at: sourceURL, to: destURL)
                copied += 1
                synced += 1
            }

            if let stat = fileStat(url: destURL) {
                let relPath = "\(chapterPrefix)\(destURL.lastPathComponent)"
                manifest.entries[relPath] = AffinitySyncManifestEntry(
                    relativePath: relPath,
                    assetId: entry.asset.id,
                    vaultFilePath: sourceURL.path,
                    syncedMtimeMs: stat.mtimeMs,
                    syncedSize: stat.size,
                    syncedInode: stat.inode,
                    syncedSha256: entry.asset.currentSha256
                )
            }
        }

        saveManifest(manifest, exportRoot: exportRoot)

        return ChapterSyncResult(
            chapterTitle: chapter.title,
            folderURL: targetDir,
            syncedCount: synced,
            hardlinkedCount: hardlinked,
            copiedCount: copied,
            missingCount: missing
        )
    }

    private static func uniqueFileURL(in directory: URL, filename: String) -> URL {
        let fm = FileManager.default
        let candidate = directory.appendingPathComponent(filename)
        if !fm.fileExists(atPath: candidate.path) {
            return candidate
        }
        let base = (filename as NSString).deletingPathExtension
        let ext = (filename as NSString).pathExtension
        for n in 2...999 {
            let alt = ext.isEmpty ? "\(base)_\(n)" : "\(base)_\(n).\(ext)"
            let url = directory.appendingPathComponent(alt)
            if !fm.fileExists(atPath: url.path) {
                return url
            }
        }
        return directory.appendingPathComponent("\(UUID().uuidString).\(ext)")
    }
}
