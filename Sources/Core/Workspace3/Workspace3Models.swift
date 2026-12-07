import Foundation

// MARK: - Workspace 3 Extension Entities (Over Existing Story Chapters, Beats & Assets)

public struct W3ChapterGuardrail: Identifiable, Equatable, Sendable {
    public let chapterId: String
    public let projectId: String
    public var standardMaxPages: Int
    public var hardWarnMaxPages: Int
    public var overLimitJustification: String
    public var updatedAt: Double

    public var id: String { chapterId }

    public init(
        chapterId: String,
        projectId: String,
        standardMaxPages: Int = 12,
        hardWarnMaxPages: Int = 16,
        overLimitJustification: String = "",
        updatedAt: Double = Date().timeIntervalSince1970
    ) {
        self.chapterId = chapterId
        self.projectId = projectId
        self.standardMaxPages = max(1, standardMaxPages)
        self.hardWarnMaxPages = max(self.standardMaxPages, hardWarnMaxPages)
        self.overLimitJustification = overLimitJustification
        self.updatedAt = updatedAt
    }
}

public struct W3BeatSpec: Identifiable, Equatable, Sendable {
    public let beatId: String
    public let projectId: String
    public var primaryCharacterId: String?
    public var secondaryCharacterIds: [String]
    public var sceneDescription: String
    public var poseAction: String
    public var expression: String
    public var cameraShot: String
    public var backgroundPreference: W2BackgroundPreference
    public var transitionCut: W2SceneTransitionCut
    public var changeFromPrevious: String
    public var hasMultipleCharactersFlag: Bool
    public var hasPropsFlag: Bool
    public var complexBackgroundFlag: Bool
    public var isSpreadSplash: Bool
    public var promptOverride: String?
    public var specialInstructions: String
    public var updatedAt: Double

    public var id: String { beatId }

    public init(
        beatId: String,
        projectId: String,
        primaryCharacterId: String? = nil,
        secondaryCharacterIds: [String] = [],
        sceneDescription: String = "",
        poseAction: String = "",
        expression: String = "",
        cameraShot: String = "",
        backgroundPreference: W2BackgroundPreference = .minimal,
        transitionCut: W2SceneTransitionCut = .unspecified,
        changeFromPrevious: String = "",
        hasMultipleCharactersFlag: Bool = false,
        hasPropsFlag: Bool = false,
        complexBackgroundFlag: Bool = false,
        isSpreadSplash: Bool = false,
        promptOverride: String? = nil,
        specialInstructions: String = "",
        updatedAt: Double = Date().timeIntervalSince1970
    ) {
        self.beatId = beatId
        self.projectId = projectId
        self.primaryCharacterId = primaryCharacterId
        self.secondaryCharacterIds = secondaryCharacterIds.filter { $0 != primaryCharacterId }
        self.sceneDescription = sceneDescription
        self.poseAction = poseAction
        self.expression = expression
        self.cameraShot = cameraShot
        self.backgroundPreference = backgroundPreference
        self.transitionCut = transitionCut
        self.changeFromPrevious = changeFromPrevious
        self.hasMultipleCharactersFlag = hasMultipleCharactersFlag
        self.hasPropsFlag = hasPropsFlag
        self.complexBackgroundFlag = complexBackgroundFlag
        self.isSpreadSplash = isSpreadSplash
        self.promptOverride = promptOverride
        self.specialInstructions = specialInstructions
        self.updatedAt = updatedAt
    }

    public func toW2PageAdapter(for beat: StoryBeat, chapterPageIndex: Int) -> W2Page {
        let trimmedScene = sceneDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackScene = beat.description.trimmingCharacters(in: .whitespacesAndNewlines)
        let pageNumber = max(1, chapterPageIndex + 1)

        return W2Page(
            id: beat.id,
            projectId: projectId,
            chapterId: beat.chapterId,
            pageNumber: pageNumber,
            spreadNumber: W2Page.computeSpreadNumber(forPageNumber: pageNumber),
            isSpreadSplash: isSpreadSplash,
            sceneDescription: trimmedScene.isEmpty ? fallbackScene : trimmedScene,
            poseAction: poseAction,
            expression: expression,
            cameraShot: cameraShot,
            backgroundPreference: backgroundPreference,
            focusNote: beat.title,
            transitionCut: transitionCut,
            changeFromPrevious: changeFromPrevious,
            primaryCharacterId: primaryCharacterId,
            secondaryCharacterIds: secondaryCharacterIds,
            hasMultipleCharactersFlag: hasMultipleCharactersFlag,
            hasPropsFlag: hasPropsFlag,
            complexBackgroundFlag: complexBackgroundFlag,
            promptOverride: promptOverride,
            specialInstructions: specialInstructions
        )
    }
}

public struct W3BeatCandidate: Identifiable, Equatable, Sendable {
    public let id: String
    public let projectId: String
    public let beatId: String
    public var assetId: String?
    public var placementId: String?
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
        beatId: String,
        assetId: String? = nil,
        placementId: String? = nil,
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
        self.beatId = beatId
        self.assetId = assetId
        self.placementId = placementId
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

// MARK: - Guardrails Diagnostics Engine (Over Real Story Data)

public struct W3BeatWarning: Identifiable, Equatable, Sendable {
    public let id: String
    public let badgeLabel: String
    public let detail: String
    public let isElevated: Bool

    public init(id: String, badgeLabel: String, detail: String, isElevated: Bool = false) {
        self.id = id
        self.badgeLabel = badgeLabel
        self.detail = detail
        self.isElevated = isElevated
    }
}

public struct W3ChapterGuardrailDiagnostic: Identifiable, Equatable, Sendable {
    public let chapterId: String
    public let severity: W2ChapterLengthSeverity
    public let effectivePageCount: Int
    public let placedPagesCount: Int
    public let targetPages: Int
    public let message: String?
    public let missingJustification: Bool
    public let beatWarningCount: Int

    public var id: String { chapterId }
}

public struct W3FlaggedBeatItem: Identifiable, Equatable, Sendable {
    public let beat: StoryBeat
    public let chapter: StoryChapter
    public let warnings: [W3BeatWarning]

    public var id: String { beat.id }
}

public struct W3GuardrailsReport: Equatable, Sendable {
    public let tMinus14Status: W2TMinus14Status
    public let overStandardChapters: [W3ChapterGuardrailDiagnostic]
    public let overMaxChapters: [W3ChapterGuardrailDiagnostic]
    public let diagnosticsByChapterId: [String: W3ChapterGuardrailDiagnostic]
    public let flaggedBeats: [W3FlaggedBeatItem]
    public let totalBeatWarnings: Int
    public let multiCharBeatCount: Int
    public let complexBgBeatCount: Int
    public let missingSpecBeatCount: Int
    public let missingDiffBeatCount: Int
    public let charactersMissingBaselineCount: Int
    public let charactersMissingRefCount: Int

    public func diagnostic(forChapterId chapterId: String) -> W3ChapterGuardrailDiagnostic? {
        diagnosticsByChapterId[chapterId]
    }
}

public enum Workspace3GuardrailsEngine {
    public static func evaluateTMinus14(
        plannedPublishDate: Date?,
        config: W2ProjectConfig?,
        referenceDate: Date = Date()
    ) -> W2TMinus14Status {
        let targetISO: String? = {
            if let plannedPublishDate {
                let localStart = W2ProjectConfig.localCalendarDayStart(for: plannedPublishDate)
                return W2ProjectConfig.formatISODate(localStart)
            }
            return config?.targetDeadline
        }()

        var proxy = config ?? W2ProjectConfig(projectId: "")
        proxy.targetDeadline = targetISO
        proxy.tMinus14Date = W2ProjectConfig.computeTMinus14Date(from: targetISO)
        return proxy.evaluateTMinus14Status(referenceDate: referenceDate)
    }

    public static func assessChapter(
        chapter: StoryChapter,
        placedCount: Int,
        guardrail: W3ChapterGuardrail?,
        config: W2ProjectConfig?,
        beatWarningCount: Int = 0
    ) -> W3ChapterGuardrailDiagnostic {
        let standardMax = max(1, guardrail?.standardMaxPages ?? config?.defaultPagesPerChapter ?? 12)
        let hardWarnMax = max(standardMax, guardrail?.hardWarnMaxPages ?? config?.softWarnMaxPagesPerChapter ?? 16)
        let effectiveCount = max(chapter.targetPages, placedCount)
        let hasJustification = !(guardrail?.overLimitJustification.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)

        if effectiveCount > hardWarnMax {
            return W3ChapterGuardrailDiagnostic(
                chapterId: chapter.id,
                severity: .overMax,
                effectivePageCount: effectiveCount,
                placedPagesCount: placedCount,
                targetPages: chapter.targetPages,
                message: "Over \(hardWarnMax)p Max Guardrail (\(effectiveCount)p effective: \(placedCount) placed / \(chapter.targetPages) target).",
                missingJustification: !hasJustification,
                beatWarningCount: beatWarningCount
            )
        } else if effectiveCount > standardMax {
            return W3ChapterGuardrailDiagnostic(
                chapterId: chapter.id,
                severity: .aboveStandard,
                effectivePageCount: effectiveCount,
                placedPagesCount: placedCount,
                targetPages: chapter.targetPages,
                message: "Above \(standardMax)p Standard (\(effectiveCount)p effective) — verify pacing & spreads.",
                missingJustification: false,
                beatWarningCount: beatWarningCount
            )
        } else {
            return W3ChapterGuardrailDiagnostic(
                chapterId: chapter.id,
                severity: .standard,
                effectivePageCount: effectiveCount,
                placedPagesCount: placedCount,
                targetPages: chapter.targetPages,
                message: nil,
                missingJustification: false,
                beatWarningCount: beatWarningCount
            )
        }
    }

    public static func warnings(
        for beat: StoryBeat,
        beatIndex: Int,
        spec: W3BeatSpec?,
        placedAssets: [VaultAsset]
    ) -> [W3BeatWarning] {
        var result: [W3BeatWarning] = []

        let hasScene = !(spec?.sceneDescription.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
            || !beat.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasPose = !(spec?.poseAction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)

        if !hasScene && !hasPose {
            result.append(W3BeatWarning(
                id: "missing_spec",
                badgeLabel: "Spec Missing",
                detail: "Add beat description or prompt scene/pose in Inspector so the 7-Block Prompt Builder is complete."
            ))
        }

        let hasMultiChar = (spec?.hasMultipleCharactersFlag == true)
            || !(spec?.secondaryCharacterIds.isEmpty ?? true)
            || placedAssets.contains(where: { !$0.secondaryCharacterIds.isEmpty })
        if hasMultiChar {
            result.append(W3BeatWarning(
                id: "multi_char",
                badgeLabel: ">1 Char",
                detail: "Multiple characters in one beat/page increase generation drift. Isolate 1 character per frame where possible.",
                isElevated: true
            ))
        }

        if spec?.complexBackgroundFlag == true || spec?.backgroundPreference == .detailedOptional {
            result.append(W3BeatWarning(
                id: "complex_bg",
                badgeLabel: "Complex BG",
                detail: "Detailed background increases clutter. Consider Minimal Monochrome or Solid Tone.",
                isElevated: true
            ))
        }

        if spec?.hasPropsFlag == true {
            result.append(W3BeatWarning(
                id: "props",
                badgeLabel: "Props",
                detail: "Recurring props require extra consistency checks across Candidates."
            ))
        }

        if beatIndex > 0 && (spec?.changeFromPrevious.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true) {
            result.append(W3BeatWarning(
                id: "missing_change",
                badgeLabel: "No Diff Note",
                detail: "Document what visibly changes from the previous beat to preserve spread progression."
            ))
        }

        return result
    }

    public static func buildReport(
        chapters: [StoryChapter],
        beatsByChapterId: [String: [StoryBeat]],
        placementsByBeatId: [String: [StoryPlacement]],
        assetsById: [String: VaultAsset],
        characters: [VaultCharacter],
        characterProfilesById: [String: W2CharacterProfile],
        guardrailsByChapterId: [String: W3ChapterGuardrail],
        specsByBeatId: [String: W3BeatSpec],
        config: W2ProjectConfig?,
        publishPlan: ProjectPublishPlan,
        referenceDate: Date = Date()
    ) -> W3GuardrailsReport {
        let tMinus14 = evaluateTMinus14(
            plannedPublishDate: publishPlan.plannedPublishDate,
            config: config,
            referenceDate: referenceDate
        )

        var overStandard: [W3ChapterGuardrailDiagnostic] = []
        var overMax: [W3ChapterGuardrailDiagnostic] = []
        var diagnosticsById: [String: W3ChapterGuardrailDiagnostic] = [:]
        var flaggedBeats: [W3FlaggedBeatItem] = []

        var totalBeatWarnings = 0
        var multiCharBeatCount = 0
        var complexBgBeatCount = 0
        var missingSpecBeatCount = 0
        var missingDiffBeatCount = 0

        for chapter in chapters {
            let chBeats = beatsByChapterId[chapter.id] ?? []
            var chPlacedTotal = 0
            var chBeatWarnCount = 0

            for (idx, beat) in chBeats.enumerated() {
                let placements = placementsByBeatId[beat.id] ?? []
                chPlacedTotal += placements.count
                let placedAssets = placements.compactMap { assetsById[$0.assetId] }
                let spec = specsByBeatId[beat.id]
                let warns = warnings(for: beat, beatIndex: idx, spec: spec, placedAssets: placedAssets)

                if !warns.isEmpty {
                    chBeatWarnCount += warns.count
                    totalBeatWarnings += warns.count
                    for w in warns {
                        switch w.id {
                        case "multi_char": multiCharBeatCount += 1
                        case "complex_bg": complexBgBeatCount += 1
                        case "missing_spec": missingSpecBeatCount += 1
                        case "missing_change": missingDiffBeatCount += 1
                        default: break
                        }
                    }
                    flaggedBeats.append(W3FlaggedBeatItem(beat: beat, chapter: chapter, warnings: warns))
                }
            }

            let diag = assessChapter(
                chapter: chapter,
                placedCount: chPlacedTotal,
                guardrail: guardrailsByChapterId[chapter.id],
                config: config,
                beatWarningCount: chBeatWarnCount
            )
            diagnosticsById[chapter.id] = diag
            if diag.severity == .overMax {
                overMax.append(diag)
            } else if diag.severity == .aboveStandard {
                overStandard.append(diag)
            }
        }

        var missingBaselineCount = 0
        var missingRefCount = 0
        for char in characters {
            let prof = characterProfilesById[char.id]
            if prof?.promptBaseline.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true {
                missingBaselineCount += 1
            }
            if prof?.approvedReferenceAssetIds.isEmpty ?? true {
                missingRefCount += 1
            }
        }

        return W3GuardrailsReport(
            tMinus14Status: tMinus14,
            overStandardChapters: overStandard,
            overMaxChapters: overMax,
            diagnosticsByChapterId: diagnosticsById,
            flaggedBeats: flaggedBeats,
            totalBeatWarnings: totalBeatWarnings,
            multiCharBeatCount: multiCharBeatCount,
            complexBgBeatCount: complexBgBeatCount,
            missingSpecBeatCount: missingSpecBeatCount,
            missingDiffBeatCount: missingDiffBeatCount,
            charactersMissingBaselineCount: missingBaselineCount,
            charactersMissingRefCount: missingRefCount
        )
    }
}
