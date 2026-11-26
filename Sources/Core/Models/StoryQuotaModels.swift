import Foundation

// MARK: - Story Quotas & Strict Template Validation Engine

public enum StoryQuotaRuleKind: String, Sendable, Hashable {
    case tagOnly
    case characterOnly
    case characterAndTag

    public var badgeLabel: String {
        switch self {
        case .tagOnly: return "TAG"
        case .characterOnly: return "CHARACTER"
        case .characterAndTag: return "CHAR + TAG"
        }
    }
}

public enum StoryQuotaScopeFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case storyWide
    case byChapter

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .all: return "All"
        case .storyWide: return "Story-Wide"
        case .byChapter: return "By Chapter"
        }
    }
}

public struct StoryQuota: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let projectId: String
    public var chapterId: String?
    public var characterId: String?
    public var tagName: String?
    public var requiredCount: Int
    public var leadOnly: Bool
    public var note: String
    public var createdAt: Double
    public var updatedAt: Double

    public init(
        id: String = UUID().uuidString,
        projectId: String,
        chapterId: String? = nil,
        characterId: String? = nil,
        tagName: String? = nil,
        requiredCount: Int,
        leadOnly: Bool = false,
        note: String = "",
        createdAt: Double = Date().timeIntervalSince1970,
        updatedAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.projectId = projectId
        self.chapterId = (chapterId?.isEmpty == false) ? chapterId : nil
        self.characterId = (characterId?.isEmpty == false) ? characterId : nil
        self.tagName = (tagName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            ? tagName?.trimmingCharacters(in: .whitespacesAndNewlines)
            : nil
        self.requiredCount = max(1, requiredCount)
        self.leadOnly = leadOnly
        self.note = note
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var ruleKind: StoryQuotaRuleKind {
        if characterId != nil && tagName != nil {
            return .characterAndTag
        } else if characterId != nil {
            return .characterOnly
        } else {
            return .tagOnly
        }
    }
}

// MARK: - Strict Template Cast & Tag Validation Engine

public struct CharacterSlotMatchResult: Identifiable, Sendable {
    public enum MatchKind: String, Sendable {
        case exactName
        case exactSpecies
        case ambiguous
        case missing
        case insufficientDistinct
    }

    public var id: String { slot.key }
    public let slotIndex: Int
    public let slot: StoryTemplateRequiredCharacter
    public let matchKind: MatchKind
    public let matchedCharacter: VaultCharacter?
    public let candidates: [VaultCharacter]
    public let detail: String

    public var isResolved: Bool {
        matchedCharacter != nil && (matchKind == .exactName || matchKind == .exactSpecies)
    }

    public var isBlockingError: Bool {
        matchKind == .missing || matchKind == .insufficientDistinct
    }
}

public struct TagValidationIssue: Identifiable, Sendable {
    public var id: String { "\(scopeLabel)::\(rawTagName.lowercased())" }
    public let scopeLabel: String
    public let rawTagName: String
    public let suggestions: [String]
}

public struct QuotaRuleValidationIssue: Identifiable, Sendable {
    public let id: String
    public let scopeLabel: String
    public let message: String

    public init(id: String = UUID().uuidString, scopeLabel: String, message: String) {
        self.id = id
        self.scopeLabel = scopeLabel
        self.message = message
    }
}

public struct StoryTemplateValidationReport: Sendable {
    public let templateId: String
    public let templateName: String
    public let characterResults: [CharacterSlotMatchResult]
    public let tagIssues: [TagValidationIssue]
    public let ruleIssues: [QuotaRuleValidationIssue]
    public let declaredNewCustomTags: [StoryTemplateCustomTag]
    public let autoCharacterMapping: [String: String] // lowercased slot.key -> characterId
    public let resolvedTagMap: [String: String]       // lowercased rawTag -> canonical tag name

    public var missingOrInsufficientCount: Int {
        characterResults.filter(\.isBlockingError).count
    }

    public var ambiguousCharacterCount: Int {
        characterResults.filter { $0.matchKind == .ambiguous }.count
    }

    public var matchedCharacterCount: Int {
        characterResults.filter(\.isResolved).count
    }

    public var hasHardErrors: Bool {
        missingOrInsufficientCount > 0 || !tagIssues.isEmpty || !ruleIssues.isEmpty
    }

    public var needsDisambiguation: Bool {
        !hasHardErrors && ambiguousCharacterCount > 0
    }

    public var canImportOrApplyDirectly: Bool {
        !hasHardErrors && !needsDisambiguation
    }
}

public enum StoryTemplateValidationEngine {

    public static func validate(
        template: StoryTemplateDocument,
        characters: [VaultCharacter],
        knownTags: [VaultTag]
    ) -> StoryTemplateValidationReport {
        let requiredSlots = template.requiredCharacters ?? []
        var ruleIssues: [QuotaRuleValidationIssue] = []

        // 1. Validate unique keys in requiredCharacters
        var seenKeys: Set<String> = []
        for slot in requiredSlots {
            let lowerKey = slot.key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if lowerKey.isEmpty {
                ruleIssues.append(
                    QuotaRuleValidationIssue(
                        scopeLabel: "Required Cast",
                        message: "A requiredCharacters entry is missing a valid key."
                    )
                )
            } else if !seenKeys.insert(lowerKey).inserted {
                ruleIssues.append(
                    QuotaRuleValidationIssue(
                        scopeLabel: "Required Cast",
                        message: "Duplicate required character key '\(slot.key)' in template."
                    )
                )
            }
        }

        // 2. Character Matching: Name priority, then Species; enforce strict 1:1 distinct mapping
        let charResultsAndMap = evaluateRequiredCharacters(slots: requiredSlots, characters: characters)
        let charResults = charResultsAndMap.results
        let autoMapping = charResultsAndMap.autoMapping

        // 3. Build known tags lookup (Taxonomy canonicals + DB custom/existing tags + template customTags)
        var knownTagLookup: [String: String] = [:]
        for tag in knownTags {
            let clean = tag.name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !clean.isEmpty {
                knownTagLookup[clean.lowercased()] = clean
            }
        }
        for item in TagTaxonomy.allCanonicalTags {
            knownTagLookup[item.name.lowercased()] = item.name
        }

        var declaredNewCustomTags: [StoryTemplateCustomTag] = []
        var seenDeclaredCustomLower: Set<String> = []
        for declared in template.customTags ?? [] {
            let clean = declared.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { continue }
            let lower = clean.lowercased()
            if knownTagLookup[lower] == nil {
                knownTagLookup[lower] = clean
                if seenDeclaredCustomLower.insert(lower).inserted {
                    declaredNewCustomTags.append(
                        StoryTemplateCustomTag(name: clean, category: declared.category)
                    )
                }
            }
        }

        let allKnownNames = Array(knownTagLookup.values).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }

        // 4. Validate Story-wide & Chapter-scoped Quota Rules
        var tagIssues: [TagValidationIssue] = []
        var resolvedTagMap: [String: String] = [:]

        func validateRule(_ rule: StoryTemplateQuotaRule, scopeLabel: String) {
            if rule.requiredCount < 1 {
                ruleIssues.append(
                    QuotaRuleValidationIssue(
                        scopeLabel: scopeLabel,
                        message: "Quota rule must specify requiredCount >= 1 (found \(rule.requiredCount))."
                    )
                )
            }

            let charRef = rule.character?.trimmingCharacters(in: .whitespacesAndNewlines)
            let tagRef = rule.tag?.trimmingCharacters(in: .whitespacesAndNewlines)
            let hasChar = !(charRef ?? "").isEmpty
            let hasTag = !(tagRef ?? "").isEmpty

            if !hasChar && !hasTag {
                ruleIssues.append(
                    QuotaRuleValidationIssue(
                        scopeLabel: scopeLabel,
                        message: "Quota rule must define a character, a tag, or both."
                    )
                )
                return
            }

            if let charRef, !charRef.isEmpty {
                if resolveCharacterSlotKey(forReference: charRef, in: requiredSlots) == nil {
                    if requiredSlots.isEmpty {
                        ruleIssues.append(
                            QuotaRuleValidationIssue(
                                scopeLabel: scopeLabel,
                                message: "Quota references character '\(charRef)', but template has no 'requiredCharacters' declared."
                            )
                        )
                    } else {
                        ruleIssues.append(
                            QuotaRuleValidationIssue(
                                scopeLabel: scopeLabel,
                                message: "Quota references unknown template character '\(charRef)' not present in 'requiredCharacters'."
                            )
                        )
                    }
                }
            }

            if let tagRef, !tagRef.isEmpty {
                let lower = tagRef.lowercased()
                if let canonical = knownTagLookup[lower] {
                    resolvedTagMap[lower] = canonical
                } else {
                    let suggestions = closestTagSuggestions(for: tagRef, candidates: allKnownNames)
                    tagIssues.append(
                        TagValidationIssue(
                            scopeLabel: scopeLabel,
                            rawTagName: tagRef,
                            suggestions: suggestions
                        )
                    )
                }
            }
        }

        for rule in template.storyQuotas ?? [] {
            validateRule(rule, scopeLabel: "Story-Wide")
        }
        for section in template.sections.sorted(by: { $0.order < $1.order }) {
            for rule in section.quotas ?? [] {
                validateRule(rule, scopeLabel: section.name)
            }
        }

        return StoryTemplateValidationReport(
            templateId: template.id,
            templateName: template.template.name,
            characterResults: charResults,
            tagIssues: tagIssues,
            ruleIssues: ruleIssues,
            declaredNewCustomTags: declaredNewCustomTags,
            autoCharacterMapping: autoMapping,
            resolvedTagMap: resolvedTagMap
        )
    }

    public static func resolveCharacterSlotKey(
        forReference ref: String,
        in requiredCharacters: [StoryTemplateRequiredCharacter]
    ) -> String? {
        let trimmed = ref.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let byKey = requiredCharacters.first(where: { $0.key.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            return byKey.key.lowercased()
        }
        if let byName = requiredCharacters.first(where: {
            ($0.name ?? "").caseInsensitiveCompare(trimmed) == .orderedSame
        }) {
            return byName.key.lowercased()
        }
        if let bySpecies = requiredCharacters.first(where: {
            ($0.species ?? "").caseInsensitiveCompare(trimmed) == .orderedSame
        }) {
            return bySpecies.key.lowercased()
        }
        return nil
    }

    // MARK: - Character Matching Internals

    private struct CandidateInfo {
        let slotIndex: Int
        let slot: StoryTemplateRequiredCharacter
        let matchedViaName: Bool
        let candidates: [VaultCharacter]
    }

    private static func evaluateRequiredCharacters(
        slots: [StoryTemplateRequiredCharacter],
        characters: [VaultCharacter]
    ) -> (results: [CharacterSlotMatchResult], autoMapping: [String: String]) {
        guard !slots.isEmpty else {
            return ([], [:])
        }

        var candidateInfos: [CandidateInfo] = []
        candidateInfos.reserveCapacity(slots.count)

        for (idx, slot) in slots.enumerated() {
            let nameQuery = slot.name?.trimmingCharacters(in: .whitespacesAndNewlines)
            let speciesQuery = slot.species?.trimmingCharacters(in: .whitespacesAndNewlines)
            let effectiveNameQuery = (nameQuery?.isEmpty == false ? nameQuery : nil)
                ?? (speciesQuery?.isEmpty == false ? speciesQuery : nil)
                ?? slot.key
            let effectiveSpeciesQuery = (speciesQuery?.isEmpty == false ? speciesQuery : nil)
                ?? (nameQuery?.isEmpty == false ? nameQuery : nil)
                ?? slot.key

            let nameMatches: [VaultCharacter] = !effectiveNameQuery.isEmpty
                ? characters.filter {
                    $0.name.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(effectiveNameQuery) == .orderedSame
                }
                : []

            if !nameMatches.isEmpty {
                candidateInfos.append(
                    CandidateInfo(
                        slotIndex: idx,
                        slot: slot,
                        matchedViaName: true,
                        candidates: nameMatches
                    )
                )
            } else if !effectiveSpeciesQuery.isEmpty {
                let speciesMatches = characters.filter {
                    let cs = $0.species.trimmingCharacters(in: .whitespacesAndNewlines)
                    return !cs.isEmpty && cs.caseInsensitiveCompare(effectiveSpeciesQuery) == .orderedSame
                }
                candidateInfos.append(
                    CandidateInfo(
                        slotIndex: idx,
                        slot: slot,
                        matchedViaName: false,
                        candidates: speciesMatches
                    )
                )
            } else {
                candidateInfos.append(
                    CandidateInfo(
                        slotIndex: idx,
                        slot: slot,
                        matchedViaName: false,
                        candidates: []
                    )
                )
            }
        }

        // Slots with candidates participate in strict 1:1 distinct matching (Kuhn's bipartite matching)
        let nonMissingIndices = candidateInfos.indices.filter { !candidateInfos[$0].candidates.isEmpty }
        var assignedSlotToChar: [Int: VaultCharacter] = [:]
        var insufficientSlotIndices: Set<Int> = []

        if !nonMissingIndices.isEmpty {
            let maxMatch = maximumBipartiteMatching(candidateInfos: candidateInfos, activeSlotIndices: nonMissingIndices)
            if maxMatch.count < nonMissingIndices.count {
                // Identify slots that couldn't obtain a distinct character or share a contended scarce character
                var unmatchedSlots: [Int] = []
                for idx in nonMissingIndices where maxMatch[idx] == nil {
                    unmatchedSlots.append(idx)
                }
                // Include any slot whose candidates intersect with bottlenecked slots so user sees why
                let unmatchedCandidateIds = Set(
                    unmatchedSlots.flatMap { candidateInfos[$0].candidates.map(\.id) }
                )
                for idx in nonMissingIndices {
                    if maxMatch[idx] == nil || candidateInfos[idx].candidates.contains(where: { unmatchedCandidateIds.contains($0.id) }) {
                        insufficientSlotIndices.insert(idx)
                    }
                }
            } else {
                // Full 1:1 matching exists -> run iterative unit propagation to lock unique assignments
                var remainingPool: [Int: [VaultCharacter]] = [:]
                for idx in nonMissingIndices {
                    remainingPool[idx] = candidateInfos[idx].candidates
                }

                var progress = true
                while progress {
                    progress = false
                    for idx in nonMissingIndices where assignedSlotToChar[idx] == nil {
                        let pool = remainingPool[idx] ?? []
                        if pool.count == 1, let chosen = pool.first {
                            assignedSlotToChar[idx] = chosen
                            progress = true
                            for otherIdx in nonMissingIndices where assignedSlotToChar[otherIdx] == nil {
                                remainingPool[otherIdx]?.removeAll { $0.id == chosen.id }
                            }
                        }
                    }
                }
            }
        }

        var results: [CharacterSlotMatchResult] = []
        var autoMapping: [String: String] = [:]

        for info in candidateInfos {
            let idx = info.slotIndex
            if info.candidates.isEmpty {
                let targetDesc = info.slot.displayLabel
                results.append(
                    CharacterSlotMatchResult(
                        slotIndex: idx,
                        slot: info.slot,
                        matchKind: .missing,
                        matchedCharacter: nil,
                        candidates: [],
                        detail: "Missing character matching '\(targetDesc)' (by Name or Species). Create this character in Characters → Roster first."
                    )
                )
            } else if insufficientSlotIndices.contains(idx) {
                results.append(
                    CharacterSlotMatchResult(
                        slotIndex: idx,
                        slot: info.slot,
                        matchKind: .insufficientDistinct,
                        matchedCharacter: nil,
                        candidates: info.candidates,
                        detail: "Template needs a dedicated distinct character for '\(info.slot.displayLabel)', but candidate(s) (\(info.candidates.map(\.name).joined(separator: ", "))) are already claimed by another required role."
                    )
                )
            } else if let chosen = assignedSlotToChar[idx] {
                let kind: CharacterSlotMatchResult.MatchKind = info.matchedViaName ? .exactName : .exactSpecies
                let reason = info.matchedViaName
                    ? "Matched by Name → '\(chosen.name)'"
                    : "Matched by Species (\(chosen.species)) → '\(chosen.name)'"
                autoMapping[info.slot.key.lowercased()] = chosen.id
                results.append(
                    CharacterSlotMatchResult(
                        slotIndex: idx,
                        slot: info.slot,
                        matchKind: kind,
                        matchedCharacter: chosen,
                        candidates: info.candidates,
                        detail: reason
                    )
                )
            } else {
                // Exclude already uniquely claimed characters from candidate list shown to the user
                let claimedIds = Set(assignedSlotToChar.values.map(\.id))
                let availableCandidates = info.candidates.filter { !claimedIds.contains($0.id) }
                let names = availableCandidates.map(\.name).joined(separator: ", ")
                results.append(
                    CharacterSlotMatchResult(
                        slotIndex: idx,
                        slot: info.slot,
                        matchKind: .ambiguous,
                        matchedCharacter: nil,
                        candidates: availableCandidates.isEmpty ? info.candidates : availableCandidates,
                        detail: "Multiple characters match '\(info.slot.displayLabel)': \(names). Choose which character fills this role."
                    )
                )
            }
        }

        return (results, autoMapping)
    }

    private static func maximumBipartiteMatching(
        candidateInfos: [CandidateInfo],
        activeSlotIndices: [Int]
    ) -> [Int: String] {
        var charToSlot: [String: Int] = [:]

        func tryMatch(slotIdx: Int, visitedChars: inout Set<String>) -> Bool {
            for char in candidateInfos[slotIdx].candidates {
                if visitedChars.contains(char.id) { continue }
                visitedChars.insert(char.id)

                if let existingSlot = charToSlot[char.id] {
                    if tryMatch(slotIdx: existingSlot, visitedChars: &visitedChars) {
                        charToSlot[char.id] = slotIdx
                        return true
                    }
                } else {
                    charToSlot[char.id] = slotIdx
                    return true
                }
            }
            return false
        }

        for slotIdx in activeSlotIndices {
            var visited: Set<String> = []
            _ = tryMatch(slotIdx: slotIdx, visitedChars: &visited)
        }

        var slotToChar: [Int: String] = [:]
        for (charId, slotIdx) in charToSlot {
            slotToChar[slotIdx] = charId
        }
        return slotToChar
    }

    private static func closestTagSuggestions(for raw: String, candidates: [String]) -> [String] {
        let query = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return [] }

        let maxDist = max(3, query.count / 2 + 1)
        let scored: [(tag: String, rank: Int, dist: Int)] = candidates.compactMap { candidate in
            let lower = candidate.lowercased()
            let dist = levenshtein(query, lower)
            let isSubstring = lower.contains(query) || query.contains(lower)
            if isSubstring {
                return (candidate, 0, dist)
            } else if dist <= maxDist {
                return (candidate, 1, dist)
            }
            return nil
        }

        return scored
            .sorted {
                if $0.rank != $1.rank { return $0.rank < $1.rank }
                if $0.dist != $1.dist { return $0.dist < $1.dist }
                return $0.tag.localizedCaseInsensitiveCompare($1.tag) == .orderedAscending
            }
            .prefix(3)
            .map(\.tag)
    }

    private static func levenshtein(_ a: String, _ b: String) -> Int {
        let aChars = Array(a)
        let bChars = Array(b)
        if aChars.isEmpty { return bChars.count }
        if bChars.isEmpty { return aChars.count }

        var prev = Array(0...bChars.count)
        var curr = Array(repeating: 0, count: bChars.count + 1)

        for (i, ca) in aChars.enumerated() {
            curr[0] = i + 1
            for (j, cb) in bChars.enumerated() {
                let cost = ca == cb ? 0 : 1
                curr[j + 1] = min(
                    curr[j] + 1,
                    prev[j + 1] + 1,
                    prev[j] + cost
                )
            }
            prev = curr
        }
        return prev[bChars.count]
    }
}

// MARK: - Story Quota Evaluation Report Models (Strictly Placed Pages Only)

public struct StoryQuotaProgressItem: Identifiable, Sendable {
    public var id: String { quota.id }
    public let quota: StoryQuota
    public let ruleKind: StoryQuotaRuleKind
    public let character: VaultCharacter?
    public let tagCategoryId: String?
    public let chapter: StoryChapter?
    public let chapterNumber: Int?
    public let placedCount: Int
    public let requiredCount: Int
    public let matchedPages: [StoryPageEntry]
    public let unusedVaultCandidateIds: [String]

    public var remainingCount: Int {
        max(0, requiredCount - placedCount)
    }

    public var isMet: Bool {
        placedCount >= requiredCount
    }

    public var fulfilledCappedCount: Int {
        min(placedCount, requiredCount)
    }

    public var fulfillmentPercent: Double {
        guard requiredCount > 0 else { return 100.0 }
        return min(100.0, Double(placedCount) / Double(requiredCount) * 100.0)
    }

    public var titleText: String {
        switch ruleKind {
        case .tagOnly:
            return quota.tagName ?? "Tag"
        case .characterOnly:
            return character?.name ?? "Character"
        case .characterAndTag:
            let charName = character?.name ?? "Character"
            let tag = quota.tagName ?? "Tag"
            return "\(charName) + \(tag)"
        }
    }

    public var scopeLabel: String {
        if let chapter, let num = chapterNumber {
            return String(format: "Ch %02d · %@", num, chapter.title)
        }
        return "Story-Wide"
    }
}

public struct StoryQuotaChapterGroup: Identifiable, Sendable {
    public var id: String { chapter.id }
    public let chapter: StoryChapter
    public let chapterNumber: Int
    public let items: [StoryQuotaProgressItem]

    public var totalCount: Int { items.count }
    public var metCount: Int { items.filter(\.isMet).count }
    public var missingCount: Int { items.reduce(0) { $0 + $1.remainingCount } }
}

public struct StoryQuotaReport: Sendable {
    public let storyWideItems: [StoryQuotaProgressItem]
    public let chapterGroups: [StoryQuotaChapterGroup]
    public let allItems: [StoryQuotaProgressItem]
    public let placedPageCount: Int
    public let totalQuotas: Int
    public let metQuotas: Int
    public let missingQuotas: Int
    public let totalRequiredHits: Int
    public let totalFulfilledCappedHits: Int
    public let totalMissingHits: Int

    public var isEmpty: Bool { totalQuotas == 0 }

    public var overallPercent: Double {
        guard totalRequiredHits > 0 else { return 0.0 }
        return min(100.0, Double(totalFulfilledCappedHits) / Double(totalRequiredHits) * 100.0)
    }

    public func item(forId id: String?) -> StoryQuotaProgressItem? {
        guard let id else { return nil }
        return allItems.first { $0.id == id }
    }
}

public enum StoryQuotaEngine {

    public static func buildReport(
        chapters: [StoryChapter],
        beats: [StoryBeat],
        placements: [StoryPlacement],
        assets: [VaultAsset],
        characters: [VaultCharacter],
        quotas: [StoryQuota],
        tagCategoryMap: [String: String]
    ) -> StoryQuotaReport {
        let sortedChapters = chapters.sorted {
            if $0.sortOrder != $1.sortOrder { return $0.sortOrder < $1.sortOrder }
            return $0.createdAt < $1.createdAt
        }
        let assetsById = Dictionary(uniqueKeysWithValues: assets.map { ($0.id, $0) })
        let charsById = Dictionary(uniqueKeysWithValues: characters.map { ($0.id, $0) })
        let chapterById = Dictionary(uniqueKeysWithValues: sortedChapters.map { ($0.id, $0) })
        var chapterNumberById: [String: Int] = [:]
        for (idx, ch) in sortedChapters.enumerated() {
            chapterNumberById[ch.id] = idx + 1
        }

        // Strictly placed Story pages ONLY
        let orderedPages = PublishExportEngine.buildOrderedStoryPages(
            chapters: sortedChapters,
            beats: beats,
            placements: placements,
            assetsById: assetsById
        )
        let placedAssetIds = Set(orderedPages.map(\.asset.id))
        let unplacedAssets = assets.filter { !placedAssetIds.contains($0.id) }

        func assetMatchesQuota(_ asset: VaultAsset, quota: StoryQuota) -> Bool {
            if let charId = quota.characterId {
                if quota.leadOnly {
                    if asset.characterId != charId { return false }
                } else {
                    if !asset.containsCharacter(charId) { return false }
                }
            }
            if let tagName = quota.tagName, !tagName.isEmpty {
                if !asset.tags.contains(where: { $0.caseInsensitiveCompare(tagName) == .orderedSame }) {
                    return false
                }
            }
            return true
        }

        var items: [StoryQuotaProgressItem] = []
        items.reserveCapacity(quotas.count)

        for quota in quotas where quota.requiredCount > 0 {
            let scopedPages: [StoryPageEntry]
            if let chId = quota.chapterId {
                scopedPages = orderedPages.filter { $0.chapter.id == chId }
            } else {
                scopedPages = orderedPages
            }

            let matchedPages = scopedPages.filter { assetMatchesQuota($0.asset, quota: quota) }
            let unusedCandidateIds = unplacedAssets
                .filter { assetMatchesQuota($0, quota: quota) }
                .map(\.id)

            let resolvedCategory: String? = quota.tagName.flatMap { tag in
                TagTaxonomy.category(forTagName: tag)?.id ?? tagCategoryMap[tag.lowercased()]
            }

            let charObj = quota.characterId.flatMap { charsById[$0] }
            let chapterObj = quota.chapterId.flatMap { chapterById[$0] }
            let chapterNum = quota.chapterId.flatMap { chapterNumberById[$0] }

            items.append(
                StoryQuotaProgressItem(
                    quota: quota,
                    ruleKind: quota.ruleKind,
                    character: charObj,
                    tagCategoryId: resolvedCategory,
                    chapter: chapterObj,
                    chapterNumber: chapterNum,
                    placedCount: matchedPages.count,
                    requiredCount: quota.requiredCount,
                    matchedPages: matchedPages,
                    unusedVaultCandidateIds: unusedCandidateIds
                )
            )
        }

        func sortItems(_ list: [StoryQuotaProgressItem]) -> [StoryQuotaProgressItem] {
            list.sorted { a, b in
                if a.isMet != b.isMet { return !a.isMet }
                if a.remainingCount != b.remainingCount { return a.remainingCount > b.remainingCount }
                if a.ruleKind.rawValue != b.ruleKind.rawValue { return a.ruleKind.rawValue < b.ruleKind.rawValue }
                return a.titleText.localizedCaseInsensitiveCompare(b.titleText) == .orderedAscending
            }
        }

        let storyWideItems = sortItems(items.filter { $0.quota.chapterId == nil })
        var chapterGroups: [StoryQuotaChapterGroup] = []
        for (idx, ch) in sortedChapters.enumerated() {
            let chItems = sortItems(items.filter { $0.quota.chapterId == ch.id })
            if !chItems.isEmpty {
                chapterGroups.append(
                    StoryQuotaChapterGroup(
                        chapter: ch,
                        chapterNumber: idx + 1,
                        items: chItems
                    )
                )
            }
        }

        let allSorted = storyWideItems + chapterGroups.flatMap(\.items)
        let totalQuotas = allSorted.count
        let metQuotas = allSorted.filter(\.isMet).count
        let totalReqHits = allSorted.reduce(0) { $0 + $1.requiredCount }
        let totalCappedHits = allSorted.reduce(0) { $0 + $1.fulfilledCappedCount }
        let totalMissingHits = allSorted.reduce(0) { $0 + $1.remainingCount }

        return StoryQuotaReport(
            storyWideItems: storyWideItems,
            chapterGroups: chapterGroups,
            allItems: allSorted,
            placedPageCount: orderedPages.count,
            totalQuotas: totalQuotas,
            metQuotas: metQuotas,
            missingQuotas: totalQuotas - metQuotas,
            totalRequiredHits: totalReqHits,
            totalFulfilledCappedHits: totalCappedHits,
            totalMissingHits: totalMissingHits
        )
    }

    public static func renderMarkdownReport(projectName: String, report: StoryQuotaReport) -> String {
        var lines: [String] = []
        lines.append("# Story Quotas Report — \(projectName)")
        lines.append("")
        lines.append("> Note: Only pages actually placed inside Story chapters/beats count toward Story Quotas.")
        lines.append("")
        lines.append("- **Placed Story Pages:** \(report.placedPageCount)")
        lines.append("- **Quotas Met:** \(report.metQuotas) / \(report.totalQuotas)")
        lines.append("- **Fulfillment:** \(report.totalFulfilledCappedHits) / \(report.totalRequiredHits) hits (\(Int(report.overallPercent.rounded()))%)")
        lines.append("- **Missing Hits Remaining:** \(report.totalMissingHits)")
        lines.append("")

        func appendSection(title: String, items: [StoryQuotaProgressItem]) {
            guard !items.isEmpty else { return }
            lines.append("## \(title)")
            lines.append("")
            lines.append("| Rule | Type | Placed | Required | Remaining | Status |")
            lines.append("| :--- | :--- | :---: | :---: | :---: | :--- |")
            for item in items {
                let leadBadge = item.quota.leadOnly ? " (Lead)" : ""
                let status = item.isMet ? "MET ✓" : "NEED +\(item.remainingCount)"
                lines.append("| \(item.titleText)\(leadBadge) | \(item.ruleKind.badgeLabel) | \(item.placedCount) | \(item.requiredCount) | \(item.remainingCount) | \(status) |")
            }
            lines.append("")
        }

        appendSection(title: "Story-Wide Quotas", items: report.storyWideItems)
        for group in report.chapterGroups {
            appendSection(
                title: String(format: "Chapter %02d · %@", group.chapterNumber, group.chapter.title),
                items: group.items
            )
        }

        return lines.joined(separator: "\n")
    }
}
