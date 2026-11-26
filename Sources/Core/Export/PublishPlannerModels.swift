import Foundation

// MARK: - Print & Planner Units

public enum PrintMeasurementUnit: String, CaseIterable, Identifiable, Codable, Sendable {
    case millimeters = "mm"
    case inches = "in"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .millimeters: return "Millimeters (mm)"
        case .inches: return "Inches (in)"
        }
    }

    public var shortLabel: String { rawValue }
}

public enum PrintPageCountSource: String, CaseIterable, Identifiable, Codable, Sendable {
    case targetPages = "target_pages"
    case mergedPdfPages = "merged_pdf_pages"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .targetPages: return "Target Pages"
        case .mergedPdfPages: return "Merged Chapter PDFs"
        }
    }
}

// MARK: - Global Publication Planner Settings (`UserDefaults`)

public struct PublishPlannerSettings: Codable, Equatable, Sendable {
    public var missingArtPagesPerDay: Double
    public var unfinishedArtPagesPerDay: Double
    public var speechBubblesPagesPerDay: Double
    public var coverAndProofreadingDays: Double
    public var printUploadBufferDays: Double
    public var workingWeekdays: Set<Int> // Foundation weekday: 1=Sun ... 7=Sat
    public var contingencyPercent: Double
    public var onTrackBufferDays: Double
    public var defaultPrintUnit: PrintMeasurementUnit

    public static let defaultWorkingWeekdays: Set<Int> = [2, 3, 4, 5, 6] // Mon - Fri

    public static let `default` = PublishPlannerSettings(
        missingArtPagesPerDay: 5.0,
        unfinishedArtPagesPerDay: 12.0,
        speechBubblesPagesPerDay: 15.0,
        coverAndProofreadingDays: 3.0,
        printUploadBufferDays: 5.0,
        workingWeekdays: defaultWorkingWeekdays,
        contingencyPercent: 10.0,
        onTrackBufferDays: 5.0,
        defaultPrintUnit: .millimeters
    )

    public init(
        missingArtPagesPerDay: Double = 5.0,
        unfinishedArtPagesPerDay: Double = 12.0,
        speechBubblesPagesPerDay: Double = 15.0,
        coverAndProofreadingDays: Double = 3.0,
        printUploadBufferDays: Double = 5.0,
        workingWeekdays: Set<Int> = defaultWorkingWeekdays,
        contingencyPercent: Double = 10.0,
        onTrackBufferDays: Double = 5.0,
        defaultPrintUnit: PrintMeasurementUnit = .millimeters
    ) {
        self.missingArtPagesPerDay = Self.clampRate(missingArtPagesPerDay)
        self.unfinishedArtPagesPerDay = Self.clampRate(unfinishedArtPagesPerDay)
        self.speechBubblesPagesPerDay = Self.clampRate(speechBubblesPagesPerDay)
        self.coverAndProofreadingDays = Self.clampDays(coverAndProofreadingDays)
        self.printUploadBufferDays = Self.clampDays(printUploadBufferDays)
        self.workingWeekdays = Self.sanitizeWeekdays(workingWeekdays)
        self.contingencyPercent = Self.clampContingency(contingencyPercent)
        self.onTrackBufferDays = Self.clampDays(onTrackBufferDays)
        self.defaultPrintUnit = defaultPrintUnit
    }

    public mutating func sanitize() {
        missingArtPagesPerDay = Self.clampRate(missingArtPagesPerDay)
        unfinishedArtPagesPerDay = Self.clampRate(unfinishedArtPagesPerDay)
        speechBubblesPagesPerDay = Self.clampRate(speechBubblesPagesPerDay)
        coverAndProofreadingDays = Self.clampDays(coverAndProofreadingDays)
        printUploadBufferDays = Self.clampDays(printUploadBufferDays)
        workingWeekdays = Self.sanitizeWeekdays(workingWeekdays)
        contingencyPercent = Self.clampContingency(contingencyPercent)
        onTrackBufferDays = Self.clampDays(onTrackBufferDays)
    }

    public static func clampRate(_ value: Double) -> Double {
        guard value.isFinite else { return 5.0 }
        return min(200.0, max(0.5, value))
    }

    public static func clampDays(_ value: Double) -> Double {
        guard value.isFinite else { return 0.0 }
        return min(60.0, max(0.0, value))
    }

    public static func clampContingency(_ value: Double) -> Double {
        guard value.isFinite else { return 10.0 }
        return min(50.0, max(0.0, value))
    }

    public static func sanitizeWeekdays(_ weekdays: Set<Int>) -> Set<Int> {
        let valid = Set(weekdays.filter { (1...7).contains($0) })
        return valid.isEmpty ? defaultWorkingWeekdays : valid
    }

    /// Encodes Foundation weekday numbers (1=Sun...7=Sat) as a bitmask (bits 0...6).
    public static func weekdaysMask(from weekdays: Set<Int>) -> Int {
        let clean = sanitizeWeekdays(weekdays)
        var mask = 0
        for day in clean {
            mask |= (1 << (day - 1))
        }
        return mask
    }

    public static func weekdays(fromMask mask: Int) -> Set<Int> {
        var result: Set<Int> = []
        for day in 1...7 where (mask & (1 << (day - 1))) != 0 {
            result.insert(day)
        }
        return sanitizeWeekdays(result)
    }

    public static func orderedWeekdaysDisplay() -> [(weekday: Int, shortName: String)] {
        [
            (2, "Mon"),
            (3, "Tue"),
            (4, "Wed"),
            (5, "Thu"),
            (6, "Fri"),
            (7, "Sat"),
            (1, "Sun")
        ]
    }
}

// MARK: - Per-Project Publish Plan & Specs (SQLite)

public struct ProjectPublishPlan: Equatable, Sendable {
    public let projectId: String

    // Schedule & Target
    public var plannedPublishAt: Double?
    public var targetPagesOverride: Int?
    public var plannedOffDays: Int

    // Per-Project Optional Planner Overrides
    public var missingArtPagesPerDayOverride: Double?
    public var unfinishedArtPagesPerDayOverride: Double?
    public var speechBubblesPagesPerDayOverride: Double?
    public var coverAndProofreadingDaysOverride: Double?
    public var printUploadBufferDaysOverride: Double?
    public var contingencyPercentOverride: Double?
    public var workingWeekdaysMaskOverride: Int?

    // Fixed Stage & Launch Sign-Off Toggles
    public var isCoverAndProofreadingDone: Bool
    public var isPrintUploadBufferDone: Bool
    public var isCopyrightVerified: Bool
    public var isProofOrdered: Bool
    public var isProofApproved: Bool

    // Print & Cover Specs (stored canonically in mm)
    public var trimPresetId: String
    public var trimWidthMm: Double
    public var trimHeightMm: Double
    public var bleedMm: Double
    public var safeMarginMm: Double
    public var paperStockPresetId: String
    public var paperCaliperMmPerPage: Double
    public var coverThicknessMm: Double
    public var pageCountSource: PrintPageCountSource
    public var frontCoverPath: String?
    public var backCoverPath: String?
    public var fullWrapCoverPath: String?

    // Release Metadata
    public var isbn13: String
    public var edition: String
    public var authorName: String
    public var publisherName: String
    public var listPrice: String

    public var updatedAt: Double

    public init(
        projectId: String,
        plannedPublishAt: Double? = nil,
        targetPagesOverride: Int? = nil,
        plannedOffDays: Int = 0,
        missingArtPagesPerDayOverride: Double? = nil,
        unfinishedArtPagesPerDayOverride: Double? = nil,
        speechBubblesPagesPerDayOverride: Double? = nil,
        coverAndProofreadingDaysOverride: Double? = nil,
        printUploadBufferDaysOverride: Double? = nil,
        contingencyPercentOverride: Double? = nil,
        workingWeekdaysMaskOverride: Int? = nil,
        isCoverAndProofreadingDone: Bool = false,
        isPrintUploadBufferDone: Bool = false,
        isCopyrightVerified: Bool = false,
        isProofOrdered: Bool = false,
        isProofApproved: Bool = false,
        trimPresetId: String = "graphic_novel_6x9",
        trimWidthMm: Double = 152.4,
        trimHeightMm: Double = 228.6,
        bleedMm: Double = 3.175,
        safeMarginMm: Double = 6.35,
        paperStockPresetId: String = "ingram_color_70",
        paperCaliperMmPerPage: Double = 0.0596,
        coverThicknessMm: Double = 0.25,
        pageCountSource: PrintPageCountSource = .targetPages,
        frontCoverPath: String? = nil,
        backCoverPath: String? = nil,
        fullWrapCoverPath: String? = nil,
        isbn13: String = "",
        edition: String = "First Edition",
        authorName: String = "",
        publisherName: String = "",
        listPrice: String = "",
        updatedAt: Double = Date().timeIntervalSince1970
    ) {
        self.projectId = projectId
        self.plannedPublishAt = plannedPublishAt
        self.targetPagesOverride = targetPagesOverride
        self.plannedOffDays = max(0, plannedOffDays)
        self.missingArtPagesPerDayOverride = missingArtPagesPerDayOverride
        self.unfinishedArtPagesPerDayOverride = unfinishedArtPagesPerDayOverride
        self.speechBubblesPagesPerDayOverride = speechBubblesPagesPerDayOverride
        self.coverAndProofreadingDaysOverride = coverAndProofreadingDaysOverride
        self.printUploadBufferDaysOverride = printUploadBufferDaysOverride
        self.contingencyPercentOverride = contingencyPercentOverride
        self.workingWeekdaysMaskOverride = workingWeekdaysMaskOverride
        self.isCoverAndProofreadingDone = isCoverAndProofreadingDone
        self.isPrintUploadBufferDone = isPrintUploadBufferDone
        self.isCopyrightVerified = isCopyrightVerified
        self.isProofOrdered = isProofOrdered
        self.isProofApproved = isProofApproved
        self.trimPresetId = trimPresetId
        self.trimWidthMm = max(40.0, trimWidthMm)
        self.trimHeightMm = max(40.0, trimHeightMm)
        self.bleedMm = max(0.0, bleedMm)
        self.safeMarginMm = max(0.0, safeMarginMm)
        self.paperStockPresetId = paperStockPresetId
        self.paperCaliperMmPerPage = max(0.01, paperCaliperMmPerPage)
        self.coverThicknessMm = max(0.0, coverThicknessMm)
        self.pageCountSource = pageCountSource
        self.frontCoverPath = frontCoverPath
        self.backCoverPath = backCoverPath
        self.fullWrapCoverPath = fullWrapCoverPath
        self.isbn13 = isbn13
        self.edition = edition
        self.authorName = authorName
        self.publisherName = publisherName
        self.listPrice = listPrice
        self.updatedAt = updatedAt
    }

    public static func defaultPlan(for projectId: String) -> ProjectPublishPlan {
        ProjectPublishPlan(projectId: projectId)
    }

    public var plannedPublishDate: Date? {
        get { plannedPublishAt.map { Date(timeIntervalSince1970: $0) } }
        set { plannedPublishAt = newValue?.timeIntervalSince1970 }
    }

    public var hasScheduleOverrides: Bool {
        plannedOffDays > 0
            || missingArtPagesPerDayOverride != nil
            || unfinishedArtPagesPerDayOverride != nil
            || speechBubblesPagesPerDayOverride != nil
            || coverAndProofreadingDaysOverride != nil
            || printUploadBufferDaysOverride != nil
            || contingencyPercentOverride != nil
            || workingWeekdaysMaskOverride != nil
    }

    public mutating func clearScheduleOverrides() {
        plannedOffDays = 0
        missingArtPagesPerDayOverride = nil
        unfinishedArtPagesPerDayOverride = nil
        speechBubblesPagesPerDayOverride = nil
        coverAndProofreadingDaysOverride = nil
        printUploadBufferDaysOverride = nil
        contingencyPercentOverride = nil
        workingWeekdaysMaskOverride = nil
    }
}

// MARK: - Final PDF/X-1a Export History Record

public struct PublishExportRecord: Identifiable, Equatable, Sendable {
    public let id: String
    public let projectId: String
    public let outputPath: String
    public let filename: String
    public let mergedChapterCount: Int
    public let totalPageCount: Int
    public let fileSize: Int64
    public let iccProfileName: String
    public let engineUsed: String
    public let exportedAt: Double

    public init(
        id: String = UUID().uuidString,
        projectId: String,
        outputPath: String,
        filename: String,
        mergedChapterCount: Int,
        totalPageCount: Int,
        fileSize: Int64,
        iccProfileName: String,
        engineUsed: String,
        exportedAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.projectId = projectId
        self.outputPath = outputPath
        self.filename = filename
        self.mergedChapterCount = mergedChapterCount
        self.totalPageCount = totalPageCount
        self.fileSize = fileSize
        self.iccProfileName = iccProfileName
        self.engineUsed = engineUsed
        self.exportedAt = exportedAt
    }

    public var exportedDate: Date {
        Date(timeIntervalSince1970: exportedAt)
    }

    public var fileSizeText: String {
        guard fileSize > 0 else { return "—" }
        return ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }

    public var isFilePresent: Bool {
        FileManager.default.fileExists(atPath: outputPath)
    }
}

// MARK: - Trim & Paper Stock Presets

public struct PrintTrimPreset: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let subtitle: String
    public let widthMm: Double
    public let heightMm: Double
    public let bleedMm: Double
    public let safeMarginMm: Double

    public static let allPresets: [PrintTrimPreset] = [
        PrintTrimPreset(
            id: "us_comic",
            name: "US Comic",
            subtitle: "6.625\" × 10.25\"",
            widthMm: 168.275,
            heightMm: 260.35,
            bleedMm: 3.175,
            safeMarginMm: 6.35
        ),
        PrintTrimPreset(
            id: "graphic_novel_6x9",
            name: "Graphic Novel 6×9\"",
            subtitle: "6.0\" × 9.0\" (152.4 × 228.6 mm)",
            widthMm: 152.4,
            heightMm: 228.6,
            bleedMm: 3.175,
            safeMarginMm: 6.35
        ),
        PrintTrimPreset(
            id: "manga_5x75",
            name: "Manga 5×7.5\"",
            subtitle: "5.0\" × 7.5\" (127 × 190.5 mm)",
            widthMm: 127.0,
            heightMm: 190.5,
            bleedMm: 3.175,
            safeMarginMm: 6.35
        ),
        PrintTrimPreset(
            id: "trade_7x10",
            name: "Trade 7×10\"",
            subtitle: "7.0\" × 10.0\" (177.8 × 254 mm)",
            widthMm: 177.8,
            heightMm: 254.0,
            bleedMm: 3.175,
            safeMarginMm: 6.35
        ),
        PrintTrimPreset(
            id: "a4",
            name: "European Album / A4",
            subtitle: "210 × 297 mm",
            widthMm: 210.0,
            heightMm: 297.0,
            bleedMm: 3.0,
            safeMarginMm: 6.0
        ),
        PrintTrimPreset(
            id: "a5",
            name: "A5 Digest",
            subtitle: "148 × 210 mm",
            widthMm: 148.0,
            heightMm: 210.0,
            bleedMm: 3.0,
            safeMarginMm: 6.0
        ),
        PrintTrimPreset(
            id: "custom",
            name: "Custom Size",
            subtitle: "Manual trim dimensions",
            widthMm: 152.4,
            heightMm: 228.6,
            bleedMm: 3.175,
            safeMarginMm: 6.35
        )
    ]

    public static func preset(id: String) -> PrintTrimPreset? {
        allPresets.first { $0.id == id }
    }
}

public struct PrintPaperStockPreset: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let subtitle: String
    public let caliperMmPerPage: Double
    public let coverThicknessMm: Double

    public static let allPresets: [PrintPaperStockPreset] = [
        PrintPaperStockPreset(
            id: "ingram_color_70",
            name: "IngramSpark Color 70#",
            subtitle: "0.0596 mm/page · 0.002347 in/pg",
            caliperMmPerPage: 0.0596,
            coverThicknessMm: 0.25
        ),
        PrintPaperStockPreset(
            id: "kdp_premium_color",
            name: "Amazon KDP Premium Color",
            subtitle: "0.0596 mm/page · 0.002347 in/pg",
            caliperMmPerPage: 0.0596,
            coverThicknessMm: 0.25
        ),
        PrintPaperStockPreset(
            id: "kdp_white_50",
            name: "Amazon KDP White 50#",
            subtitle: "0.0572 mm/page · B&W interior",
            caliperMmPerPage: 0.0572,
            coverThicknessMm: 0.25
        ),
        PrintPaperStockPreset(
            id: "kdp_cream_55",
            name: "Amazon KDP Cream 55#",
            subtitle: "0.0635 mm/page · Novel/Trade",
            caliperMmPerPage: 0.0635,
            coverThicknessMm: 0.25
        ),
        PrintPaperStockPreset(
            id: "mixam_gloss_130",
            name: "Mixam Silk / Gloss 130 gsm",
            subtitle: "0.0550 mm/page · Coated comic art",
            caliperMmPerPage: 0.0550,
            coverThicknessMm: 0.30
        ),
        PrintPaperStockPreset(
            id: "mixam_uncoated_100",
            name: "Mixam Uncoated 100 gsm",
            subtitle: "0.0625 mm/page · Matte interior",
            caliperMmPerPage: 0.0625,
            coverThicknessMm: 0.30
        ),
        PrintPaperStockPreset(
            id: "custom",
            name: "Custom Caliper",
            subtitle: "Manual paper thickness",
            caliperMmPerPage: 0.060,
            coverThicknessMm: 0.25
        )
    ]

    public static func preset(id: String) -> PrintPaperStockPreset? {
        allPresets.first { $0.id == id }
    }
}

// MARK: - Planner Forecast & Milestones Report Models

public enum PublishRunwayStatus: String, Sendable {
    case noDateSet = "no_date"
    case onTrack = "on_track"
    case tight = "tight"
    case behind = "behind"
    case complete = "complete"

    public var badgeLabel: String {
        switch self {
        case .noDateSet: return "NO DATE SET"
        case .onTrack: return "ON TRACK"
        case .tight: return "TIGHT"
        case .behind: return "BEHIND"
        case .complete: return "READY TO LAUNCH"
        }
    }
}

public enum PublishPlannerStageId: String, Identifiable, Sendable {
    case missingArt = "missing_art"
    case unfinishedArt = "unfinished_art"
    case speechBubbles = "speech_bubbles"
    case coverProofreading = "cover_proofreading"
    case printUploadBuffer = "print_upload_buffer"
    case contingency = "contingency"

    public var id: String { rawValue }
}

public struct PublishPlannerStageEstimate: Identifiable, Equatable, Sendable {
    public let id: PublishPlannerStageId
    public let title: String
    public let subtitle: String
    public let unitSummary: String
    public let workdays: Double
    public let isComplete: Bool
    public let isToggleable: Bool
    public let rateSummary: String
}

public enum ChapterLetteringSource: String, Sendable {
    case chapterPDF = "chapter_pdf"
    case manualComplete = "manual_complete"
    case manualCount = "manual_count"
    case none = "none"
}

public struct ChapterMilestoneEstimate: Identifiable, Equatable, Sendable {
    public var id: String { chapter.id }
    public let chapter: StoryChapter
    public let chapterIndex: Int
    public let effectivePages: Int
    public let placedPages: Int
    public let finishedArtPages: Int
    public let missingArtPages: Int
    public let unfinishedArtPages: Int
    public let letteredPages: Int
    public let remainingLetteringPages: Int
    public let letteringSource: ChapterLetteringSource
    public let hasOutdatedPDF: Bool
    public let remainingWorkdays: Double
    public let projectedCompletionDate: Date
    public let isComplete: Bool
}

public struct LaunchReadinessItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String
    public let isPassed: Bool
    public let isManual: Bool
    public let manualKey: String?
}

public struct PublishPaceAdvice: Equatable, Sendable {
    public let bottleneckStageTitle: String
    public let bottleneckWorkdays: Double
    public let headline: String
    public let options: [String]
    public let recommendedPublishDate: Date?
}

public struct EffectivePlannerRates: Equatable, Sendable {
    public let missingArtPagesPerDay: Double
    public let unfinishedArtPagesPerDay: Double
    public let speechBubblesPagesPerDay: Double
    public let coverAndProofreadingDays: Double
    public let printUploadBufferDays: Double
    public let contingencyPercent: Double
    public let workingWeekdays: Set<Int>
    public let onTrackBufferDays: Double
    public let plannedOffDays: Int
}

public struct PublishPlannerReport: Equatable, Sendable {
    public let effectiveTargetPages: Int
    public let autoTargetPages: Int
    public let placedPages: Int
    public let readyArtPages: Int
    public let unfinishedArtPages: Int
    public let missingArtPages: Int
    public let unplacedReadyVaultHintCount: Int
    public let totalLetteredPages: Int
    public let remainingLetteringPages: Int

    public let rawWorkdaysNeeded: Double
    public let contingencyWorkdays: Double
    public let totalWorkdaysNeeded: Double

    public let plannedPublishDate: Date?
    public let calendarDaysLeft: Int?
    public let availableWorkdays: Int?
    public let bufferWorkdays: Double?
    public let projectedFinishDate: Date
    public let status: PublishRunwayStatus

    public let stages: [PublishPlannerStageEstimate]
    public let chapterMilestones: [ChapterMilestoneEstimate]
    public let readinessItems: [LaunchReadinessItem]
    public let paceAdvice: PublishPaceAdvice
    public let effectiveRates: EffectivePlannerRates
}

// MARK: - Cover & Print Spec Report Models

public enum CoverSlotKind: String, CaseIterable, Identifiable, Sendable {
    case fullWrap = "full_wrap"
    case front = "front"
    case back = "back"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .fullWrap: return "Full-Wrap Cover"
        case .front: return "Front Cover"
        case .back: return "Back Cover"
        }
    }
}

public enum CoverAssetVerificationStatus: Equatable, Sendable {
    case missing
    case fileNotFound
    case linkedSource
    case valid
    case warning
    case failed

    public var badgeLabel: String {
        switch self {
        case .missing: return "NOT ATTACHED"
        case .fileNotFound: return "FILE MISSING"
        case .linkedSource: return "AFFINITY SOURCE"
        case .valid: return "300 DPI OK ✓"
        case .warning: return "CHECK SPECS"
        case .failed: return "LOW RES / MISMATCH"
        }
    }
}

public struct CoverAssetInspection: Identifiable, Equatable, Sendable {
    public var id: String { slot.rawValue }
    public let slot: CoverSlotKind
    public let path: String?
    public let filename: String?
    public let status: CoverAssetVerificationStatus
    public let detail: String
    public let pixelWidth: Int?
    public let pixelHeight: Int?
    public let effectiveDPI: Double?
    public let pdfWidthMm: Double?
    public let pdfHeightMm: Double?
    public let fileSizeText: String
}

public enum ISBNValidationResult: Equatable, Sendable {
    case empty
    case valid(formatted: String)
    case invalid(reason: String)

    public var isValidOrEmpty: Bool {
        switch self {
        case .empty, .valid: return true
        case .invalid: return false
        }
    }
}

public struct PixelDimensions: Equatable, Sendable {
    public let width: Int
    public let height: Int
}

public struct PrintSpecReport: Equatable, Sendable {
    public let bookPageCount: Int
    public let spineWidthMm: Double
    public let fullWrapWidthMm: Double
    public let fullWrapHeightMm: Double
    public let singleCoverBleedWidthMm: Double
    public let singleCoverBleedHeightMm: Double
    public let trimWidthMm: Double
    public let trimHeightMm: Double
    public let bleedMm: Double
    public let safeMarginMm: Double
    public let fullWrapPx300: PixelDimensions
    public let singleBleedPx300: PixelDimensions
    public let spinePx300: Int
    public let frontInspection: CoverAssetInspection
    public let backInspection: CoverAssetInspection
    public let fullWrapInspection: CoverAssetInspection
    public let isbnValidation: ISBNValidationResult
    public let affinityCopySummary: String
    public let isCoverReady: Bool
}
