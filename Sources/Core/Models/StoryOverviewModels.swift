import Foundation

// MARK: - Story Overview Analytics Models & Engine

public enum StoryOverviewSortMode: String, CaseIterable, Identifiable, Sendable {
    case screenTime
    case firstAppearance
    case name

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .screenTime: return "Screen Time ↓"
        case .firstAppearance: return "First Appearance"
        case .name: return "Name A–Z"
        }
    }
}

public enum StoryOverviewSelection: Equatable, Hashable, Sendable {
    case character(characterId: String, chapterId: String?)
    case unassigned(chapterId: String?)
    case pairing(charAId: String, charBId: String)
    case motif(motifId: String, chapterId: String?)

    public var characterId: String? {
        switch self {
        case .character(let cid, _): return cid
        case .unassigned, .pairing, .motif: return nil
        }
    }

    public var chapterId: String? {
        switch self {
        case .character(_, let chId): return chId
        case .unassigned(let chId): return chId
        case .motif(_, let chId): return chId
        case .pairing: return nil
        }
    }

    public var isUnassigned: Bool {
        if case .unassigned = self { return true }
        return false
    }
}

public struct StoryChapterOverviewColumn: Identifiable, Equatable, Sendable {
    public var id: String { chapter.id }
    public let chapterIndex: Int
    public let chapterNumber: Int
    public let chapter: StoryChapter
    public let totalPlacedPages: Int
    public let finishedPages: Int
    public let targetPages: Int
    public let unassignedPages: Int

    public init(
        chapterIndex: Int,
        chapterNumber: Int,
        chapter: StoryChapter,
        totalPlacedPages: Int,
        finishedPages: Int,
        targetPages: Int,
        unassignedPages: Int
    ) {
        self.chapterIndex = chapterIndex
        self.chapterNumber = chapterNumber
        self.chapter = chapter
        self.totalPlacedPages = totalPlacedPages
        self.finishedPages = finishedPages
        self.targetPages = targetPages
        self.unassignedPages = unassignedPages
    }
}

public struct StoryOverviewCellStats: Identifiable, Equatable, Sendable {
    public var id: String { "\(characterId)::\(chapterId)" }
    public let characterId: String
    public let chapterId: String
    public let chapterNumber: Int
    public let chapterTitle: String
    public let leadCount: Int
    public let coStarCount: Int
    public let totalCount: Int
    public let chapterTotalPages: Int
    public let chapterSharePercent: Double

    public init(
        characterId: String,
        chapterId: String,
        chapterNumber: Int,
        chapterTitle: String,
        leadCount: Int,
        coStarCount: Int,
        chapterTotalPages: Int
    ) {
        self.characterId = characterId
        self.chapterId = chapterId
        self.chapterNumber = chapterNumber
        self.chapterTitle = chapterTitle
        self.leadCount = leadCount
        self.coStarCount = coStarCount
        let total = leadCount + coStarCount
        self.totalCount = total
        self.chapterTotalPages = chapterTotalPages
        self.chapterSharePercent = chapterTotalPages > 0
            ? (Double(total) / Double(chapterTotalPages)) * 100.0
            : 0.0
    }
}

public struct StoryOverviewPageAppearance: Identifiable, Sendable {
    public var id: String { "\(page.id)::\(isLead ? "L" : "C")" }
    public let page: StoryPageEntry
    public let isLead: Bool

    public init(page: StoryPageEntry, isLead: Bool) {
        self.page = page
        self.isLead = isLead
    }
}

public struct StoryCharacterOverviewRow: Identifiable, Equatable, Sendable {
    public var id: String { character.id }
    public let character: VaultCharacter
    public let totalPages: Int
    public let leadPages: Int
    public let coStarPages: Int
    public let totalStoryPages: Int
    public let screenTimePercent: Double
    public let leadPercent: Double
    public let coStarPercent: Double
    public let chaptersPresentCount: Int
    public let totalChaptersCount: Int
    public let firstAppearanceChapterNumber: Int?
    public let firstAppearancePageNumber: Int?
    public let lastAppearanceChapterNumber: Int?
    public let lastAppearancePageNumber: Int?
    public let cellsByChapterId: [String: StoryOverviewCellStats]

    public var isUnused: Bool { totalPages == 0 }

    public init(
        character: VaultCharacter,
        totalPages: Int,
        leadPages: Int,
        coStarPages: Int,
        totalStoryPages: Int,
        chaptersPresentCount: Int,
        totalChaptersCount: Int,
        firstAppearanceChapterNumber: Int?,
        firstAppearancePageNumber: Int?,
        lastAppearanceChapterNumber: Int?,
        lastAppearancePageNumber: Int?,
        cellsByChapterId: [String: StoryOverviewCellStats]
    ) {
        self.character = character
        self.totalPages = totalPages
        self.leadPages = leadPages
        self.coStarPages = coStarPages
        self.totalStoryPages = totalStoryPages
        self.screenTimePercent = totalStoryPages > 0 ? (Double(totalPages) / Double(totalStoryPages)) * 100.0 : 0.0
        self.leadPercent = totalStoryPages > 0 ? (Double(leadPages) / Double(totalStoryPages)) * 100.0 : 0.0
        self.coStarPercent = totalStoryPages > 0 ? (Double(coStarPages) / Double(totalStoryPages)) * 100.0 : 0.0
        self.chaptersPresentCount = chaptersPresentCount
        self.totalChaptersCount = totalChaptersCount
        self.firstAppearanceChapterNumber = firstAppearanceChapterNumber
        self.firstAppearancePageNumber = firstAppearancePageNumber
        self.lastAppearanceChapterNumber = lastAppearanceChapterNumber
        self.lastAppearancePageNumber = lastAppearancePageNumber
        self.cellsByChapterId = cellsByChapterId
    }
}

public struct StoryOverviewReport: Sendable {
    public let chapters: [StoryChapterOverviewColumn]
    public let characterRows: [StoryCharacterOverviewRow]
    public let unassignedCellsByChapterId: [String: StoryOverviewCellStats]
    public let totalStoryPages: Int
    public let unassignedTotalPages: Int
    public let activeCastCount: Int
    public let totalCastCount: Int
    public let maxCellCount: Int
    public let unassignedPercent: Double

    public static let unassignedSentinelId = "__unassigned__"

    public var unusedCastCount: Int {
        max(0, totalCastCount - activeCastCount)
    }

    public func sortedRows(by mode: StoryOverviewSortMode, includeUnused: Bool) -> [StoryCharacterOverviewRow] {
        let filtered = includeUnused ? characterRows : characterRows.filter { !$0.isUnused }
        return filtered.sorted { lhs, rhs in
            switch mode {
            case .screenTime:
                if lhs.totalPages != rhs.totalPages { return lhs.totalPages > rhs.totalPages }
                if lhs.leadPages != rhs.leadPages { return lhs.leadPages > rhs.leadPages }
                return lhs.character.name.localizedCaseInsensitiveCompare(rhs.character.name) == .orderedAscending
            case .firstAppearance:
                switch (lhs.firstAppearancePageNumber, rhs.firstAppearancePageNumber) {
                case let (a?, b?):
                    if a != b { return a < b }
                case (_?, nil):
                    return true
                case (nil, _?):
                    return false
                case (nil, nil):
                    break
                }
                if lhs.totalPages != rhs.totalPages { return lhs.totalPages > rhs.totalPages }
                return lhs.character.name.localizedCaseInsensitiveCompare(rhs.character.name) == .orderedAscending
            case .name:
                return lhs.character.name.localizedCaseInsensitiveCompare(rhs.character.name) == .orderedAscending
            }
        }
    }

    public func matchingPages(
        for selection: StoryOverviewSelection,
        orderedPages: [StoryPageEntry],
        validCharacterIds: Set<String>
    ) -> [StoryOverviewPageAppearance] {
        switch selection {
        case .character(let cid, let chapterId):
            var result: [StoryOverviewPageAppearance] = []
            for page in orderedPages {
                if let chapterId, page.chapter.id != chapterId { continue }
                let primaryValid = page.asset.characterId.flatMap { validCharacterIds.contains($0) ? $0 : nil }
                if primaryValid == cid {
                    result.append(StoryOverviewPageAppearance(page: page, isLead: true))
                } else if page.asset.secondaryCharacterIds.contains(cid) && validCharacterIds.contains(cid) {
                    result.append(StoryOverviewPageAppearance(page: page, isLead: false))
                }
            }
            return result

        case .unassigned(let chapterId):
            var result: [StoryOverviewPageAppearance] = []
            for page in orderedPages {
                if let chapterId, page.chapter.id != chapterId { continue }
                let hasValidPrimary = page.asset.characterId.map { validCharacterIds.contains($0) } ?? false
                let hasValidCoStar = page.asset.secondaryCharacterIds.contains { validCharacterIds.contains($0) }
                if !hasValidPrimary && !hasValidCoStar {
                    result.append(StoryOverviewPageAppearance(page: page, isLead: false))
                }
            }
            return result

        case .pairing(let charAId, let charBId):
            var result: [StoryOverviewPageAppearance] = []
            for page in orderedPages {
                let ids = Set(page.asset.allCharacterIds.filter { validCharacterIds.contains($0) })
                if ids.contains(charAId) && ids.contains(charBId) {
                    let isLeadA = page.asset.characterId == charAId
                    result.append(StoryOverviewPageAppearance(page: page, isLead: isLeadA))
                }
            }
            return result

        case .motif:
            return []
        }
    }
}

public enum StoryOverviewEngine {
    public static func buildReport(
        chapters: [StoryChapter],
        characters: [VaultCharacter],
        orderedPages: [StoryPageEntry]
    ) -> StoryOverviewReport {
        let validCharIds = Set(characters.map(\.id))
        let totalStoryPages = orderedPages.count

        var pagesByChapterId: [String: [StoryPageEntry]] = [:]
        for page in orderedPages {
            pagesByChapterId[page.chapter.id, default: []].append(page)
        }

        // Accumulate per-(characterId, chapterId) counts & per-character overall metrics
        var leadCountsByCharChapter: [String: [String: Int]] = [:]
        var coStarCountsByCharChapter: [String: [String: Int]] = [:]
        var totalLeadByChar: [String: Int] = [:]
        var totalCoStarByChar: [String: Int] = [:]
        var firstAppearanceByChar: [String: (chapterNum: Int, pageNum: Int)] = [:]
        var lastAppearanceByChar: [String: (chapterNum: Int, pageNum: Int)] = [:]
        var unassignedByChapter: [String: Int] = [:]
        var unassignedTotal = 0

        for page in orderedPages {
            let chapterId = page.chapter.id
            let chapterNumber = page.chapterIndex + 1

            let primaryId = page.asset.characterId.flatMap { validCharIds.contains($0) ? $0 : nil }
            var seenOnPage: Set<String> = []
            var coStarIds: [String] = []
            if let pid = primaryId {
                seenOnPage.insert(pid)
            }
            for secId in page.asset.secondaryCharacterIds where validCharIds.contains(secId) && !seenOnPage.contains(secId) {
                seenOnPage.insert(secId)
                coStarIds.append(secId)
            }

            if primaryId == nil && coStarIds.isEmpty {
                unassignedTotal += 1
                unassignedByChapter[chapterId, default: 0] += 1
                continue
            }

            if let pid = primaryId {
                leadCountsByCharChapter[pid, default: [:]][chapterId, default: 0] += 1
                totalLeadByChar[pid, default: 0] += 1
                if firstAppearanceByChar[pid] == nil {
                    firstAppearanceByChar[pid] = (chapterNumber, page.globalPageNumber)
                }
                lastAppearanceByChar[pid] = (chapterNumber, page.globalPageNumber)
            }

            for coId in coStarIds {
                coStarCountsByCharChapter[coId, default: [:]][chapterId, default: 0] += 1
                totalCoStarByChar[coId, default: 0] += 1
                if firstAppearanceByChar[coId] == nil {
                    firstAppearanceByChar[coId] = (chapterNumber, page.globalPageNumber)
                }
                lastAppearanceByChar[coId] = (chapterNumber, page.globalPageNumber)
            }
        }

        // Build Chapter columns
        let chapterColumns: [StoryChapterOverviewColumn] = chapters.enumerated().map { idx, ch in
            let chPages = pagesByChapterId[ch.id] ?? []
            let finished = chPages.filter { $0.asset.isFinished }.count
            return StoryChapterOverviewColumn(
                chapterIndex: idx,
                chapterNumber: idx + 1,
                chapter: ch,
                totalPlacedPages: chPages.count,
                finishedPages: finished,
                targetPages: ch.targetPages,
                unassignedPages: unassignedByChapter[ch.id] ?? 0
            )
        }

        // Build Unassigned cells per chapter
        var unassignedCells: [String: StoryOverviewCellStats] = [:]
        for col in chapterColumns {
            let count = col.unassignedPages
            unassignedCells[col.id] = StoryOverviewCellStats(
                characterId: StoryOverviewReport.unassignedSentinelId,
                chapterId: col.id,
                chapterNumber: col.chapterNumber,
                chapterTitle: col.chapter.title,
                leadCount: count,
                coStarCount: 0,
                chapterTotalPages: col.totalPlacedPages
            )
        }

        // Build Character rows and track global max cell count for heatmap scaling
        var maxCell = 1
        var activeCast = 0
        let charRows: [StoryCharacterOverviewRow] = characters.map { char in
            let leadTotal = totalLeadByChar[char.id] ?? 0
            let coStarTotal = totalCoStarByChar[char.id] ?? 0
            let total = leadTotal + coStarTotal
            if total > 0 { activeCast += 1 }

            var cells: [String: StoryOverviewCellStats] = [:]
            var chaptersPresent = 0
            for col in chapterColumns {
                let lead = leadCountsByCharChapter[char.id]?[col.id] ?? 0
                let coStar = coStarCountsByCharChapter[char.id]?[col.id] ?? 0
                if lead + coStar > 0 {
                    chaptersPresent += 1
                    maxCell = max(maxCell, lead + coStar)
                }
                cells[col.id] = StoryOverviewCellStats(
                    characterId: char.id,
                    chapterId: col.id,
                    chapterNumber: col.chapterNumber,
                    chapterTitle: col.chapter.title,
                    leadCount: lead,
                    coStarCount: coStar,
                    chapterTotalPages: col.totalPlacedPages
                )
            }

            let firstApp = firstAppearanceByChar[char.id]
            let lastApp = lastAppearanceByChar[char.id]

            return StoryCharacterOverviewRow(
                character: char,
                totalPages: total,
                leadPages: leadTotal,
                coStarPages: coStarTotal,
                totalStoryPages: totalStoryPages,
                chaptersPresentCount: chaptersPresent,
                totalChaptersCount: chapterColumns.count,
                firstAppearanceChapterNumber: firstApp?.chapterNum,
                firstAppearancePageNumber: firstApp?.pageNum,
                lastAppearanceChapterNumber: lastApp?.chapterNum,
                lastAppearancePageNumber: lastApp?.pageNum,
                cellsByChapterId: cells
            )
        }

        let unassignedPct = totalStoryPages > 0 ? (Double(unassignedTotal) / Double(totalStoryPages)) * 100.0 : 0.0

        return StoryOverviewReport(
            chapters: chapterColumns,
            characterRows: charRows,
            unassignedCellsByChapterId: unassignedCells,
            totalStoryPages: totalStoryPages,
            unassignedTotalPages: unassignedTotal,
            activeCastCount: activeCast,
            totalCastCount: characters.count,
            maxCellCount: maxCell,
            unassignedPercent: unassignedPct
        )
    }

    public static func buildOpenGapsReport(
        chapters: [StoryChapter],
        beats: [StoryBeat],
        placements: [StoryPlacement]
    ) -> StoryOpenGapsReport {
        var placementCountsByBeat: [String: Int] = [:]
        for p in placements {
            placementCountsByBeat[p.beatId, default: 0] += 1
        }

        var chapterGroups: [StoryChapterGapGroup] = []
        var totalTarget = 0
        var totalPlaced = 0
        var totalMissing = 0
        var emptyBeats = 0
        var partialBeats = 0
        var completedBeats = 0
        var totalBeats = 0

        for (chIdx, chapter) in chapters.enumerated() {
            let chapterBeats = beats
                .filter { $0.chapterId == chapter.id }
                .sorted { $0.sortOrder < $1.sortOrder }

            var chBeatGaps: [StoryBeatGap] = []
            var chPlaced = 0
            var chTargetFromBeats = 0

            for (bIdx, beat) in chapterBeats.enumerated() {
                totalBeats += 1
                let placed = placementCountsByBeat[beat.id] ?? 0
                let target = max(0, beat.targetPages)
                chPlaced += placed
                chTargetFromBeats += target

                if placed < target {
                    let missing = target - placed
                    totalMissing += missing
                    if placed == 0 {
                        emptyBeats += 1
                    } else {
                        partialBeats += 1
                    }
                    chBeatGaps.append(
                        StoryBeatGap(
                            chapter: chapter,
                            chapterNumber: chIdx + 1,
                            beat: beat,
                            beatIndex: bIdx,
                            placedPages: placed,
                            targetPages: target,
                            missingPages: missing
                        )
                    )
                } else {
                    completedBeats += 1
                }
            }

            let effectiveTarget = chTargetFromBeats > 0 ? chTargetFromBeats : max(0, chapter.targetPages)
            totalPlaced += chPlaced
            totalTarget += effectiveTarget

            if !chBeatGaps.isEmpty {
                let chMissing = chBeatGaps.reduce(0) { $0 + $1.missingPages }
                chapterGroups.append(
                    StoryChapterGapGroup(
                        chapter: chapter,
                        chapterNumber: chIdx + 1,
                        placedPages: chPlaced,
                        targetPages: effectiveTarget,
                        missingPages: chMissing,
                        beatGaps: chBeatGaps
                    )
                )
            }
        }

        return StoryOpenGapsReport(
            chapterGroups: chapterGroups,
            totalTargetPages: totalTarget,
            totalPlacedPages: totalPlaced,
            totalMissingPages: totalMissing,
            emptyBeatCount: emptyBeats,
            partialBeatCount: partialBeats,
            completedBeatCount: completedBeats,
            totalBeatCount: totalBeats
        )
    }
}

// MARK: - Story Overview Open Gaps & Script Export

public enum StoryOverviewViewMode: String, CaseIterable, Identifiable, Sendable {
    case status
    case castMatrix
    case quotas
    case openGaps
    case storyDoctor
    case pacingAndMotifs

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .status: return "Status"
        case .castMatrix: return "Cast"
        case .quotas: return "Quotas"
        case .openGaps: return "Open Gaps"
        case .storyDoctor: return "Story Doctor"
        case .pacingAndMotifs: return "Pacing & Motifs"
        }
    }
}

public enum StoryGapFilterMode: String, CaseIterable, Identifiable, Sendable {
    case allGaps
    case emptyOnly

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .allGaps: return "All Gaps"
        case .emptyOnly: return "Empty (0p)"
        }
    }
}

public struct StoryBeatGap: Identifiable, Equatable, Sendable {
    public var id: String { beat.id }
    public let chapter: StoryChapter
    public let chapterNumber: Int
    public let beat: StoryBeat
    public let beatIndex: Int
    public let placedPages: Int
    public let targetPages: Int
    public let missingPages: Int

    public var isEmpty: Bool { placedPages == 0 }

    public init(
        chapter: StoryChapter,
        chapterNumber: Int,
        beat: StoryBeat,
        beatIndex: Int,
        placedPages: Int,
        targetPages: Int,
        missingPages: Int
    ) {
        self.chapter = chapter
        self.chapterNumber = chapterNumber
        self.beat = beat
        self.beatIndex = beatIndex
        self.placedPages = placedPages
        self.targetPages = targetPages
        self.missingPages = missingPages
    }
}

public struct StoryChapterGapGroup: Identifiable, Equatable, Sendable {
    public var id: String { chapter.id }
    public let chapter: StoryChapter
    public let chapterNumber: Int
    public let placedPages: Int
    public let targetPages: Int
    public let missingPages: Int
    public let beatGaps: [StoryBeatGap]

    public init(
        chapter: StoryChapter,
        chapterNumber: Int,
        placedPages: Int,
        targetPages: Int,
        missingPages: Int,
        beatGaps: [StoryBeatGap]
    ) {
        self.chapter = chapter
        self.chapterNumber = chapterNumber
        self.placedPages = placedPages
        self.targetPages = targetPages
        self.missingPages = missingPages
        self.beatGaps = beatGaps
    }
}

public struct StoryOpenGapsReport: Sendable {
    public let chapterGroups: [StoryChapterGapGroup]
    public let totalTargetPages: Int
    public let totalPlacedPages: Int
    public let totalMissingPages: Int
    public let emptyBeatCount: Int
    public let partialBeatCount: Int
    public let completedBeatCount: Int
    public let totalBeatCount: Int

    public var totalOpenBeatCount: Int {
        emptyBeatCount + partialBeatCount
    }

    public func filteredGroups(by filter: StoryGapFilterMode) -> [StoryChapterGapGroup] {
        switch filter {
        case .allGaps:
            return chapterGroups
        case .emptyOnly:
            return chapterGroups.compactMap { group in
                let filtered = group.beatGaps.filter(\.isEmpty)
                guard !filtered.isEmpty else { return nil }
                return StoryChapterGapGroup(
                    chapter: group.chapter,
                    chapterNumber: group.chapterNumber,
                    placedPages: group.placedPages,
                    targetPages: group.targetPages,
                    missingPages: filtered.reduce(0) { $0 + $1.missingPages },
                    beatGaps: filtered
                )
            }
        }
    }

    public func renderShotListText(projectName: String, filter: StoryGapFilterMode) -> String {
        let groups = filteredGroups(by: filter)
        var lines: [String] = []
        lines.append("\(projectName) — Open Scene Shot List (\(filter.label))")
        lines.append("Open Beats: \(totalOpenBeatCount) · Missing Pages: \(totalMissingPages)")
        lines.append("")

        if groups.isEmpty {
            lines.append("All Beats filled ✓")
            return lines.joined(separator: "\n")
        }

        for group in groups {
            lines.append(String(format: "== Ch %02d · %@ (%d missing) ==", group.chapterNumber, group.chapter.title, group.missingPages))
            let purposeTrimmed = group.chapter.purpose.trimmingCharacters(in: .whitespacesAndNewlines)
            if !purposeTrimmed.isEmpty {
                lines.append("Purpose: \(purposeTrimmed)")
            }
            for gap in group.beatGaps {
                lines.append("  [ ] \(gap.beat.title) — \(gap.placedPages)/\(gap.targetPages)p (\(gap.missingPages) missing)")
                let descTrimmed = gap.beat.description.trimmingCharacters(in: .whitespacesAndNewlines)
                if !descTrimmed.isEmpty {
                    lines.append("      \(descTrimmed)")
                }
            }
            let dialogueTrimmed = group.chapter.dialogueIdeas.trimmingCharacters(in: .whitespacesAndNewlines)
            if !dialogueTrimmed.isEmpty {
                lines.append("Dialogue Ideas: \(dialogueTrimmed)")
            }
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }
}

public enum StoryChapterScriptExporter {
    public static func renderChapterScript(
        chapter: StoryChapter,
        chapterNumber: Int,
        pages: [StoryPageEntry]
    ) -> String {
        var lines: [String] = []
        lines.append(String(format: "CHAPTER %02d · %@ (%d pages)", chapterNumber, chapter.title, pages.count))
        lines.append(String(repeating: "=", count: 48))

        let purposeTrimmed = chapter.purpose.trimmingCharacters(in: .whitespacesAndNewlines)
        if !purposeTrimmed.isEmpty {
            lines.append("Chapter Purpose: \(purposeTrimmed)")
        }
        lines.append("")

        if pages.isEmpty {
            lines.append("[No pages placed in this chapter]")
            return lines.joined(separator: "\n")
        }

        for entry in pages {
            lines.append(String(format: "Page %02d · Beat: %@ · File: %@", entry.globalPageNumber, entry.beat.title, entry.asset.filename))
            let trimmedNotes = entry.placement.notes.trimmingCharacters(in: .whitespacesAndNewlines)
            lines.append(trimmedNotes.isEmpty ? "[No dialogue / notes yet]" : trimmedNotes)
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }
}
