import Foundation

// MARK: - Workspace 2 Navigation

/// Primary navigation destinations for Workspace 2 (AI-Manga Production Manager).
public enum W2Tab: String, CaseIterable, Identifiable, Sendable {
    case dashboard
    case characters
    case planner
    case candidates
    case qc
    case settings

    public var id: String { rawValue }

    public static var primaryTabs: [W2Tab] {
        [.dashboard, .characters, .planner, .candidates, .qc]
    }

    public var title: String {
        switch self {
        case .dashboard: return "Dashboard"
        case .characters: return "Characters"
        case .planner: return "Planner"
        case .candidates: return "Candidates"
        case .qc: return "QC & Export"
        case .settings: return "Settings"
        }
    }

    public var subtitle: String {
        switch self {
        case .dashboard: return "Production overview, timeline & T-14 freeze"
        case .characters: return "Consistent identities, prompt baselines & references"
        case .planner: return "Sections, chapters, spreads & page variables"
        case .candidates: return "Non-destructive page iterations & winner selection"
        case .qc: return "Production safeguards & Phase 2 readiness"
        case .settings: return "Workspace & database settings"
        }
    }

    public var icon: OmniIcon.IconType {
        switch self {
        case .dashboard: return .grid
        case .characters: return .characters
        case .planner: return .storyboard
        case .candidates: return .photo
        case .qc: return .shield
        case .settings: return .settings
        }
    }

    public var keyboardShortcutHint: String? {
        switch self {
        case .dashboard: return "⌘1"
        case .characters: return "⌘2"
        case .planner: return "⌘3"
        case .candidates: return "⌘4"
        case .qc: return "⌘5"
        case .settings: return "⌘,"
        }
    }

    public var supportsInspector: Bool {
        self != .settings
    }
}

// MARK: - Domain Enums

public enum W2BackgroundPreference: String, CaseIterable, Identifiable, Codable, Sendable {
    case minimal = "minimal"
    case white = "white"
    case solidTone = "solid_tone"
    case detailedOptional = "detailed_optional"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .minimal: return "Minimal / Monochrome"
        case .white: return "White / Empty"
        case .solidTone: return "Solid Tone"
        case .detailedOptional: return "Detailed (Sparingly)"
        }
    }

    public var promptDescription: String {
        switch self {
        case .minimal: return "minimal monochrome background, sparse architectural lines"
        case .white: return "clean white empty background, full focus on subject silhouette"
        case .solidTone: return "solid grey screentone backdrop, atmospheric negative space"
        case .detailedOptional: return "controlled detailed environment anchored behind subject"
        }
    }
}

public enum W2SceneTransitionCut: String, CaseIterable, Identifiable, Codable, Sendable {
    case unspecified = "unspecified"
    case actionToAction = "action_to_action"
    case subjectToSubject = "subject_to_subject"
    case momentToMoment = "moment_to_moment"
    case sceneToScene = "scene_to_scene"
    case aspectToAspect = "aspect_to_aspect"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .unspecified: return "Unspecified"
        case .actionToAction: return "Action-to-Action"
        case .subjectToSubject: return "Subject-to-Subject"
        case .momentToMoment: return "Moment-to-Moment"
        case .sceneToScene: return "Scene-to-Scene"
        case .aspectToAspect: return "Aspect-to-Aspect"
        }
    }

    public var guidanceHint: String {
        switch self {
        case .unspecified: return "Pick a clear visual progression from the previous page"
        case .actionToAction: return "Show the next physical beat of the same action"
        case .subjectToSubject: return "Cut to another subject or reaction in the same scene"
        case .momentToMoment: return "Tightly step a fraction of a second forward"
        case .sceneToScene: return "Jump location or time with clear spatial reset"
        case .aspectToAspect: return "Shift focus to mood, object, or environmental detail"
        }
    }
}

public enum W2ChapterStatus: String, CaseIterable, Identifiable, Codable, Sendable {
    case planned = "planned"
    case drafting = "drafting"
    case candidatesInReview = "candidates_in_review"
    case selectedReady = "selected_ready"
    case exported = "exported"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .planned: return "Planned"
        case .drafting: return "Drafting"
        case .candidatesInReview: return "Reviewing"
        case .selectedReady: return "Ready"
        case .exported: return "Exported"
        }
    }
}

public enum W2PageImageStatus: String, CaseIterable, Identifiable, Codable, Sendable {
    case noCandidates = "no_candidates"
    case candidatesAvailable = "candidates_available"
    case selected = "selected"
    case qcFlagged = "qc_flagged"
    case qcPassed = "qc_passed"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .noCandidates: return "No Candidates"
        case .candidatesAvailable: return "Candidates"
        case .selected: return "Selected"
        case .qcFlagged: return "QC Flagged"
        case .qcPassed: return "QC Passed"
        }
    }
}

public enum W2PageQCStatus: String, CaseIterable, Identifiable, Codable, Sendable {
    case pending = "pending"
    case pass = "pass"
    case needsFix = "needs_fix"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .pending: return "Pending"
        case .pass: return "Pass"
        case .needsFix: return "Needs Fix"
        }
    }
}

public enum W2QCPriority: String, CaseIterable, Identifiable, Codable, Sendable {
    case p1 = "p1"
    case p2 = "p2"
    case p3 = "p3"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .p1: return "P1 — Must Fix"
        case .p2: return "P2 — Should Fix"
        case .p3: return "P3 — Nice to Have"
        }
    }
}

public enum W2QCIssueStatus: String, CaseIterable, Identifiable, Codable, Sendable {
    case open = "open"
    case resolved = "resolved"
    case deferred = "deferred"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .open: return "Open"
        case .resolved: return "Resolved"
        case .deferred: return "Deferred"
        }
    }
}

public enum W2ExportType: String, CaseIterable, Identifiable, Codable, Sendable {
    case testPdf = "test_pdf"
    case spreadPdf = "spread_pdf"
    case assetBundle = "asset_bundle"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .testPdf: return "Test PDF"
        case .spreadPdf: return "Spread PDF"
        case .assetBundle: return "Asset Bundle"
        }
    }
}

// MARK: - Project Config & T-14 Gate

public struct W2DeadlineHistoryEntry: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public var previousDeadline: String?
    public var newDeadline: String?
    public var reason: String
    public var changedAt: Double

    public init(
        id: String = UUID().uuidString,
        previousDeadline: String?,
        newDeadline: String?,
        reason: String,
        changedAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.previousDeadline = previousDeadline
        self.newDeadline = newDeadline
        self.reason = reason
        self.changedAt = changedAt
    }
}

public enum W2TMinus14Phase: String, Equatable, Sendable {
    case unset
    case preFreeze
    case insideFreezeWindow
    case pastDeadline
}

public struct W2TMinus14Status: Equatable, Sendable {
    public let phase: W2TMinus14Phase
    public let headline: String
    public let detail: String
    public let daysUntilFreeze: Int?
    public let daysUntilDeadline: Int?

    public init(
        phase: W2TMinus14Phase,
        headline: String,
        detail: String,
        daysUntilFreeze: Int?,
        daysUntilDeadline: Int?
    ) {
        self.phase = phase
        self.headline = headline
        self.detail = detail
        self.daysUntilFreeze = daysUntilFreeze
        self.daysUntilDeadline = daysUntilDeadline
    }
}

public struct W2ProjectConfig: Equatable, Sendable {
    public let projectId: String
    public var publicationFormat: String
    public var trimWidthMm: Double
    public var trimHeightMm: Double
    public var bleedMm: Double
    public var dpi: Int
    public var colorSpace: String
    public var readingDirection: String
    public var defaultPagesPerChapter: Int
    public var softWarnMaxPagesPerChapter: Int
    public var targetDeadline: String?
    public var tMinus14Date: String?
    public var deadlineHistory: [W2DeadlineHistoryEntry]
    public var globalStylePrompt: String
    public var globalConstraintsPrompt: String
    public var updatedAt: Double

    public static let defaultStylePrompt = "black and white monochrome manga ink linework, crisp screentone shading, clean negative space, consistent stroke weight"
    public static let defaultConstraintsPrompt = "single full-page composition, no text bubbles, no SFX text, no watermarks, clear foreground silhouette, minimal background"

    public init(
        projectId: String,
        publicationFormat: String = "Manga / Comic",
        trimWidthMm: Double = 148.0,
        trimHeightMm: Double = 210.0,
        bleedMm: Double = 3.0,
        dpi: Int = 300,
        colorSpace: String = "Grayscale",
        readingDirection: String = "RTL",
        defaultPagesPerChapter: Int = 12,
        softWarnMaxPagesPerChapter: Int = 16,
        targetDeadline: String? = nil,
        tMinus14Date: String? = nil,
        deadlineHistory: [W2DeadlineHistoryEntry] = [],
        globalStylePrompt: String = W2ProjectConfig.defaultStylePrompt,
        globalConstraintsPrompt: String = W2ProjectConfig.defaultConstraintsPrompt,
        updatedAt: Double = Date().timeIntervalSince1970
    ) {
        self.projectId = projectId
        self.publicationFormat = publicationFormat
        self.trimWidthMm = trimWidthMm
        self.trimHeightMm = trimHeightMm
        self.bleedMm = bleedMm
        self.dpi = dpi
        self.colorSpace = colorSpace
        self.readingDirection = readingDirection
        self.defaultPagesPerChapter = defaultPagesPerChapter
        self.softWarnMaxPagesPerChapter = softWarnMaxPagesPerChapter
        self.targetDeadline = targetDeadline
        self.tMinus14Date = tMinus14Date ?? Self.computeTMinus14Date(from: targetDeadline)
        self.deadlineHistory = deadlineHistory
        self.globalStylePrompt = globalStylePrompt
        self.globalConstraintsPrompt = globalConstraintsPrompt
        self.updatedAt = updatedAt
    }

    /// Computes YYYY-MM-DD strictly 14 calendar days prior to an ISO date string.
    public static func computeTMinus14Date(from isoDate: String?) -> String? {
        guard let date = parseISODate(isoDate) else { return nil }
        guard let shifted = Calendar(identifier: .gregorian).date(byAdding: .day, value: -14, to: date) else {
            return nil
        }
        return formatISODate(shifted)
    }

    public static func parseISODate(_ raw: String?) -> Date? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: trimmed)
    }

    public static func formatISODate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    public static func localCalendarDayStart(for date: Date = Date()) -> Date {
        let localCal = Calendar.current
        let comps = localCal.dateComponents([.year, .month, .day], from: date)
        var utcCal = Calendar(identifier: .gregorian)
        utcCal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return utcCal.date(from: comps) ?? date
    }

    public func evaluateTMinus14Status(referenceDate: Date = Date()) -> W2TMinus14Status {
        guard let deadlineDate = Self.parseISODate(targetDeadline) else {
            return W2TMinus14Status(
                phase: .unset,
                headline: "Deadline Unset",
                detail: "Set Target Deadline in Dashboard to activate T-14 feature freeze.",
                daysUntilFreeze: nil,
                daysUntilDeadline: nil
            )
        }

        let todayUTC = Self.localCalendarDayStart(for: referenceDate)
        let utcCal = {
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
            return cal
        }()
        let freezeDate = Self.parseISODate(tMinus14Date)
            ?? utcCal.date(byAdding: .day, value: -14, to: deadlineDate)
            ?? deadlineDate

        let daysToDeadline = utcCal.dateComponents([.day], from: todayUTC, to: deadlineDate).day ?? 0
        let daysToFreeze = utcCal.dateComponents([.day], from: todayUTC, to: freezeDate).day ?? 0
        let freezeLabel = Self.formatISODate(freezeDate)

        if daysToDeadline < 0 {
            return W2TMinus14Status(
                phase: .pastDeadline,
                headline: "Deadline +\(abs(daysToDeadline))d",
                detail: "Target deadline passed (\(targetDeadline ?? "")). Complete final review or record a schedule change.",
                daysUntilFreeze: daysToFreeze,
                daysUntilDeadline: daysToDeadline
            )
        } else if daysToFreeze <= 0 {
            return W2TMinus14Status(
                phase: .insideFreezeWindow,
                headline: "T-14 Freeze (\(daysToDeadline)d left)",
                detail: "Active feature freeze since \(freezeLabel). Only P1 bugfixes, QC, and final export.",
                daysUntilFreeze: daysToFreeze,
                daysUntilDeadline: daysToDeadline
            )
        } else {
            return W2TMinus14Status(
                phase: .preFreeze,
                headline: "T-14 in \(daysToFreeze)d",
                detail: "Content freeze starts \(freezeLabel) · Target deadline \(targetDeadline ?? "").",
                daysUntilFreeze: daysToFreeze,
                daysUntilDeadline: daysToDeadline
            )
        }
    }
}

// MARK: - Core Production Entities

public struct W2CharacterProfile: Identifiable, Equatable, Sendable {
    public let characterId: String
    public let projectId: String
    public var visualIdentitySummary: String
    public var promptBaseline: String
    public var promptConstraints: String
    public var approvedReferenceAssetIds: [String]
    public var signatureProps: String
    public var updatedAt: Double

    public var id: String { characterId }

    public init(
        characterId: String,
        projectId: String,
        visualIdentitySummary: String = "",
        promptBaseline: String = "",
        promptConstraints: String = "",
        approvedReferenceAssetIds: [String] = [],
        signatureProps: String = "",
        updatedAt: Double = Date().timeIntervalSince1970
    ) {
        self.characterId = characterId
        self.projectId = projectId
        self.visualIdentitySummary = visualIdentitySummary
        self.promptBaseline = promptBaseline
        self.promptConstraints = promptConstraints
        self.approvedReferenceAssetIds = approvedReferenceAssetIds
        self.signatureProps = signatureProps
        self.updatedAt = updatedAt
    }
}

public struct W2Section: Identifiable, Equatable, Sendable {
    public let id: String
    public let projectId: String
    public var title: String
    public var subtitle: String
    public var sortOrder: Int
    public var createdAt: Double

    public init(
        id: String = UUID().uuidString,
        projectId: String,
        title: String,
        subtitle: String = "",
        sortOrder: Int = 0,
        createdAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.projectId = projectId
        self.title = title
        self.subtitle = subtitle
        self.sortOrder = sortOrder
        self.createdAt = createdAt
    }
}

public struct W2Chapter: Identifiable, Equatable, Sendable {
    public let id: String
    public let projectId: String
    public var sectionId: String
    public var chapterNumber: Int
    public var title: String
    public var targetPageCount: Int
    public var storySummary: String
    public var status: W2ChapterStatus
    public var overLimitJustification: String
    public var sortOrder: Int
    public var createdAt: Double
    public var updatedAt: Double

    public init(
        id: String = UUID().uuidString,
        projectId: String,
        sectionId: String,
        chapterNumber: Int,
        title: String,
        targetPageCount: Int = 12,
        storySummary: String = "",
        status: W2ChapterStatus = .planned,
        overLimitJustification: String = "",
        sortOrder: Int = 0,
        createdAt: Double = Date().timeIntervalSince1970,
        updatedAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.projectId = projectId
        self.sectionId = sectionId
        self.chapterNumber = chapterNumber
        self.title = title
        self.targetPageCount = targetPageCount
        self.storySummary = storySummary
        self.status = status
        self.overLimitJustification = overLimitJustification
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct W2Page: Identifiable, Equatable, Sendable {
    public let id: String
    public let projectId: String
    public let chapterId: String
    public var pageNumber: Int
    public var spreadNumber: Int
    public var isSpreadSplash: Bool
    public var sceneDescription: String
    public var poseAction: String
    public var expression: String
    public var cameraShot: String
    public var backgroundPreference: W2BackgroundPreference
    public var focusNote: String
    public var transitionCut: W2SceneTransitionCut
    public var changeFromPrevious: String
    public var primaryCharacterId: String?
    public var secondaryCharacterIds: [String]
    public var hasMultipleCharactersFlag: Bool
    public var hasPropsFlag: Bool
    public var complexBackgroundFlag: Bool
    public var promptOverride: String?
    public var specialInstructions: String
    public var imageStatus: W2PageImageStatus
    public var selectedCandidateId: String?
    public var qcStatus: W2PageQCStatus
    public var qcNotes: String
    public var sortOrder: Int
    public var createdAt: Double
    public var updatedAt: Double

    public init(
        id: String = UUID().uuidString,
        projectId: String,
        chapterId: String,
        pageNumber: Int,
        spreadNumber: Int? = nil,
        isSpreadSplash: Bool = false,
        sceneDescription: String = "",
        poseAction: String = "",
        expression: String = "",
        cameraShot: String = "",
        backgroundPreference: W2BackgroundPreference = .minimal,
        focusNote: String = "",
        transitionCut: W2SceneTransitionCut = .unspecified,
        changeFromPrevious: String = "",
        primaryCharacterId: String? = nil,
        secondaryCharacterIds: [String] = [],
        hasMultipleCharactersFlag: Bool = false,
        hasPropsFlag: Bool = false,
        complexBackgroundFlag: Bool = false,
        promptOverride: String? = nil,
        specialInstructions: String = "",
        imageStatus: W2PageImageStatus = .noCandidates,
        selectedCandidateId: String? = nil,
        qcStatus: W2PageQCStatus = .pending,
        qcNotes: String = "",
        sortOrder: Int? = nil,
        createdAt: Double = Date().timeIntervalSince1970,
        updatedAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.projectId = projectId
        self.chapterId = chapterId
        self.pageNumber = pageNumber
        self.spreadNumber = spreadNumber ?? Self.computeSpreadNumber(forPageNumber: pageNumber)
        self.isSpreadSplash = isSpreadSplash
        self.sceneDescription = sceneDescription
        self.poseAction = poseAction
        self.expression = expression
        self.cameraShot = cameraShot
        self.backgroundPreference = backgroundPreference
        self.focusNote = focusNote
        self.transitionCut = transitionCut
        self.changeFromPrevious = changeFromPrevious
        self.primaryCharacterId = primaryCharacterId
        self.secondaryCharacterIds = secondaryCharacterIds.filter { $0 != primaryCharacterId }
        self.hasMultipleCharactersFlag = hasMultipleCharactersFlag
        self.hasPropsFlag = hasPropsFlag
        self.complexBackgroundFlag = complexBackgroundFlag
        self.promptOverride = promptOverride
        self.specialInstructions = specialInstructions
        self.imageStatus = imageStatus
        self.selectedCandidateId = selectedCandidateId
        self.qcStatus = qcStatus
        self.qcNotes = qcNotes
        self.sortOrder = sortOrder ?? (pageNumber - 1)
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public static func computeSpreadNumber(forPageNumber pageNumber: Int) -> Int {
        (max(1, pageNumber) + 1) / 2
    }

    public var effectiveMultiCharacterWarning: Bool {
        hasMultipleCharactersFlag || !secondaryCharacterIds.isEmpty
    }

    public var effectiveComplexBackgroundWarning: Bool {
        complexBackgroundFlag || backgroundPreference == .detailedOptional
    }

    public var hasCoreVisualSpec: Bool {
        let hasScene = !sceneDescription.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasPose = !poseAction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return hasScene || hasPose
    }

    public var isMissingChangeFromPrevious: Bool {
        pageNumber > 1 && changeFromPrevious.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

public struct W2PageCandidate: Identifiable, Equatable, Sendable {
    public let id: String
    public let projectId: String
    public let pageId: String
    public var assetId: String?
    public var versionNumber: Int
    public var filePath: String
    public var originalFilename: String
    public var sha256: String
    public var dhash: UInt64
    public var width: Int
    public var height: Int
    public var fileSize: Int64
    public var promptUsed: String
    public var modelName: String?
    public var seed: String?
    public var isSelected: Bool
    public var isRejected: Bool
    public var rejectionNote: String
    public var notes: String
    public var createdAt: Double

    public var fileURL: URL {
        URL(fileURLWithPath: filePath)
    }

    public init(
        id: String = UUID().uuidString,
        projectId: String,
        pageId: String,
        assetId: String? = nil,
        versionNumber: Int,
        filePath: String,
        originalFilename: String,
        sha256: String = "",
        dhash: UInt64 = 0,
        width: Int = 0,
        height: Int = 0,
        fileSize: Int64 = 0,
        promptUsed: String = "",
        modelName: String? = nil,
        seed: String? = nil,
        isSelected: Bool = false,
        isRejected: Bool = false,
        rejectionNote: String = "",
        notes: String = "",
        createdAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.projectId = projectId
        self.pageId = pageId
        self.assetId = assetId
        self.versionNumber = versionNumber
        self.filePath = filePath
        self.originalFilename = originalFilename
        self.sha256 = sha256
        self.dhash = dhash
        self.width = width
        self.height = height
        self.fileSize = fileSize
        self.promptUsed = promptUsed
        self.modelName = modelName
        self.seed = seed
        self.isSelected = isSelected
        self.isRejected = isRejected
        self.rejectionNote = rejectionNote
        self.notes = notes
        self.createdAt = createdAt
    }
}

// MARK: - QC & Phase 2 Persistence Models

public struct W2QCIssue: Identifiable, Equatable, Sendable {
    public let id: String
    public let projectId: String
    public var chapterId: String?
    public var pageId: String?
    public var priority: W2QCPriority
    public var title: String
    public var description: String
    public var status: W2QCIssueStatus
    public var createdAt: Double
    public var updatedAt: Double

    public init(
        id: String = UUID().uuidString,
        projectId: String,
        chapterId: String? = nil,
        pageId: String? = nil,
        priority: W2QCPriority = .p2,
        title: String,
        description: String = "",
        status: W2QCIssueStatus = .open,
        createdAt: Double = Date().timeIntervalSince1970,
        updatedAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.projectId = projectId
        self.chapterId = chapterId
        self.pageId = pageId
        self.priority = priority
        self.title = title
        self.description = description
        self.status = status
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct W2ChecklistItemState: Identifiable, Equatable, Sendable {
    public let id: String
    public let projectId: String
    public var category: String
    public var itemKey: String
    public var label: String
    public var isChecked: Bool
    public var notes: String
    public var updatedAt: Double

    public init(
        id: String = UUID().uuidString,
        projectId: String,
        category: String,
        itemKey: String,
        label: String,
        isChecked: Bool = false,
        notes: String = "",
        updatedAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.projectId = projectId
        self.category = category
        self.itemKey = itemKey
        self.label = label
        self.isChecked = isChecked
        self.notes = notes
        self.updatedAt = updatedAt
    }
}

public struct W2ExportRecord: Identifiable, Equatable, Sendable {
    public let id: String
    public let projectId: String
    public var exportType: W2ExportType
    public var outputPath: String
    public var chapterIds: [String]
    public var pageCount: Int
    public var notes: String
    public var createdAt: Double

    public init(
        id: String = UUID().uuidString,
        projectId: String,
        exportType: W2ExportType,
        outputPath: String,
        chapterIds: [String] = [],
        pageCount: Int = 0,
        notes: String = "",
        createdAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.projectId = projectId
        self.exportType = exportType
        self.outputPath = outputPath
        self.chapterIds = chapterIds
        self.pageCount = pageCount
        self.notes = notes
        self.createdAt = createdAt
    }
}

// MARK: - Spread Progression Scaffold

public struct W2SpreadBeatSeed: Sendable {
    public let spreadNumber: Int
    public let label: String
    public let leftFocus: String
    public let rightFocus: String
    public let defaultCut: W2SceneTransitionCut
}

public enum W2SpreadScaffold {
    public enum Preset: String, CaseIterable, Identifiable, Sendable {
        case empty = "empty"
        case standard10Pages = "standard_10"
        case standard12Pages = "standard_12"

        public var id: String { rawValue }

        public var displayName: String {
            switch self {
            case .empty: return "Blank Chapter"
            case .standard10Pages: return "10 Pages (5 Spreads)"
            case .standard12Pages: return "12 Pages (6 Spreads)"
            }
        }

        public var targetPages: Int {
            switch self {
            case .empty: return 0
            case .standard10Pages: return 10
            case .standard12Pages: return 12
            }
        }
    }

    public static let sixSpreadBeats: [W2SpreadBeatSeed] = [
        W2SpreadBeatSeed(
            spreadNumber: 1,
            label: "Intro",
            leftFocus: "Establish setting & initial atmosphere",
            rightFocus: "Introduce main character before the shift",
            defaultCut: .sceneToScene
        ),
        W2SpreadBeatSeed(
            spreadNumber: 2,
            label: "Conflict / Tension",
            leftFocus: "Inciting obstacle enters the frame",
            rightFocus: "Immediate emotional or tactical reaction",
            defaultCut: .subjectToSubject
        ),
        W2SpreadBeatSeed(
            spreadNumber: 3,
            label: "Discovery / Turn",
            leftFocus: "Clue or realization changes stakes",
            rightFocus: "Decision to commit or escalate",
            defaultCut: .aspectToAspect
        ),
        W2SpreadBeatSeed(
            spreadNumber: 4,
            label: "Peak Action / Emotion",
            leftFocus: "Wind-up or rising tension",
            rightFocus: "Strongest visual peak moment on the turn",
            defaultCut: .actionToAction
        ),
        W2SpreadBeatSeed(
            spreadNumber: 5,
            label: "Climax / Consequence",
            leftFocus: "Decisive impact or confrontation",
            rightFocus: "Visible fallout and aftermath",
            defaultCut: .momentToMoment
        ),
        W2SpreadBeatSeed(
            spreadNumber: 6,
            label: "Resolution / Cliffhanger",
            leftFocus: "Quiet decompression beat",
            rightFocus: "Closing image or chapter hook",
            defaultCut: .sceneToScene
        )
    ]

    public static func generatePages(
        projectId: String,
        chapterId: String,
        preset: Preset
    ) -> [W2Page] {
        let spreadCount = preset.targetPages / 2
        guard spreadCount > 0 else { return [] }

        var pages: [W2Page] = []
        var pageNum = 1
        for spreadIdx in 0..<spreadCount {
            let beat = sixSpreadBeats[min(spreadIdx, sixSpreadBeats.count - 1)]
            let spreadNum = spreadIdx + 1

            let leftPage = W2Page(
                projectId: projectId,
                chapterId: chapterId,
                pageNumber: pageNum,
                spreadNumber: spreadNum,
                cameraShot: spreadNum == 1 ? "Wide establishing shot" : "Medium shot",
                focusNote: "Spread \(spreadNum) (\(beat.label)): \(beat.leftFocus)",
                transitionCut: pageNum == 1 ? .unspecified : beat.defaultCut,
                sortOrder: pageNum - 1
            )
            pages.append(leftPage)
            pageNum += 1

            let rightPage = W2Page(
                projectId: projectId,
                chapterId: chapterId,
                pageNumber: pageNum,
                spreadNumber: spreadNum,
                cameraShot: spreadNum == 4 ? "Dramatic medium close-up" : "Medium close-up",
                focusNote: "Spread \(spreadNum) (\(beat.label)): \(beat.rightFocus)",
                transitionCut: beat.defaultCut,
                sortOrder: pageNum - 1
            )
            pages.append(rightPage)
            pageNum += 1
        }
        return pages
    }
}
