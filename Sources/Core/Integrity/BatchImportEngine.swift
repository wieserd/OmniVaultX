import Foundation

// MARK: - Thread-Safe Cancel Flag

public final class AtomicCancelFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled: Bool = false

    public init(initiallyCancelled: Bool = false) {
        self.cancelled = initiallyCancelled
    }

    public var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    public func cancel() {
        lock.lock()
        cancelled = true
        lock.unlock()
    }

    public func reset() {
        lock.lock()
        cancelled = false
        lock.unlock()
    }
}

// MARK: - Folder Discovery & Batch Progress Models

public struct FolderDiscoveryResult: Sendable, Equatable {
    public let urls: [URL]
    public let folderCount: Int

    public init(urls: [URL], folderCount: Int) {
        self.urls = urls
        self.folderCount = folderCount
    }
}

public enum BatchOperationKind: String, Sendable, Equatable {
    case triageImport = "triage_import"
    case vaultCommit = "vault_commit"
    case storyBeatDrop = "story_beat_drop"

    public var defaultTitle: String {
        switch self {
        case .triageImport: return "Importing to Triage"
        case .vaultCommit: return "Committing to Vault"
        case .storyBeatDrop: return "Placing Images in Story"
        }
    }

    public var icon: OmniIcon.IconType {
        switch self {
        case .triageImport: return .inbox
        case .vaultCommit: return .vault
        case .storyBeatDrop: return .scenes
        }
    }
}

public enum BatchProgressStatTone: Sendable, Equatable {
    case neutral
    case success
    case warning
    case accent
}

public struct BatchProgressStat: Identifiable, Sendable, Equatable {
    public let id: String
    public let label: String
    public let value: String
    public let tone: BatchProgressStatTone

    public init(id: String, label: String, value: String, tone: BatchProgressStatTone = .neutral) {
        self.id = id
        self.label = label
        self.value = value
        self.tone = tone
    }
}

public struct BatchProgressState: Sendable, Equatable {
    public let kind: BatchOperationKind
    public var title: String
    public var phaseText: String
    public var currentFilename: String
    public var processedCount: Int
    public var totalCount: Int
    public var folderCount: Int
    public let startedAt: Date
    public var isOverlayVisible: Bool
    public var isCancelling: Bool
    public var statPills: [BatchProgressStat]

    public init(
        kind: BatchOperationKind,
        title: String? = nil,
        phaseText: String,
        currentFilename: String = "",
        processedCount: Int = 0,
        totalCount: Int = 0,
        folderCount: Int = 0,
        startedAt: Date = Date(),
        isOverlayVisible: Bool = false,
        isCancelling: Bool = false,
        statPills: [BatchProgressStat] = []
    ) {
        self.kind = kind
        self.title = title ?? kind.defaultTitle
        self.phaseText = phaseText
        self.currentFilename = currentFilename
        self.processedCount = max(0, processedCount)
        self.totalCount = max(0, totalCount)
        self.folderCount = max(0, folderCount)
        self.startedAt = startedAt
        self.isOverlayVisible = isOverlayVisible
        self.isCancelling = isCancelling
        self.statPills = statPills
    }

    public var fraction: Double {
        guard totalCount > 0 else { return 0.0 }
        return min(1.0, max(0.0, Double(processedCount) / Double(totalCount)))
    }

    public var percentInt: Int {
        Int((fraction * 100.0).rounded())
    }

    public func etaText(now: Date = Date()) -> String? {
        guard totalCount > 0, processedCount >= 3, processedCount < totalCount else {
            return nil
        }
        let elapsed = now.timeIntervalSince(startedAt)
        guard elapsed >= 0.5 else { return nil }
        let rate = Double(processedCount) / elapsed
        guard rate > 0.05 else { return nil }
        let remaining = Double(totalCount - processedCount) / rate
        let seconds = max(1, Int(ceil(remaining)))
        if seconds < 60 {
            return "~\(seconds)s left"
        }
        let mins = seconds / 60
        let secs = seconds % 60
        return secs > 0 ? "~\(mins)m \(secs)s left" : "~\(mins)m left"
    }
}

public struct BatchImportProgressUpdate: Sendable {
    public let processed: Int
    public let total: Int
    public let currentFilename: String
    public let vaultDuplicates: Int
    public let inBatchSkipped: Int
    public let autoTagged: Int
    public let autoRoutableOmniVault: Int

    public init(
        processed: Int,
        total: Int,
        currentFilename: String,
        vaultDuplicates: Int,
        inBatchSkipped: Int,
        autoTagged: Int,
        autoRoutableOmniVault: Int = 0
    ) {
        self.processed = processed
        self.total = total
        self.currentFilename = currentFilename
        self.vaultDuplicates = vaultDuplicates
        self.inBatchSkipped = inBatchSkipped
        self.autoTagged = autoTagged
        self.autoRoutableOmniVault = autoRoutableOmniVault
    }
}

public struct BatchTriageAnalysisResult: Sendable {
    public let items: [TriageItem]
    public let processedCount: Int
    public let totalDiscovered: Int
    public let vaultDuplicateCount: Int
    public let inBatchSkippedCount: Int
    public let autoTaggedCount: Int
    public let autoRoutableOmniVaultCount: Int
    public let wasCancelled: Bool

    public init(
        items: [TriageItem],
        processedCount: Int,
        totalDiscovered: Int,
        vaultDuplicateCount: Int,
        inBatchSkippedCount: Int,
        autoTaggedCount: Int,
        autoRoutableOmniVaultCount: Int = 0,
        wasCancelled: Bool
    ) {
        self.items = items
        self.processedCount = processedCount
        self.totalDiscovered = totalDiscovered
        self.vaultDuplicateCount = vaultDuplicateCount
        self.inBatchSkippedCount = inBatchSkippedCount
        self.autoTaggedCount = autoTaggedCount
        self.autoRoutableOmniVaultCount = autoRoutableOmniVaultCount
        self.wasCancelled = wasCancelled
    }
}

public struct AutoVaultImportResult: Sendable {
    public let importedAssets: [VaultAsset]
    public let skippedOmniDuplicates: Int
    public let createdCharacters: [VaultCharacter]
    public let failedCount: Int
    public let remainingTriageItems: [TriageItem]
    public let wasCancelled: Bool

    public init(
        importedAssets: [VaultAsset],
        skippedOmniDuplicates: Int,
        createdCharacters: [VaultCharacter],
        failedCount: Int,
        remainingTriageItems: [TriageItem],
        wasCancelled: Bool
    ) {
        self.importedAssets = importedAssets
        self.skippedOmniDuplicates = skippedOmniDuplicates
        self.createdCharacters = createdCharacters
        self.failedCount = failedCount
        self.remainingTriageItems = remainingTriageItems
        self.wasCancelled = wasCancelled
    }
}

// MARK: - In-Memory Vault 3-Layer Hash Index

public struct VaultAssetHashIndex: Sendable {
    public let byId: [String: VaultAsset]
    public let bySha256: [String: VaultAsset]
    public let byPixelHash: [String: VaultAsset]

    public init(assets: [VaultAsset]) {
        var idMap: [String: VaultAsset] = [:]
        var shaMap: [String: VaultAsset] = [:]
        var pixMap: [String: VaultAsset] = [:]
        idMap.reserveCapacity(assets.count)
        shaMap.reserveCapacity(assets.count * 2)
        pixMap.reserveCapacity(assets.count)

        for asset in assets {
            idMap[asset.id] = asset
            if !asset.originalSha256.isEmpty && shaMap[asset.originalSha256] == nil {
                shaMap[asset.originalSha256] = asset
            }
            if !asset.currentSha256.isEmpty && shaMap[asset.currentSha256] == nil {
                shaMap[asset.currentSha256] = asset
            }
            if BatchImportEngine.isValidPixelHash(asset.pixelHash) && pixMap[asset.pixelHash] == nil {
                pixMap[asset.pixelHash] = asset
            }
        }

        self.byId = idMap
        self.bySha256 = shaMap
        self.byPixelHash = pixMap
    }

    public func findDuplicate(embeddedId: String?, sha256: String, pixelHash: String) -> VaultAsset? {
        if let eid = embeddedId?.trimmingCharacters(in: .whitespacesAndNewlines),
           !eid.isEmpty,
           let hit = byId[eid] {
            return hit
        }
        if !sha256.isEmpty, let hit = bySha256[sha256] {
            return hit
        }
        if BatchImportEngine.isValidPixelHash(pixelHash), let hit = byPixelHash[pixelHash] {
            return hit
        }
        return nil
    }
}

// MARK: - Batch Import Engine

public struct BatchImportEngine: Sendable {

    public static let supportedImageExtensions: Set<String> = ["png", "jpg", "jpeg", "webp"]

    public static func isValidPixelHash(_ pixelHash: String) -> Bool {
        let trimmed = pixelHash.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return !trimmed.isEmpty && trimmed != "0x0:unknown"
    }

    public static func collectImageURLs(
        from urls: [URL],
        excludingPaths: Set<String> = [],
        includeSubfolders: Bool = true
    ) -> FolderDiscoveryResult {
        var collected: [URL] = []
        var seenPaths = excludingPaths
        let fm = FileManager.default

        func appendIfSupportedImage(_ candidate: URL) {
            let std = candidate.standardizedFileURL
            let ext = std.pathExtension.lowercased()
            guard supportedImageExtensions.contains(ext), !seenPaths.contains(std.path) else { return }
            if let values = try? std.resourceValues(forKeys: [.isRegularFileKey]),
               values.isRegularFile == false {
                return
            }
            seenPaths.insert(std.path)
            collected.append(std)
        }

        for url in urls {
            let std = url.standardizedFileURL
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: std.path, isDirectory: &isDir) else { continue }

            if isDir.boolValue {
                if includeSubfolders {
                    if let enumerator = fm.enumerator(
                        at: std,
                        includingPropertiesForKeys: [.isRegularFileKey, .isHiddenKey],
                        options: [.skipsHiddenFiles]
                    ) {
                        for case let childURL as URL in enumerator {
                            appendIfSupportedImage(childURL)
                        }
                    }
                } else {
                    if let children = try? fm.contentsOfDirectory(
                        at: std,
                        includingPropertiesForKeys: [.isRegularFileKey, .isHiddenKey],
                        options: [.skipsHiddenFiles]
                    ) {
                        for childURL in children {
                            appendIfSupportedImage(childURL)
                        }
                    }
                }
            } else {
                appendIfSupportedImage(std)
            }
        }

        let sorted = collected.sorted { lhs, rhs in
            let nameOrder = lhs.lastPathComponent.localizedStandardCompare(rhs.lastPathComponent)
            if nameOrder != .orderedSame {
                return nameOrder == .orderedAscending
            }
            return lhs.path < rhs.path
        }

        let folderSet = Set(sorted.map { $0.deletingLastPathComponent().standardizedFileURL.path })
        return FolderDiscoveryResult(urls: sorted, folderCount: folderSet.count)
    }

    private final class LiveBatchAccumulator: @unchecked Sendable {
        private let lock = NSLock()
        private let total: Int
        private var processed: Int = 0
        private var vaultDups: Int = 0
        private var approxInBatchSkipped: Int = 0
        private var autoTagged: Int = 0
        private var autoRoutableOmniVault: Int = 0
        private var seenShas: Set<String>
        private var seenPixels: Set<String>
        private var indexedItems: [(index: Int, item: TriageItem)] = []
        private var lastEmitTimestamp: TimeInterval = 0

        init(total: Int, existingShas: Set<String>, existingPixelHashes: Set<String>) {
            self.total = total
            self.seenShas = existingShas
            self.seenPixels = existingPixelHashes
            self.indexedItems.reserveCapacity(total)
        }

        func record(index: Int, item: TriageItem) -> BatchImportProgressUpdate? {
            lock.lock()
            defer { lock.unlock() }

            processed += 1
            indexedItems.append((index: index, item: item))

            let shaHit = !item.originalSha256.isEmpty && !seenShas.insert(item.originalSha256).inserted
            let pixHit = BatchImportEngine.isValidPixelHash(item.pixelHash)
                && !seenPixels.insert(item.pixelHash).inserted

            if shaHit || pixHit {
                approxInBatchSkipped += 1
            } else {
                if item.isDuplicate { vaultDups += 1 }
                if item.hasAutoDetections { autoTagged += 1 }
                if !item.isDuplicate && item.embeddedMeta != nil {
                    autoRoutableOmniVault += 1
                }
            }

            let now = Date().timeIntervalSinceReferenceDate
            let isFinal = (processed >= total)
            if isFinal || processed == 1 || (now - lastEmitTimestamp) >= 0.05 {
                lastEmitTimestamp = now
                return BatchImportProgressUpdate(
                    processed: processed,
                    total: total,
                    currentFilename: item.filename,
                    vaultDuplicates: vaultDups,
                    inBatchSkipped: approxInBatchSkipped,
                    autoTagged: autoTagged,
                    autoRoutableOmniVault: autoRoutableOmniVault
                )
            }
            return nil
        }

        func snapshotSortedItems() -> (items: [TriageItem], processedCount: Int) {
            lock.lock()
            defer { lock.unlock() }
            let sorted = indexedItems.sorted { $0.index < $1.index }.map(\.item)
            return (sorted, processed)
        }
    }

    public static func analyzeTriageBatch(
        urls: [URL],
        vaultIndex: VaultAssetHashIndex,
        existingQueueShas: Set<String> = [],
        existingQueuePixelHashes: Set<String> = [],
        presetCharacterId: String?,
        presetTags: Set<String>,
        availableTags: [VaultTag],
        characters: [VaultCharacter],
        tagCategoryMap: [String: String],
        autoRouteOmniVaultToVault: Bool = false,
        cancelFlag: AtomicCancelFlag = AtomicCancelFlag(),
        maxConcurrency: Int = min(max(2, ProcessInfo.processInfo.activeProcessorCount), 8),
        onProgress: (@Sendable (BatchImportProgressUpdate) -> Void)? = nil
    ) async -> BatchTriageAnalysisResult {
        guard !urls.isEmpty else {
            return BatchTriageAnalysisResult(
                items: [],
                processedCount: 0,
                totalDiscovered: 0,
                vaultDuplicateCount: 0,
                inBatchSkippedCount: 0,
                autoTaggedCount: 0,
                autoRoutableOmniVaultCount: 0,
                wasCancelled: cancelFlag.isCancelled
            )
        }

        let accumulator = LiveBatchAccumulator(
            total: urls.count,
            existingShas: existingQueueShas,
            existingPixelHashes: existingQueuePixelHashes
        )

        let workerLimit = max(1, min(maxConcurrency, urls.count))

        await withTaskGroup(of: Void.self) { group in
            var nextIndex = 0

            // Prime up to `workerLimit` initial tasks
            while nextIndex < workerLimit && nextIndex < urls.count && !cancelFlag.isCancelled {
                let currentIdx = nextIndex
                let fileURL = urls[currentIdx]
                nextIndex += 1
                group.addTask {
                    let item = analyzeSingleURL(
                        fileURL: fileURL,
                        vaultIndex: vaultIndex,
                        presetCharacterId: presetCharacterId,
                        presetTags: presetTags,
                        availableTags: availableTags,
                        characters: characters,
                        tagCategoryMap: tagCategoryMap,
                        autoRouteOmniVaultToVault: autoRouteOmniVaultToVault
                    )
                    if let update = accumulator.record(index: currentIdx, item: item) {
                        onProgress?(update)
                    }
                }
            }

            while await group.next() != nil {
                if !cancelFlag.isCancelled && nextIndex < urls.count {
                    let currentIdx = nextIndex
                    let fileURL = urls[currentIdx]
                    nextIndex += 1
                    group.addTask {
                        let item = analyzeSingleURL(
                            fileURL: fileURL,
                            vaultIndex: vaultIndex,
                            presetCharacterId: presetCharacterId,
                            presetTags: presetTags,
                            availableTags: availableTags,
                            characters: characters,
                            tagCategoryMap: tagCategoryMap,
                            autoRouteOmniVaultToVault: autoRouteOmniVaultToVault
                        )
                        if let update = accumulator.record(index: currentIdx, item: item) {
                            onProgress?(update)
                        }
                    }
                }
            }
        }

        // Deterministic deduplication in exact sorted discovery order
        let snapshot = accumulator.snapshotSortedItems()
        var acceptedShas = existingQueueShas
        var acceptedPixels = existingQueuePixelHashes
        var finalItems: [TriageItem] = []
        finalItems.reserveCapacity(snapshot.items.count)

        var inBatchSkipped = 0
        var vaultDuplicates = 0
        var autoTagged = 0
        var autoRoutable = 0

        for item in snapshot.items {
            let dupSha = !item.originalSha256.isEmpty && acceptedShas.contains(item.originalSha256)
            let dupPixel = isValidPixelHash(item.pixelHash) && acceptedPixels.contains(item.pixelHash)
            if dupSha || dupPixel {
                inBatchSkipped += 1
                continue
            }

            if !item.originalSha256.isEmpty {
                acceptedShas.insert(item.originalSha256)
            }
            if isValidPixelHash(item.pixelHash) {
                acceptedPixels.insert(item.pixelHash)
            }

            if item.isDuplicate { vaultDuplicates += 1 }
            if item.hasAutoDetections { autoTagged += 1 }
            if !item.isDuplicate && item.embeddedMeta != nil { autoRoutable += 1 }
            finalItems.append(item)
        }

        return BatchTriageAnalysisResult(
            items: finalItems,
            processedCount: snapshot.processedCount,
            totalDiscovered: urls.count,
            vaultDuplicateCount: vaultDuplicates,
            inBatchSkippedCount: inBatchSkipped,
            autoTaggedCount: autoTagged,
            autoRoutableOmniVaultCount: autoRoutable,
            wasCancelled: cancelFlag.isCancelled
        )
    }

    /// Commits images carrying authentic embedded OmniVaultX metadata straight into the project Vault
    /// (preserving 1:1 tags, character links, original filename, and Copy/Move semantics), while keeping
    /// non-OmniVaultX items in Triage and skipping already-present OmniVaultX duplicates.
    public static func commitAutoRoutedOmniVaultItems(
        items: [TriageItem],
        repository: VaultRepository,
        projectId: String?,
        vaultRoot: URL,
        existingCharacters: [VaultCharacter],
        moveSource: Bool,
        cancelFlag: AtomicCancelFlag = AtomicCancelFlag(),
        onProgress: (@Sendable (Int, Int, String) -> Void)? = nil
    ) -> AutoVaultImportResult {
        let fm = FileManager.default
        var charByLowerName: [String: VaultCharacter] = [:]
        for ch in existingCharacters {
            charByLowerName[ch.name.lowercased()] = ch
        }

        var routableTotal = 0
        for item in items where item.embeddedMeta != nil && !item.isDuplicate {
            routableTotal += 1
        }
        if routableTotal > 0 {
            try? fm.createDirectory(at: vaultRoot, withIntermediateDirectories: true)
        }

        var importedAssets: [VaultAsset] = []
        var createdCharacters: [VaultCharacter] = []
        var remainingTriage: [TriageItem] = []
        var skippedOmniDuplicates = 0
        var failedCount = 0
        var routedProcessed = 0

        for item in items {
            guard let embedded = item.embeddedMeta else {
                remainingTriage.append(item)
                continue
            }

            if item.isDuplicate {
                skippedOmniDuplicates += 1
                continue
            }

            if cancelFlag.isCancelled {
                remainingTriage.append(item)
                continue
            }

            routedProcessed += 1
            onProgress?(routedProcessed, routableTotal, item.filename)

            var resolvedCharacter: VaultCharacter? = nil
            if let embeddedChar = embedded.character?.trimmingCharacters(in: .whitespacesAndNewlines),
               !embeddedChar.isEmpty {
                let lowerKey = embeddedChar.lowercased()
                if let match = charByLowerName[lowerKey] {
                    resolvedCharacter = match
                } else {
                    do {
                        let created = try repository.createCharacter(projectId: projectId, name: embeddedChar)
                        charByLowerName[lowerKey] = created
                        createdCharacters.append(created)
                        resolvedCharacter = created
                    } catch {
                        resolvedCharacter = nil
                    }
                }
            }

            let folderSlug = resolvedCharacter
                .map { ImageIntegrityEngine.slugify($0.name) }
                .flatMap { $0.isEmpty ? nil : $0 } ?? "_Inbox"
            let targetDir = vaultRoot.appendingPathComponent(folderSlug, isDirectory: true)
            try? fm.createDirectory(at: targetDir, withIntermediateDirectories: true)

            let destURL = VaultStore.uniqueDestinationURL(in: targetDir, filename: item.filename)
            let assetId = item.id
            let shortId = String(assetId.prefix(4)).lowercased()
            let ext = item.sourceURL.pathExtension.isEmpty ? "png" : item.sourceURL.pathExtension.lowercased()
            let sortedTags = Array(item.assignedTags)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }

            do {
                if moveSource {
                    try fm.moveItem(at: item.sourceURL, to: destURL)
                } else {
                    try fm.copyItem(at: item.sourceURL, to: destURL)
                }

                let finalSize = (try? fm.attributesOfItem(atPath: destURL.path)[.size] as? NSNumber)?.int64Value ?? item.fileSize
                let currentSha = (try? ImageIntegrityEngine.computeFileSHA256(url: destURL)) ?? item.originalSha256

                let asset = VaultAsset(
                    id: assetId,
                    shortId: shortId,
                    filename: destURL.lastPathComponent,
                    filePath: destURL.path,
                    originalFilename: item.filename,
                    originalSha256: item.originalSha256,
                    currentSha256: currentSha,
                    pixelHash: item.pixelHash,
                    dhash: item.dhash,
                    width: item.width,
                    height: item.height,
                    fileSize: finalSize,
                    fileExtension: ext,
                    characterId: resolvedCharacter?.id,
                    projectId: projectId,
                    storyChapter: nil,
                    rating: 0,
                    prompt: item.prompt,
                    negativePrompt: item.negativePrompt,
                    modelName: item.modelName,
                    seed: item.seed,
                    sourceTool: item.sourceTool,
                    tags: sortedTags
                )
                try repository.insertAsset(asset)
                importedAssets.append(asset)
            } catch {
                failedCount += 1
            }
        }

        return AutoVaultImportResult(
            importedAssets: importedAssets,
            skippedOmniDuplicates: skippedOmniDuplicates,
            createdCharacters: createdCharacters,
            failedCount: failedCount,
            remainingTriageItems: remainingTriage,
            wasCancelled: cancelFlag.isCancelled
        )
    }

    private static func analyzeSingleURL(
        fileURL: URL,
        vaultIndex: VaultAssetHashIndex,
        presetCharacterId: String?,
        presetTags: Set<String>,
        availableTags: [VaultTag],
        characters: [VaultCharacter],
        tagCategoryMap: [String: String],
        autoRouteOmniVaultToVault: Bool = false
    ) -> TriageItem {
        let sha = (try? ImageIntegrityEngine.computeFileSHA256(url: fileURL)) ?? ""
        let fp = ImageIntegrityEngine.computePixelFingerprint(url: fileURL)
        let meta = ImageIntegrityEngine.extractMetadata(from: fileURL)

        let duplicate = vaultIndex.findDuplicate(
            embeddedId: meta.embeddedMeta?.id,
            sha256: sha,
            pixelHash: fp.pixelHash
        )

        if autoRouteOmniVaultToVault, let embeddedMeta = meta.embeddedMeta {
            let charId: String? = embeddedMeta.character.flatMap { embeddedChar in
                characters.first(where: { $0.name.caseInsensitiveCompare(embeddedChar) == .orderedSame })?.id
            }
            var seenLower: Set<String> = []
            var exactTags: [String] = []
            for rawTag in embeddedMeta.tags {
                let trimmed = rawTag.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { continue }
                let lower = trimmed.lowercased()
                guard seenLower.insert(lower).inserted else { continue }
                exactTags.append(trimmed)
            }

            return TriageItem(
                id: UUID().uuidString,
                sourceURL: fileURL,
                filename: fileURL.lastPathComponent,
                width: fp.width,
                height: fp.height,
                fileSize: fp.fileSize,
                originalSha256: sha,
                pixelHash: fp.pixelHash,
                dhash: fp.dhash,
                prompt: meta.prompt,
                negativePrompt: meta.negativePrompt,
                modelName: meta.modelName,
                seed: meta.seed,
                sourceTool: meta.sourceTool,
                embeddedMeta: embeddedMeta,
                duplicateOfAsset: duplicate,
                decision: .undecided,
                assignedCharacterId: charId,
                assignedTags: Set(exactTags),
                autoTaggedTags: [],
                isCharacterAutoDetected: false
            )
        }

        var charId = presetCharacterId
        if charId == nil, let embeddedChar = meta.embeddedMeta?.character {
            charId = characters.first(where: { $0.name.caseInsensitiveCompare(embeddedChar) == .orderedSame })?.id
        }

        var itemTags = Array(presetTags)
        if let embeddedTags = meta.embeddedMeta?.tags {
            for t in embeddedTags where !t.isEmpty {
                let withoutTag = itemTags.filter { $0.caseInsensitiveCompare(t) != .orderedSame }
                itemTags = VaultRepository.toggleTag(t, in: withoutTag, tagCategories: tagCategoryMap)
            }
        }

        let autoMatch = SmartAutoTagger.analyze(
            prompt: meta.prompt,
            filename: fileURL.lastPathComponent,
            existingTags: itemTags,
            existingCharacterId: charId,
            availableTags: availableTags,
            characters: characters
        )

        var autoDetectedTags: Set<String> = []
        for tag in autoMatch.matchedTags {
            let withoutTag = itemTags.filter { $0.caseInsensitiveCompare(tag) != .orderedSame }
            itemTags = VaultRepository.toggleTag(tag, in: withoutTag, tagCategories: tagCategoryMap)
            autoDetectedTags.insert(tag)
        }

        var isCharAuto = false
        if charId == nil, let autoCharId = autoMatch.matchedCharacterId {
            charId = autoCharId
            isCharAuto = true
        }

        return TriageItem(
            id: UUID().uuidString,
            sourceURL: fileURL,
            filename: fileURL.lastPathComponent,
            width: fp.width,
            height: fp.height,
            fileSize: fp.fileSize,
            originalSha256: sha,
            pixelHash: fp.pixelHash,
            dhash: fp.dhash,
            prompt: meta.prompt,
            negativePrompt: meta.negativePrompt,
            modelName: meta.modelName,
            seed: meta.seed,
            sourceTool: meta.sourceTool,
            embeddedMeta: meta.embeddedMeta,
            duplicateOfAsset: duplicate,
            decision: .undecided,
            assignedCharacterId: charId,
            assignedTags: Set(itemTags),
            autoTaggedTags: autoDetectedTags,
            isCharacterAutoDetected: isCharAuto
        )
    }
}
