import Foundation

public struct ComicProject: Identifiable, Equatable, Sendable {
    public let id: String
    public var name: String
    public var volume: String
    public var status: String
    public var createdAt: Double

    public var folderSlug: String {
        let slug = ImageIntegrityEngine.slugify(name)
        return slug.isEmpty ? String(id.prefix(8)).lowercased() : slug
    }

    public init(id: String, name: String, volume: String, status: String, createdAt: Double = Date().timeIntervalSince1970) {
        self.id = id
        self.name = name
        self.volume = volume
        self.status = status
        self.createdAt = createdAt
    }
}

public struct VaultCharacter: Identifiable, Equatable, Sendable {
    public let id: String
    public var name: String
    public var species: String
    public var role: String
    public var notes: String
    public var portraitAssetId: String?
    public var projectId: String?
    public var createdAt: Double

    public init(
        id: String,
        name: String,
        species: String = "",
        role: String = "",
        notes: String = "",
        portraitAssetId: String? = nil,
        projectId: String? = nil,
        createdAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.name = name
        self.species = species
        self.role = role
        self.notes = notes
        self.portraitAssetId = portraitAssetId
        self.projectId = projectId
        self.createdAt = createdAt
    }
}

public struct VaultTag: Identifiable, Equatable, Sendable {
    public let id: String
    public var name: String
    public var category: String
    public var isPinned: Bool
    public var createdAt: Double

    public init(
        id: String,
        name: String,
        category: String = "general",
        isPinned: Bool = false,
        createdAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.isPinned = isPinned
        self.createdAt = createdAt
    }
}

public struct VaultAsset: Identifiable, Equatable, Sendable {
    public let id: String
    public var shortId: String
    public var filename: String
    public var filePath: String
    public var originalFilename: String
    public var originalSha256: String
    public var currentSha256: String
    public var pixelHash: String
    public var dhash: UInt64
    public var width: Int
    public var height: Int
    public var fileSize: Int64
    public var fileExtension: String
    public var characterId: String?
    public var secondaryCharacterIds: [String]
    public var projectId: String?
    public var storyChapter: String?
    public var rating: Int
    public var prompt: String?
    public var negativePrompt: String?
    public var modelName: String?
    public var seed: String?
    public var sourceTool: String
    public var createdAt: Double
    public var updatedAt: Double
    public var tags: [String]

    public init(
        id: String,
        shortId: String,
        filename: String,
        filePath: String,
        originalFilename: String,
        originalSha256: String,
        currentSha256: String,
        pixelHash: String,
        dhash: UInt64,
        width: Int,
        height: Int,
        fileSize: Int64,
        fileExtension: String,
        characterId: String? = nil,
        secondaryCharacterIds: [String] = [],
        projectId: String? = nil,
        storyChapter: String? = nil,
        rating: Int = 0,
        prompt: String? = nil,
        negativePrompt: String? = nil,
        modelName: String? = nil,
        seed: String? = nil,
        sourceTool: String = "Manual",
        createdAt: Double = Date().timeIntervalSince1970,
        updatedAt: Double = Date().timeIntervalSince1970,
        tags: [String] = []
    ) {
        self.id = id
        self.shortId = shortId
        self.filename = filename
        self.filePath = filePath
        self.originalFilename = originalFilename
        self.originalSha256 = originalSha256
        self.currentSha256 = currentSha256
        self.pixelHash = pixelHash
        self.dhash = dhash
        self.width = width
        self.height = height
        self.fileSize = fileSize
        self.fileExtension = fileExtension
        self.characterId = characterId
        self.secondaryCharacterIds = secondaryCharacterIds.filter { $0 != characterId }
        self.projectId = projectId
        self.storyChapter = storyChapter
        self.rating = rating
        self.prompt = prompt
        self.negativePrompt = negativePrompt
        self.modelName = modelName
        self.seed = seed
        self.sourceTool = sourceTool
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.tags = tags
    }

    public var fileURL: URL {
        URL(fileURLWithPath: filePath)
    }

    public var isInStory: Bool {
        !(storyChapter ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var allCharacterIds: [String] {
        var result: [String] = []
        if let cid = characterId, !cid.isEmpty {
            result.append(cid)
        }
        for sec in secondaryCharacterIds where !sec.isEmpty && !result.contains(sec) {
            result.append(sec)
        }
        return result
    }

    public func containsCharacter(_ id: String) -> Bool {
        characterId == id || secondaryCharacterIds.contains(id)
    }

    public var hasAnyCharacter: Bool {
        characterId != nil || !secondaryCharacterIds.isEmpty
    }

    public var workflowStage: WorkflowStage? {
        for tag in tags {
            if let stage = WorkflowStage.stage(forTagName: tag) {
                return stage
            }
        }
        return nil
    }

    public var isFinished: Bool {
        workflowStage == .ready
    }

    public var megapixelsText: String {
        guard width > 0, height > 0 else { return "—" }
        let mp = Double(width * height) / 1_000_000.0
        return String(format: "%.1f MP", mp)
    }

    public var fileSizeText: String {
        guard fileSize > 0 else { return "—" }
        return ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }

    public var aspectRatioText: String {
        Self.formatAspectRatio(width: width, height: height)
    }

    public static func formatAspectRatio(width: Int, height: Int) -> String {
        guard width > 0, height > 0 else { return "—" }
        func gcd(_ a: Int, _ b: Int) -> Int {
            b == 0 ? a : gcd(b, a % b)
        }
        let divisor = gcd(width, height)
        let w = width / divisor
        let h = height / divisor
        if w <= 32 && h <= 32 {
            return "\(w):\(h)"
        }
        return String(format: "%.2f:1", Double(width) / Double(height))
    }
}

public struct EmbeddedOmniVaultMetadata: Codable, Equatable, Sendable {
    public var id: String
    public var character: String?
    public var tags: [String]
    public var pixelHash: String
    public var version: Int

    public init(id: String, character: String? = nil, tags: [String] = [], pixelHash: String, version: Int = 1) {
        self.id = id
        self.character = character
        self.tags = tags
        self.pixelHash = pixelHash
        self.version = version
    }
}

public enum TriageDecision: String, CaseIterable, Sendable {
    case undecided
    case keep
    case reject
}

public struct TriageItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let sourceURL: URL
    public let filename: String
    public let width: Int
    public let height: Int
    public let fileSize: Int64
    public let originalSha256: String
    public let pixelHash: String
    public let dhash: UInt64
    public let prompt: String?
    public let negativePrompt: String?
    public let modelName: String?
    public let seed: String?
    public let sourceTool: String
    public let embeddedMeta: EmbeddedOmniVaultMetadata?
    public var duplicateOfAsset: VaultAsset?
    public var decision: TriageDecision
    public var assignedCharacterId: String?
    public var assignedSecondaryCharacterIds: Set<String> = []
    public var assignedTags: Set<String>
    public var autoTaggedTags: Set<String> = []
    public var isCharacterAutoDetected: Bool = false

    public init(
        id: String,
        sourceURL: URL,
        filename: String,
        width: Int,
        height: Int,
        fileSize: Int64,
        originalSha256: String,
        pixelHash: String,
        dhash: UInt64,
        prompt: String?,
        negativePrompt: String?,
        modelName: String?,
        seed: String?,
        sourceTool: String,
        embeddedMeta: EmbeddedOmniVaultMetadata?,
        duplicateOfAsset: VaultAsset? = nil,
        decision: TriageDecision = .undecided,
        assignedCharacterId: String? = nil,
        assignedSecondaryCharacterIds: Set<String> = [],
        assignedTags: Set<String> = [],
        autoTaggedTags: Set<String> = [],
        isCharacterAutoDetected: Bool = false
    ) {
        self.id = id
        self.sourceURL = sourceURL
        self.filename = filename
        self.width = width
        self.height = height
        self.fileSize = fileSize
        self.originalSha256 = originalSha256
        self.pixelHash = pixelHash
        self.dhash = dhash
        self.prompt = prompt
        self.negativePrompt = negativePrompt
        self.modelName = modelName
        self.seed = seed
        self.sourceTool = sourceTool
        self.embeddedMeta = embeddedMeta
        self.duplicateOfAsset = duplicateOfAsset
        self.decision = decision
        self.assignedCharacterId = assignedCharacterId
        self.assignedSecondaryCharacterIds = assignedSecondaryCharacterIds.filter { $0 != assignedCharacterId }
        self.assignedTags = assignedTags
        self.autoTaggedTags = autoTaggedTags
        self.isCharacterAutoDetected = isCharacterAutoDetected
    }

    public var isDuplicate: Bool {
        duplicateOfAsset != nil
    }

    public var hasAutoDetections: Bool {
        !autoTaggedTags.isEmpty || isCharacterAutoDetected
    }

    public var megapixelsText: String {
        guard width > 0, height > 0 else { return "—" }
        let mp = Double(width * height) / 1_000_000.0
        return String(format: "%.1f MP", mp)
    }

    public var fileSizeText: String {
        guard fileSize > 0 else { return "—" }
        return ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }

    public var aspectRatioText: String {
        VaultAsset.formatAspectRatio(width: width, height: height)
    }
}

public enum TriageImportAction: String, CaseIterable, Sendable {
    case copy
    case move

    public var label: String {
        switch self {
        case .copy: return "Copy (Keep Original)"
        case .move: return "Move (Into Vault)"
        }
    }
}

public enum TriageRejectAction: String, CaseIterable, Sendable {
    case removeOnly
    case moveToTrash

    public var label: String {
        switch self {
        case .removeOnly: return "Remove from Triage Only"
        case .moveToTrash: return "Move to macOS Trash"
        }
    }
}

public enum StoryUsageFilter: String, CaseIterable, Sendable {
    case all
    case unassigned
    case inStory

    public var label: String {
        switch self {
        case .all: return "All"
        case .unassigned: return "Unused"
        case .inStory: return "In Story"
        }
    }
}

public enum VaultQuickIssueFilter: String, Equatable, Sendable {
    case none
    case untagged
    case noPrompt
    case underTagged
    case lowResolution
    case aspectOutlier
    case missingFile
    case metadataOutOfSync
    case unusedGems

    public var label: String {
        switch self {
        case .none: return ""
        case .untagged: return "Untagged Only"
        case .noPrompt: return "No Prompt Only"
        case .underTagged: return "Under-Tagged Only"
        case .lowResolution: return "Low Resolution Only"
        case .aspectOutlier: return "Aspect Outlier Only"
        case .missingFile: return "Missing Disk File Only"
        case .metadataOutOfSync: return "Metadata Out-of-Sync Only"
        case .unusedGems: return "Unused Gems Only"
        }
    }
}

public struct VaultHealthReport: Sendable {
    public let totalAssets: Int
    public let missingFileAssets: [VaultAsset]
    public let metadataOutOfSyncAssets: [VaultAsset]
    public let untaggedAssets: [VaultAsset]
    public let noCharacterAssets: [VaultAsset]
    public let noPromptAssets: [VaultAsset]

    public var issueCount: Int {
        missingFileAssets.count + metadataOutOfSyncAssets.count
    }

    public init(
        totalAssets: Int,
        missingFileAssets: [VaultAsset],
        metadataOutOfSyncAssets: [VaultAsset],
        untaggedAssets: [VaultAsset],
        noCharacterAssets: [VaultAsset],
        noPromptAssets: [VaultAsset]
    ) {
        self.totalAssets = totalAssets
        self.missingFileAssets = missingFileAssets
        self.metadataOutOfSyncAssets = metadataOutOfSyncAssets
        self.untaggedAssets = untaggedAssets
        self.noCharacterAssets = noCharacterAssets
        self.noPromptAssets = noPromptAssets
    }
}

public enum FinishFilterMode: String, CaseIterable, Identifiable, Sendable {
    case all
    case incomplete
    case complete
    case open
    case rework
    case upscaling
    case finished
    case unfinished
    case bubblesOpen
    case bubblesDone

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .all: return "All"
        case .incomplete: return "Incomplete"
        case .complete: return "Complete ✓"
        case .open: return "Art Open"
        case .rework: return "Rework"
        case .upscaling: return "Upscaling"
        case .finished: return "Art Ready"
        case .unfinished: return "Art Unfinished"
        case .bubblesOpen: return "Bubbles Open"
        case .bubblesDone: return "Bubbles Done"
        }
    }
}

public struct StoryPageEntry: Identifiable, Sendable {
    public var id: String { placement.id }
    public let globalPageNumber: Int
    public let chapterIndex: Int
    public let chapter: StoryChapter
    public let beatIndex: Int
    public let beat: StoryBeat
    public let placement: StoryPlacement
    public let asset: VaultAsset
    public let isFilePresent: Bool

    public var isArtReady: Bool { asset.isFinished }
    public var isSpeechBubbleDone: Bool { placement.isSpeechBubbleDone }
    public var isFullyComplete: Bool { asset.isFinished && placement.isSpeechBubbleDone }

    public init(
        globalPageNumber: Int,
        chapterIndex: Int,
        chapter: StoryChapter,
        beatIndex: Int,
        beat: StoryBeat,
        placement: StoryPlacement,
        asset: VaultAsset,
        isFilePresent: Bool
    ) {
        self.globalPageNumber = globalPageNumber
        self.chapterIndex = chapterIndex
        self.chapter = chapter
        self.beatIndex = beatIndex
        self.beat = beat
        self.placement = placement
        self.asset = asset
        self.isFilePresent = isFilePresent
    }
}
