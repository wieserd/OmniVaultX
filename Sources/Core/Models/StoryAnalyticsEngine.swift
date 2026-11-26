import Foundation

// MARK: - Story Overview Deep Analytics, Story Doctor & Motifs

public struct StoryAuditThresholds: Codable, Equatable, Sendable {
    public var maxConsecutiveSameTag: Int
    public var dhashSimilarityThreshold: Int
    public var maxWordsPerPage: Int
    public var maxConsecutiveDialoguePages: Int
    public var maxDormancyChapters: Int
    public var maxChapterDominancePercent: Double
    public var minResolutionPx: Int
    public var chapterOverlengthPercent: Double

    public static let `default` = StoryAuditThresholds(
        maxConsecutiveSameTag: 3,
        dhashSimilarityThreshold: 8,
        maxWordsPerPage: 50,
        maxConsecutiveDialoguePages: 6,
        maxDormancyChapters: 2,
        maxChapterDominancePercent: 85.0,
        minResolutionPx: 1200,
        chapterOverlengthPercent: 125.0
    )

    public init(
        maxConsecutiveSameTag: Int = 3,
        dhashSimilarityThreshold: Int = 8,
        maxWordsPerPage: Int = 50,
        maxConsecutiveDialoguePages: Int = 6,
        maxDormancyChapters: Int = 2,
        maxChapterDominancePercent: Double = 85.0,
        minResolutionPx: Int = 1200,
        chapterOverlengthPercent: Double = 125.0
    ) {
        self.maxConsecutiveSameTag = maxConsecutiveSameTag
        self.dhashSimilarityThreshold = dhashSimilarityThreshold
        self.maxWordsPerPage = maxWordsPerPage
        self.maxConsecutiveDialoguePages = maxConsecutiveDialoguePages
        self.maxDormancyChapters = maxDormancyChapters
        self.maxChapterDominancePercent = maxChapterDominancePercent
        self.minResolutionPx = minResolutionPx
        self.chapterOverlengthPercent = chapterOverlengthPercent
    }
}

public struct StoryMotifRule: Identifiable, Equatable, Codable, Sendable {
    public let id: String
    public let projectId: String
    public var label: String
    public var matchTags: [String]
    public var matchInNotesAndPrompts: Bool
    public var minPerChapter: Int?
    public var maxPerChapter: Int?
    public var maxGapChapters: Int?
    public var createdAt: Double

    public init(
        id: String = UUID().uuidString,
        projectId: String,
        label: String,
        matchTags: [String],
        matchInNotesAndPrompts: Bool = true,
        minPerChapter: Int? = nil,
        maxPerChapter: Int? = nil,
        maxGapChapters: Int? = 3,
        createdAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.projectId = projectId
        self.label = label
        self.matchTags = matchTags
        self.matchInNotesAndPrompts = matchInNotesAndPrompts
        self.minPerChapter = minPerChapter
        self.maxPerChapter = maxPerChapter
        self.maxGapChapters = maxGapChapters
        self.createdAt = createdAt
    }

    public func matches(entry: StoryPageEntry) -> Bool {
        let terms = effectiveTerms
        guard !terms.isEmpty else { return false }

        let assetTagSet = Set(entry.asset.tags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
        for term in terms where assetTagSet.contains(term) {
            return true
        }

        if matchInNotesAndPrompts {
            let notesLower = entry.placement.notes.lowercased()
            let promptLower = (entry.asset.prompt ?? "").lowercased()
            for term in terms {
                if !notesLower.isEmpty && notesLower.contains(term) {
                    return true
                }
                if !promptLower.isEmpty && promptLower.contains(term) {
                    return true
                }
            }
        }
        return false
    }

    public var effectiveTerms: [String] {
        let raw = matchTags
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }
        if !raw.isEmpty { return raw }
        let fallback = label.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return fallback.isEmpty ? [] : [fallback]
    }
}

public enum StoryAuditSeverity: String, Comparable, CaseIterable, Sendable {
    case error
    case warning
    case info

    public static func < (lhs: StoryAuditSeverity, rhs: StoryAuditSeverity) -> Bool {
        lhs.rank < rhs.rank
    }

    private var rank: Int {
        switch self {
        case .error: return 0
        case .warning: return 1
        case .info: return 2
        }
    }

    public var label: String {
        switch self {
        case .error: return "ERROR"
        case .warning: return "WARNING"
        case .info: return "INFO"
        }
    }
}

public enum StoryAuditCategory: String, CaseIterable, Identifiable, Sendable {
    case monotony
    case dialogue
    case character
    case structure
    case motif

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .monotony: return "Visual Monotony"
        case .dialogue: return "Dialogue & Silence"
        case .character: return "Character Exposure"
        case .structure: return "Pacing & Quality"
        case .motif: return "Motifs & Gags"
        }
    }

    public var shortLabel: String {
        switch self {
        case .monotony: return "Monotony"
        case .dialogue: return "Dialogue"
        case .character: return "Cast"
        case .structure: return "Pacing"
        case .motif: return "Motifs"
        }
    }
}

public struct StoryAuditFinding: Identifiable, Equatable, Sendable {
    public let id: String // deterministic findingKey
    public let severity: StoryAuditSeverity
    public let category: StoryAuditCategory
    public let title: String
    public let detail: String
    public let suggestion: String
    public let chapterId: String?
    public let beatId: String?
    public let placementId: String?
    public let affectedPageNumbers: [Int]
    public let isDismissed: Bool

    public init(
        id: String,
        severity: StoryAuditSeverity,
        category: StoryAuditCategory,
        title: String,
        detail: String,
        suggestion: String,
        chapterId: String? = nil,
        beatId: String? = nil,
        placementId: String? = nil,
        affectedPageNumbers: [Int] = [],
        isDismissed: Bool = false
    ) {
        self.id = id
        self.severity = severity
        self.category = category
        self.title = title
        self.detail = detail
        self.suggestion = suggestion
        self.chapterId = chapterId
        self.beatId = beatId
        self.placementId = placementId
        self.affectedPageNumbers = affectedPageNumbers
        self.isDismissed = isDismissed
    }
}

public struct StoryCharacterPairing: Identifiable, Equatable, Sendable {
    public var id: String { "\(charA.id)::\(charB.id)" }
    public let charA: VaultCharacter
    public let charB: VaultCharacter
    public let sharedPagesCount: Int
    public let sharedPagePlacementIds: [String]
    public let chaptersTogetherCount: Int
}

public struct StoryUnmetPair: Identifiable, Equatable, Sendable {
    public var id: String { "\(charA.id)::\(charB.id)" }
    public let charA: VaultCharacter
    public let charB: VaultCharacter
}

public struct StoryChapterPacingSummary: Identifiable, Equatable, Sendable {
    public var id: String { chapter.id }
    public let chapter: StoryChapter
    public let chapterNumber: Int
    public let placedPages: Int
    public let targetPages: Int
    public let deltaPages: Int
    public let fillPercent: Double
    public let isOverlength: Bool
    public let startPageNumber: Int?
    public let endPageNumber: Int?
    public let endsOnRightPage: Bool?
    public let pagesWithNotesCount: Int
    public let silentPagesCount: Int
    public let totalWordCount: Int
    public let avgWordsPerPage: Double
}

public struct StoryCategoryTagSlice: Identifiable, Equatable, Sendable {
    public var id: String { tag }
    public let tag: String
    public let count: Int
    public let sharePercent: Double
}

public struct StoryCategoryChapterMix: Identifiable, Equatable, Sendable {
    public var id: String { chapter.id }
    public let chapter: StoryChapter
    public let chapterNumber: Int
    public let totalPlacedPages: Int
    public let taggedPagesCount: Int
    public let slices: [StoryCategoryTagSlice]
}

public enum StoryMotifTargetStatus: String, Sendable {
    case ok
    case belowMin
    case aboveMax
    case zero
}

public struct StoryMotifChapterCell: Identifiable, Equatable, Sendable {
    public var id: String { "\(motifId)::\(chapterId)" }
    public let motifId: String
    public let chapterId: String
    public let chapterNumber: Int
    public let matchCount: Int
    public let matchedPlacementIds: [String]
    public let status: StoryMotifTargetStatus
}

public struct StoryMotifRow: Identifiable, Equatable, Sendable {
    public var id: String { rule.id }
    public let rule: StoryMotifRule
    public let totalMatches: Int
    public let chaptersPresentCount: Int
    public let longestGapChapters: Int
    public let cellsByChapterId: [String: StoryMotifChapterCell]
}

public struct StoryChapterReadinessRow: Identifiable, Equatable, Sendable {
    public var id: String { chapter.id }
    public let chapter: StoryChapter
    public let chapterNumber: Int
    public let placedPages: Int
    public let targetPages: Int
    public let firstOpenBeatId: String?
    public let notedPagesCount: Int
    public let totalWords: Int
    public let firstUnnotedBeatId: String?
    public let firstUnnotedPlacementId: String?
    public let finishedPagesCount: Int
    public let isPdfReady: Bool
    public let isPdfOutdated: Bool
    public let pdfPageCount: Int
}

public struct StoryBookHealthScore: Equatable, Sendable {
    public let score: Int
    public let gradeLabel: String
    public let activeErrorCount: Int
    public let activeWarningCount: Int
    public let activeInfoCount: Int
    public let dismissedCount: Int
    public let isTotalPageCountEven: Bool
}

public struct StoryComprehensiveAnalytics: Sendable {
    public let healthScore: StoryBookHealthScore
    public let readinessRows: [StoryChapterReadinessRow]
    public let findings: [StoryAuditFinding]
    public let activeFindings: [StoryAuditFinding]
    public let dismissedFindings: [StoryAuditFinding]
    public let pairings: [StoryCharacterPairing]
    public let unmetMainPairs: [StoryUnmetPair]
    public let pacingSummaries: [StoryChapterPacingSummary]
    public let motifRows: [StoryMotifRow]
    public let totalWords: Int
    public let totalNotedPages: Int
    public let totalSilentPages: Int

    public var totalPlacedPages: Int {
        pacingSummaries.reduce(0) { $0 + $1.placedPages }
    }

    public var totalTargetPages: Int {
        pacingSummaries.reduce(0) { $0 + $1.targetPages }
    }

    public var rightTurnEndingsCount: Int {
        pacingSummaries.filter { $0.endsOnRightPage == true }.count
    }

    public var populatedChaptersCount: Int {
        pacingSummaries.filter { $0.placedPages > 0 }.count
    }
}

public enum StoryAnalyticsEngine {
    public static func wordCount(in text: String) -> Int {
        text.split { $0.isWhitespace || $0.isNewline }.count
    }

    public static func buildAnalytics(
        projectName: String,
        chapters: [StoryChapter],
        beats: [StoryBeat],
        placements: [StoryPlacement],
        characters: [VaultCharacter],
        orderedPages: [StoryPageEntry],
        preFlightReport: PreFlightReport,
        motifs: [StoryMotifRule],
        dismissedFindingKeys: Set<String>,
        thresholds: StoryAuditThresholds = .default
    ) -> StoryComprehensiveAnalytics {
        let validCharIds = Set(characters.map(\.id))
        let charsById = Dictionary(uniqueKeysWithValues: characters.map { ($0.id, $0) })
        let beatsByChapterId = Dictionary(grouping: beats, by: \.chapterId)
        let preFlightByChapterId = Dictionary(uniqueKeysWithValues: preFlightReport.chapterSummaries.map { ($0.chapter.id, $0) })

        var pagesByChapterId: [String: [StoryPageEntry]] = [:]
        var placementCountsByBeatId: [String: Int] = [:]
        var placementsByAssetId: [String: [StoryPageEntry]] = [:]
        var wordsByPlacementId: [String: Int] = [:]

        for page in orderedPages {
            pagesByChapterId[page.chapter.id, default: []].append(page)
            placementCountsByBeatId[page.beat.id, default: 0] += 1
            placementsByAssetId[page.asset.id, default: []].append(page)
            wordsByPlacementId[page.placement.id] = wordCount(in: page.placement.notes)
        }

        // MARK: - 1. Readiness & Pacing per Chapter
        var readinessRows: [StoryChapterReadinessRow] = []
        var pacingSummaries: [StoryChapterPacingSummary] = []
        var totalWordsAll = 0
        var totalNotedAll = 0
        var totalSilentAll = 0

        for (chIdx, chapter) in chapters.enumerated() {
            let chNum = chIdx + 1
            let chPages = pagesByChapterId[chapter.id] ?? []
            let chBeats = (beatsByChapterId[chapter.id] ?? []).sorted { $0.sortOrder < $1.sortOrder }

            let beatTargetSum = chBeats.reduce(0) { $0 + max(0, $1.targetPages) }
            let effectiveTarget = beatTargetSum > 0 ? beatTargetSum : max(1, chapter.targetPages)
            let placedCount = chPages.count

            let firstOpenBeat = chBeats.first { (placementCountsByBeatId[$0.id] ?? 0) < max(0, $0.targetPages) } ?? chBeats.first

            var notedCount = 0
            var chWords = 0
            var firstUnnotedPage: StoryPageEntry? = nil
            var finishedCount = 0

            for page in chPages {
                let wc = wordsByPlacementId[page.placement.id] ?? 0
                chWords += wc
                if wc > 0 {
                    notedCount += 1
                } else if firstUnnotedPage == nil {
                    firstUnnotedPage = page
                }
                if page.asset.isFinished {
                    finishedCount += 1
                }
            }

            let silentCount = max(0, placedCount - notedCount)
            totalWordsAll += chWords
            totalNotedAll += notedCount
            totalSilentAll += silentCount

            let pf = preFlightByChapterId[chapter.id]
            readinessRows.append(
                StoryChapterReadinessRow(
                    chapter: chapter,
                    chapterNumber: chNum,
                    placedPages: placedCount,
                    targetPages: effectiveTarget,
                    firstOpenBeatId: firstOpenBeat?.id,
                    notedPagesCount: notedCount,
                    totalWords: chWords,
                    firstUnnotedBeatId: firstUnnotedPage?.beat.id,
                    firstUnnotedPlacementId: firstUnnotedPage?.placement.id,
                    finishedPagesCount: pf?.finishedCount ?? finishedCount,
                    isPdfReady: pf?.isPdfReady ?? false,
                    isPdfOutdated: pf?.isChapterPdfOutdated ?? false,
                    pdfPageCount: pf?.chapterPdfPageCount ?? 0
                )
            )

            let delta = placedCount - effectiveTarget
            let fillPct = effectiveTarget > 0 ? (Double(placedCount) / Double(effectiveTarget)) * 100.0 : 0.0
            let isOver = effectiveTarget >= 4 && Double(placedCount) > Double(effectiveTarget) * (thresholds.chapterOverlengthPercent / 100.0)
            let startPg = chPages.first?.globalPageNumber
            let endPg = chPages.last?.globalPageNumber
            let endsRight: Bool? = endPg.map { $0 % 2 == 1 }
            let avgWords = placedCount > 0 ? Double(chWords) / Double(placedCount) : 0.0

            pacingSummaries.append(
                StoryChapterPacingSummary(
                    chapter: chapter,
                    chapterNumber: chNum,
                    placedPages: placedCount,
                    targetPages: effectiveTarget,
                    deltaPages: delta,
                    fillPercent: fillPct,
                    isOverlength: isOver,
                    startPageNumber: startPg,
                    endPageNumber: endPg,
                    endsOnRightPage: endsRight,
                    pagesWithNotesCount: notedCount,
                    silentPagesCount: silentCount,
                    totalWordCount: chWords,
                    avgWordsPerPage: avgWords
                )
            )
        }

        // MARK: - 2. Character Pairings (Co-Appearances)
        var pairCounts: [String: (charAId: String, charBId: String, placementIds: [String], chapterIds: Set<String>)] = [:]
        var activePageCountsByChar: [String: Int] = [:]

        for page in orderedPages {
            let pageChars = page.asset.allCharacterIds.filter { validCharIds.contains($0) }.sorted()
            for cid in pageChars {
                activePageCountsByChar[cid, default: 0] += 1
            }
            guard pageChars.count >= 2 else { continue }
            for i in 0..<(pageChars.count - 1) {
                for j in (i + 1)..<pageChars.count {
                    let a = pageChars[i]
                    let b = pageChars[j]
                    let key = "\(a)::\(b)"
                    var entry = pairCounts[key] ?? (charAId: a, charBId: b, placementIds: [], chapterIds: [])
                    entry.placementIds.append(page.placement.id)
                    entry.chapterIds.insert(page.chapter.id)
                    pairCounts[key] = entry
                }
            }
        }

        let pairings: [StoryCharacterPairing] = pairCounts.values.compactMap { item in
            guard let ca = charsById[item.charAId], let cb = charsById[item.charBId] else { return nil }
            let ordered = ca.name.localizedCaseInsensitiveCompare(cb.name) == .orderedDescending ? (cb, ca) : (ca, cb)
            return StoryCharacterPairing(
                charA: ordered.0,
                charB: ordered.1,
                sharedPagesCount: item.placementIds.count,
                sharedPagePlacementIds: item.placementIds,
                chaptersTogetherCount: item.chapterIds.count
            )
        }.sorted { lhs, rhs in
            if lhs.sharedPagesCount != rhs.sharedPagesCount { return lhs.sharedPagesCount > rhs.sharedPagesCount }
            return lhs.charA.name.localizedCaseInsensitiveCompare(rhs.charA.name) == .orderedAscending
        }

        // Unmet significant pairs (characters with >= 2 pages who never share a page)
        let significantChars = characters
            .filter { (activePageCountsByChar[$0.id] ?? 0) >= 2 }
            .sorted { (activePageCountsByChar[$0.id] ?? 0) > (activePageCountsByChar[$1.id] ?? 0) }
        var unmetMainPairs: [StoryUnmetPair] = []
        if significantChars.count >= 2 {
            for i in 0..<(significantChars.count - 1) {
                for j in (i + 1)..<significantChars.count {
                    let a = significantChars[i]
                    let b = significantChars[j]
                    let orderedIds = a.id < b.id ? "\(a.id)::\(b.id)" : "\(b.id)::\(a.id)"
                    if pairCounts[orderedIds] == nil {
                        unmetMainPairs.append(StoryUnmetPair(charA: a, charB: b))
                    }
                }
            }
        }

        // MARK: - 3. Motifs & Running-Gag Matrix
        let populatedChapterIndices = chapters.enumerated().compactMap { idx, ch in
            (pagesByChapterId[ch.id]?.isEmpty == false) ? idx : nil
        }

        var motifRows: [StoryMotifRow] = []
        var rawFindings: [StoryAuditFinding] = []

        func appendFinding(
            key: String,
            severity: StoryAuditSeverity,
            category: StoryAuditCategory,
            title: String,
            detail: String,
            suggestion: String,
            chapterId: String? = nil,
            beatId: String? = nil,
            placementId: String? = nil,
            affectedPageNumbers: [Int] = []
        ) {
            rawFindings.append(
                StoryAuditFinding(
                    id: key,
                    severity: severity,
                    category: category,
                    title: title,
                    detail: detail,
                    suggestion: suggestion,
                    chapterId: chapterId,
                    beatId: beatId,
                    placementId: placementId,
                    affectedPageNumbers: affectedPageNumbers,
                    isDismissed: dismissedFindingKeys.contains(key)
                )
            )
        }

        for rule in motifs {
            var cells: [String: StoryMotifChapterCell] = [:]
            var totalMatches = 0
            var chaptersPresent = 0
            var presentPopIndices: [Int] = []

            for (chIdx, ch) in chapters.enumerated() {
                let chPages = pagesByChapterId[ch.id] ?? []
                let matched = chPages.filter { rule.matches(entry: $0) }
                let count = matched.count
                totalMatches += count
                if count > 0 {
                    chaptersPresent += 1
                    if !chPages.isEmpty {
                        presentPopIndices.append(chIdx)
                    }
                }

                let status: StoryMotifTargetStatus
                if let maxPer = rule.maxPerChapter, count > maxPer {
                    status = .aboveMax
                } else if !chPages.isEmpty, let minPer = rule.minPerChapter, count < minPer {
                    status = .belowMin
                } else if count == 0 {
                    status = .zero
                } else {
                    status = .ok
                }

                cells[ch.id] = StoryMotifChapterCell(
                    motifId: rule.id,
                    chapterId: ch.id,
                    chapterNumber: chIdx + 1,
                    matchCount: count,
                    matchedPlacementIds: matched.map(\.placement.id),
                    status: status
                )

                if !chPages.isEmpty, let minPer = rule.minPerChapter, count < minPer {
                    let firstPage = chPages.first
                    appendFinding(
                        key: "motif.below_min.\(rule.id).\(ch.id)",
                        severity: .warning,
                        category: .motif,
                        title: "Motif '\(rule.label)' below chapter target",
                        detail: String(format: "Ch %02d (%@) has %d match(es), below minimum of %d.", chIdx + 1, ch.title, count, minPer),
                        suggestion: "Add \(minPer - count) more page(s) tagged with [\(rule.matchTags.joined(separator: ", "))] in this chapter.",
                        chapterId: ch.id,
                        beatId: firstPage?.beat.id ?? beatsByChapterId[ch.id]?.first?.id,
                        placementId: firstPage?.placement.id,
                        affectedPageNumbers: firstPage.map { [$0.globalPageNumber] } ?? []
                    )
                }

                if let maxPer = rule.maxPerChapter, count > maxPer {
                    let firstMatched = matched.first ?? chPages.first
                    appendFinding(
                        key: "motif.above_max.\(rule.id).\(ch.id)",
                        severity: .info,
                        category: .motif,
                        title: "Motif '\(rule.label)' exceeds chapter max",
                        detail: String(format: "Ch %02d (%@) has %d match(es) vs max %d.", chIdx + 1, ch.title, count, maxPer),
                        suggestion: "Swap a few panels in Ch \(String(format: "%02d", chIdx + 1)) to keep '\(rule.label)' from feeling repetitive.",
                        chapterId: ch.id,
                        beatId: firstMatched?.beat.id,
                        placementId: firstMatched?.placement.id,
                        affectedPageNumbers: matched.map(\.globalPageNumber)
                    )
                }
            }

            // Longest gap across populated chapters
            var longestGap = 0
            if populatedChapterIndices.count >= 2 {
                var currentRun = 0
                for popIdx in populatedChapterIndices {
                    let ch = chapters[popIdx]
                    if (cells[ch.id]?.matchCount ?? 0) == 0 {
                        currentRun += 1
                        longestGap = max(longestGap, currentRun)
                    } else {
                        currentRun = 0
                    }
                }
            }

            if let maxGap = rule.maxGapChapters, longestGap >= maxGap, !populatedChapterIndices.isEmpty {
                let firstGapChapterIdx = populatedChapterIndices.first { (cells[chapters[$0].id]?.matchCount ?? 0) == 0 }
                let targetCh = firstGapChapterIdx.map { chapters[$0] }
                let targetPage = targetCh.flatMap { pagesByChapterId[$0.id]?.first }
                appendFinding(
                    key: "motif.gap.\(rule.id)",
                    severity: .warning,
                    category: .motif,
                    title: "Running gag/motif '\(rule.label)' missing for \(longestGap) chapters",
                    detail: "No occurrence across \(longestGap) consecutive populated chapters (limit: \(maxGap)).",
                    suggestion: "Seed at least one callback to '\(rule.label)' to keep the running thread alive.",
                    chapterId: targetCh?.id,
                    beatId: targetPage?.beat.id ?? targetCh.flatMap { beatsByChapterId[$0.id]?.first?.id },
                    placementId: targetPage?.placement.id,
                    affectedPageNumbers: targetPage.map { [$0.globalPageNumber] } ?? []
                )
            }

            motifRows.append(
                StoryMotifRow(
                    rule: rule,
                    totalMatches: totalMatches,
                    chaptersPresentCount: chaptersPresent,
                    longestGapChapters: longestGap,
                    cellsByChapterId: cells
                )
            )
        }

        // MARK: - 4. Story Doctor Audits (Rules 1-9)

        // Rule 1: Consecutive identical tags in Camera, Camera Angle, Pose, Context
        let monotonyCategories: [(id: String, name: String)] = [
            ("camera", "Camera & Framing"),
            ("camera_angle", "Camera Angle"),
            ("pose", "Pose & Posture"),
            ("context", "Context & Setting")
        ]
        for cat in monotonyCategories {
            var pagesWithCatTag: [(page: StoryPageEntry, matchingTags: Set<String>)] = []
            for page in orderedPages {
                let matching = Set(page.asset.tags.compactMap { raw -> String? in
                    guard TagTaxonomy.category(forTagName: raw)?.id == cat.id else { return nil }
                    return raw.lowercased()
                })
                pagesWithCatTag.append((page, matching))
            }

            // Collect unique tags seen in this category
            let allTagsInCat = Set(pagesWithCatTag.flatMap(\.matchingTags)).sorted()
            for tagLower in allTagsInCat {
                var runStart = 0
                while runStart < pagesWithCatTag.count {
                    guard pagesWithCatTag[runStart].matchingTags.contains(tagLower) else {
                        runStart += 1
                        continue
                    }
                    var runEnd = runStart
                    while runEnd + 1 < pagesWithCatTag.count && pagesWithCatTag[runEnd + 1].matchingTags.contains(tagLower) {
                        runEnd += 1
                    }
                    let runLen = runEnd - runStart + 1
                    if runLen >= max(2, thresholds.maxConsecutiveSameTag) {
                        let first = pagesWithCatTag[runStart].page
                        let pageNums = (runStart...runEnd).map { pagesWithCatTag[$0].page.globalPageNumber }
                        let displayTag = first.asset.tags.first { $0.lowercased() == tagLower } ?? tagLower
                        appendFinding(
                            key: "monotony.tag.\(cat.id).\(tagLower).\(first.placement.id)",
                            severity: runLen >= thresholds.maxConsecutiveSameTag + 2 ? .warning : .info,
                            category: .monotony,
                            title: "\(runLen) consecutive pages with '\(displayTag)' (\(cat.name))",
                            detail: "Pages p.\(pageNums.first ?? 0)–p.\(pageNums.last ?? 0) share the same \(cat.name.lowercased()) tag.",
                            suggestion: "Break up the sequence with a contrasting \(cat.name.lowercased()) choice (e.g. close-up, wide establishing shot, or reaction cut).",
                            chapterId: first.chapter.id,
                            beatId: first.beat.id,
                            placementId: first.placement.id,
                            affectedPageNumbers: pageNums
                        )
                    }
                    runStart = runEnd + 1
                }
            }
        }

        // Rule 2: Adjacent dhash visual similarity
        if orderedPages.count >= 2 {
            for i in 0..<(orderedPages.count - 1) {
                let a = orderedPages[i]
                let b = orderedPages[i + 1]
                guard a.asset.id != b.asset.id, a.asset.dhash != 0, b.asset.dhash != 0 else { continue }
                let dist = (a.asset.dhash ^ b.asset.dhash).nonzeroBitCount
                if dist <= thresholds.dhashSimilarityThreshold {
                    appendFinding(
                        key: "monotony.dhash.\(a.placement.id).\(b.placement.id)",
                        severity: .warning,
                        category: .monotony,
                        title: "Visually similar adjacent pages (p.\(a.globalPageNumber) & p.\(b.globalPageNumber))",
                        detail: "Perceptual dHash distance is \(dist) (≤ \(thresholds.dhashSimilarityThreshold)) between '\(a.asset.filename)' and '\(b.asset.filename)'.",
                        suggestion: "Insert a contrasting composition or verify these aren't near-identical AI renders placed back-to-back.",
                        chapterId: b.chapter.id,
                        beatId: b.beat.id,
                        placementId: b.placement.id,
                        affectedPageNumbers: [a.globalPageNumber, b.globalPageNumber]
                    )
                }
            }
        }

        // Rule 3: Dialogue walls (> maxWordsPerPage)
        for page in orderedPages {
            let wc = wordsByPlacementId[page.placement.id] ?? 0
            if wc > thresholds.maxWordsPerPage {
                appendFinding(
                    key: "dialogue.wall.\(page.placement.id)",
                    severity: .warning,
                    category: .dialogue,
                    title: "Heavy speech-bubble text on p.\(page.globalPageNumber) (\(wc) words)",
                    detail: "In \(String(format: "Ch %02d · %@", page.chapterIndex + 1, page.chapter.title)), lettering notes exceed \(thresholds.maxWordsPerPage) words.",
                    suggestion: "Trim dialogue or split exposition across two pages so speech bubbles don't cover artwork in Affinity.",
                    chapterId: page.chapter.id,
                    beatId: page.beat.id,
                    placementId: page.placement.id,
                    affectedPageNumbers: [page.globalPageNumber]
                )
            }
        }

        // Rule 4: Consecutive dialogue pages without a silent panel (only if project uses page notes at all)
        if totalNotedAll > 0 {
            var idx = 0
            while idx < orderedPages.count {
                guard (wordsByPlacementId[orderedPages[idx].placement.id] ?? 0) > 0 else {
                    idx += 1
                    continue
                }
                var end = idx
                while end + 1 < orderedPages.count && (wordsByPlacementId[orderedPages[end + 1].placement.id] ?? 0) > 0 {
                    end += 1
                }
                let runLen = end - idx + 1
                if runLen >= max(3, thresholds.maxConsecutiveDialoguePages) {
                    let first = orderedPages[idx]
                    let pageNums = (idx...end).map { orderedPages[$0].globalPageNumber }
                    appendFinding(
                        key: "dialogue.streak.\(first.placement.id)",
                        severity: .info,
                        category: .dialogue,
                        title: "\(runLen) straight text-bearing pages without a silent visual breather",
                        detail: "Pages p.\(pageNums.first ?? 0)–p.\(pageNums.last ?? 0) all carry speech bubbles or captions.",
                        suggestion: "Consider keeping 1 visual reaction or atmospheric silent page to give the reader's eye breathing room.",
                        chapterId: first.chapter.id,
                        beatId: first.beat.id,
                        placementId: first.placement.id,
                        affectedPageNumbers: pageNums
                    )
                }
                idx = end + 1
            }
        }

        // Rule 5 & Rule 6: Character Dormancy Gaps & Chapter Saturation
        var chapterIndicesByChar: [String: Set<Int>] = [:]
        var charCountsByChapterIdx: [Int: [String: Int]] = [:]

        for page in orderedPages {
            let pageChars = Set(page.asset.allCharacterIds.filter { validCharIds.contains($0) })
            for cid in pageChars {
                chapterIndicesByChar[cid, default: []].insert(page.chapterIndex)
                charCountsByChapterIdx[page.chapterIndex, default: [:]][cid, default: 0] += 1
            }
        }

        if populatedChapterIndices.count >= 2 {
            for char in characters {
                guard let presentSet = chapterIndicesByChar[char.id], !presentSet.isEmpty else { continue }
                let sortedPresent = presentSet.sorted()
                for idx in 0..<(sortedPresent.count - 1) {
                    let prev = sortedPresent[idx]
                    let next = sortedPresent[idx + 1]
                    let gapPopChapters = populatedChapterIndices.filter { $0 > prev && $0 < next }
                    if gapPopChapters.count >= thresholds.maxDormancyChapters, let firstGapIdx = gapPopChapters.first {
                        let gapChapter = chapters[firstGapIdx]
                        let firstPage = pagesByChapterId[gapChapter.id]?.first
                        appendFinding(
                            key: "character.dormancy.\(char.id).\(prev).\(next)",
                            severity: .info,
                            category: .character,
                            title: "'\(char.name)' absent for \(gapPopChapters.count) chapters",
                            detail: "Appears in Ch \(String(format: "%02d", prev + 1)) and returns in Ch \(String(format: "%02d", next + 1)).",
                            suggestion: "If unintentional, add a brief cameo or reaction shot of '\(char.name)' in the intervening chapters.",
                            chapterId: gapChapter.id,
                            beatId: firstPage?.beat.id ?? beatsByChapterId[gapChapter.id]?.first?.id,
                            placementId: firstPage?.placement.id,
                            affectedPageNumbers: firstPage.map { [$0.globalPageNumber] } ?? []
                        )
                    }
                }
            }
        }

        if activePageCountsByChar.count >= 2 {
            for popIdx in populatedChapterIndices {
                let ch = chapters[popIdx]
                let chTotal = pagesByChapterId[ch.id]?.count ?? 0
                guard chTotal >= 4, let counts = charCountsByChapterIdx[popIdx] else { continue }
                if let top = counts.max(by: { $0.value < $1.value }),
                   let topChar = charsById[top.key] {
                    let share = (Double(top.value) / Double(chTotal)) * 100.0
                    if share > thresholds.maxChapterDominancePercent {
                        let firstPage = pagesByChapterId[ch.id]?.first
                        appendFinding(
                            key: "character.saturation.\(ch.id).\(topChar.id)",
                            severity: .info,
                            category: .character,
                            title: "'\(topChar.name)' appears on \(Int(share.rounded()))% of Ch \(String(format: "%02d", popIdx + 1))",
                            detail: "\(top.value) of \(chTotal) pages in '\(ch.title)' feature '\(topChar.name)'.",
                            suggestion: "Consider weaving in a supporting cast reaction or B-plot cut for visual contrast.",
                            chapterId: ch.id,
                            beatId: firstPage?.beat.id,
                            placementId: firstPage?.placement.id,
                            affectedPageNumbers: firstPage.map { [$0.globalPageNumber] } ?? []
                        )
                    }
                }
            }
        }

        // Rule 7: Chapter Overlength
        for summary in pacingSummaries where summary.isOverlength {
            let firstPage = pagesByChapterId[summary.chapter.id]?.first
            appendFinding(
                key: "structure.overlength.\(summary.chapter.id)",
                severity: .info,
                category: .structure,
                title: String(format: "Ch %02d '%@' exceeds target length (%d/%dp)", summary.chapterNumber, summary.chapter.title, summary.placedPages, summary.targetPages),
                detail: "Chapter is at \(Int(summary.fillPercent.rounded()))% of template target (threshold: \(Int(thresholds.chapterOverlengthPercent.rounded()))%).",
                suggestion: "Trim redundant beats or rebalance target page counts across adjacent chapters.",
                chapterId: summary.chapter.id,
                beatId: firstPage?.beat.id ?? beatsByChapterId[summary.chapter.id]?.first?.id,
                placementId: firstPage?.placement.id,
                affectedPageNumbers: firstPage.map { [$0.globalPageNumber] } ?? []
            )
        }

        // Rule 8: Duplicate Asset Placements across book
        for (assetId, uses) in placementsByAssetId where uses.count >= 2 {
            let first = uses[0]
            let second = uses[1]
            let pageNums = uses.map(\.globalPageNumber)
            appendFinding(
                key: "structure.duplicate.\(assetId)",
                severity: .warning,
                category: .structure,
                title: "Same image placed \(uses.count)× in Story ('\(first.asset.filename)')",
                detail: "Placed on pages \(pageNums.map { "p.\($0)" }.joined(separator: ", ")).",
                suggestion: "Replace duplicate placements unless the repetition is an intentional flashback or visual callback.",
                chapterId: second.chapter.id,
                beatId: second.beat.id,
                placementId: second.placement.id,
                affectedPageNumbers: pageNums
            )
        }

        // Rule 9: Low-Resolution Story Pages
        for page in orderedPages {
            let w = page.asset.width
            let h = page.asset.height
            if w > 0 && h > 0 && min(w, h) < thresholds.minResolutionPx {
                appendFinding(
                    key: "structure.lowres.\(page.placement.id)",
                    severity: .error,
                    category: .structure,
                    title: "Low-resolution artwork on p.\(page.globalPageNumber) (\(w)×\(h) px)",
                    detail: "'\(page.asset.filename)' is below the \(thresholds.minResolutionPx) px print minimum.",
                    suggestion: "Upscale this page in Finish and use 'Replace File…' before exporting PDF/X-1a for IngramSpark.",
                    chapterId: page.chapter.id,
                    beatId: page.beat.id,
                    placementId: page.placement.id,
                    affectedPageNumbers: [page.globalPageNumber]
                )
            }
        }

        let sortedFindings = rawFindings.sorted { lhs, rhs in
            if lhs.isDismissed != rhs.isDismissed { return !lhs.isDismissed }
            if lhs.severity != rhs.severity { return lhs.severity < rhs.severity }
            let lp = lhs.affectedPageNumbers.first ?? Int.max
            let rp = rhs.affectedPageNumbers.first ?? Int.max
            if lp != rp { return lp < rp }
            return lhs.title < rhs.title
        }

        let activeFindings = sortedFindings.filter { !$0.isDismissed }
        let dismissedFindings = sortedFindings.filter { $0.isDismissed }

        let errCount = activeFindings.filter { $0.severity == .error }.count
        let warnCount = activeFindings.filter { $0.severity == .warning }.count
        let infoCount = activeFindings.filter { $0.severity == .info }.count

        let computedScore: Int
        if orderedPages.isEmpty {
            computedScore = chapters.isEmpty ? 0 : 100
        } else {
            let penalty = errCount * 15 + min(45, warnCount * 6) + min(20, infoCount * 2)
            computedScore = max(0, min(100, 100 - penalty))
        }
        let grade: String
        if orderedPages.isEmpty {
            grade = "NO PAGES"
        } else if computedScore >= 90 {
            grade = "EXCELLENT"
        } else if computedScore >= 75 {
            grade = "STRONG"
        } else if computedScore >= 50 {
            grade = "NEEDS TUNING"
        } else {
            grade = "ATTENTION"
        }

        let health = StoryBookHealthScore(
            score: computedScore,
            gradeLabel: grade,
            activeErrorCount: errCount,
            activeWarningCount: warnCount,
            activeInfoCount: infoCount,
            dismissedCount: dismissedFindings.count,
            isTotalPageCountEven: orderedPages.count % 2 == 0
        )

        return StoryComprehensiveAnalytics(
            healthScore: health,
            readinessRows: readinessRows,
            findings: sortedFindings,
            activeFindings: activeFindings,
            dismissedFindings: dismissedFindings,
            pairings: pairings,
            unmetMainPairs: unmetMainPairs,
            pacingSummaries: pacingSummaries,
            motifRows: motifRows,
            totalWords: totalWordsAll,
            totalNotedPages: totalNotedAll,
            totalSilentPages: totalSilentAll
        )
    }

    public static func buildTagMix(
        categoryId: String,
        chapters: [StoryChapter],
        orderedPages: [StoryPageEntry]
    ) -> [StoryCategoryChapterMix] {
        let pagesByChapter = Dictionary(grouping: orderedPages, by: { $0.chapter.id })
        let catTagsLower = Set(
            (TagTaxonomy.category(forCategoryId: categoryId)?.tags ?? [])
                .map { $0.lowercased() }
        )

        return chapters.enumerated().map { idx, ch in
            let chPages = pagesByChapter[ch.id] ?? []
            var tagCounts: [String: Int] = [:]
            var displayNames: [String: String] = [:]
            var taggedPages = 0

            for page in chPages {
                var pageMatched = false
                for tag in page.asset.tags {
                    let lower = tag.lowercased()
                    let matchesCat: Bool
                    if categoryId == "custom" {
                        matchesCat = TagTaxonomy.category(forTagName: tag) == nil || catTagsLower.contains(lower)
                    } else {
                        matchesCat = catTagsLower.contains(lower) || TagTaxonomy.category(forTagName: tag)?.id == categoryId
                    }
                    if matchesCat {
                        tagCounts[lower, default: 0] += 1
                        if displayNames[lower] == nil { displayNames[lower] = tag }
                        pageMatched = true
                    }
                }
                if pageMatched { taggedPages += 1 }
            }

            let totalHits = max(1, tagCounts.values.reduce(0, +))
            let slices = tagCounts.map { lower, count in
                StoryCategoryTagSlice(
                    tag: displayNames[lower] ?? lower,
                    count: count,
                    sharePercent: (Double(count) / Double(totalHits)) * 100.0
                )
            }.sorted { lhs, rhs in
                if lhs.count != rhs.count { return lhs.count > rhs.count }
                return lhs.tag.localizedCaseInsensitiveCompare(rhs.tag) == .orderedAscending
            }

            return StoryCategoryChapterMix(
                chapter: ch,
                chapterNumber: idx + 1,
                totalPlacedPages: chPages.count,
                taggedPagesCount: taggedPages,
                slices: slices
            )
        }
    }

    public static func matchingPages(
        forMotif rule: StoryMotifRule,
        chapterId: String?,
        orderedPages: [StoryPageEntry]
    ) -> [StoryOverviewPageAppearance] {
        orderedPages.compactMap { page in
            if let chapterId, page.chapter.id != chapterId { return nil }
            guard rule.matches(entry: page) else { return nil }
            return StoryOverviewPageAppearance(page: page, isLead: true)
        }
    }

    public static func renderFullAuditMarkdownReport(
        projectName: String,
        analytics: StoryComprehensiveAnalytics,
        overviewReport: StoryOverviewReport,
        openGapsReport: StoryOpenGapsReport
    ) -> String {
        var lines: [String] = []
        lines.append("# \(projectName) — Story Overview & Audit Report")
        lines.append("")
        lines.append("## 1. Book Health & Readiness")
        lines.append("- **Health Score:** \(analytics.healthScore.score)/100 (\(analytics.healthScore.gradeLabel))")
        lines.append("- **Pages:** \(analytics.totalPlacedPages) placed / \(analytics.totalTargetPages) target (\(analytics.healthScore.isTotalPageCountEven ? "Even ✓" : "Odd"))")
        lines.append("- **Active Findings:** \(analytics.healthScore.activeErrorCount) errors, \(analytics.healthScore.activeWarningCount) warnings, \(analytics.healthScore.activeInfoCount) suggestions (\(analytics.healthScore.dismissedCount) ignored)")
        lines.append("- **Lettering Notes:** \(analytics.totalNotedPages)/\(analytics.totalPlacedPages) pages noted (\(analytics.totalWords) words total, \(analytics.totalSilentPages) silent pages)")
        lines.append("")

        if !analytics.readinessRows.isEmpty {
            lines.append("| Chapter | Story | Notes | Artwork | Pre-Flight PDF |")
            lines.append("|---|---:|---:|---:|---|")
            for row in analytics.readinessRows {
                let pdfText = row.isPdfReady ? "Ready (\(row.pdfPageCount)p)\(row.isPdfOutdated ? " *" : "")" : "Missing"
                lines.append(String(
                    format: "| %02d · %@ | %d/%dp | %d/%d (%dw) | %d/%d ✓ | %@ |",
                    row.chapterNumber,
                    row.chapter.title.replacingOccurrences(of: "|", with: "/"),
                    row.placedPages,
                    row.targetPages,
                    row.notedPagesCount,
                    row.placedPages,
                    row.totalWords,
                    row.finishedPagesCount,
                    row.placedPages,
                    pdfText
                ))
            }
            lines.append("")
        }

        lines.append("## 2. Story Doctor Findings (\(analytics.activeFindings.count) active)")
        if analytics.activeFindings.isEmpty {
            lines.append("- No active warnings or monotony flags.")
        } else {
            for f in analytics.activeFindings {
                lines.append("- **[\(f.severity.label) · \(f.category.label)] \(f.title)** — \(f.detail) _Suggestion: \(f.suggestion)_")
            }
        }
        lines.append("")

        lines.append("## 3. Cast Screen Time & Pairings")
        for row in overviewReport.sortedRows(by: .screenTime, includeUnused: true) {
            lines.append(String(format: "- **%@**: %dp (%.1f%% · %dL / %dC · %d/%d ch)", row.character.name, row.totalPages, row.screenTimePercent, row.leadPages, row.coStarPages, row.chaptersPresentCount, row.totalChaptersCount))
        }
        if !analytics.pairings.isEmpty {
            lines.append("")
            lines.append("**Top Character Pairings:**")
            for pair in analytics.pairings.prefix(10) {
                lines.append("- \(pair.charA.name) + \(pair.charB.name): \(pair.sharedPagesCount) page(s) across \(pair.chaptersTogetherCount) chapter(s)")
            }
        }
        lines.append("")

        lines.append("## 4. Open Template Gaps")
        lines.append(openGapsReport.renderShotListText(projectName: projectName, filter: .allGaps))
        return lines.joined(separator: "\n")
    }
}
