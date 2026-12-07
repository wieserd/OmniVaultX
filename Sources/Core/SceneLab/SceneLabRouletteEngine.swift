import Foundation

// MARK: - Seeded PRNG (SplitMix64) for Reproducible Premises

public struct SLSeededRNG: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    public mutating func nextDouble() -> Double {
        Double(next() >> 11) / Double(1 << 53)
    }
}

// MARK: - Refinement Transformations (Premise Roulette Spec Section 10)

public enum SLPremiseRefinement: String, CaseIterable, Identifiable, Sendable {
    case remix
    case makeWeirder
    case makeMoreCoherent
    case increaseConflict
    case simplify
    case addTwist
    case changeGenre

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .remix: return "Remix"
        case .makeWeirder: return "Make It Weirder"
        case .makeMoreCoherent: return "Make More Coherent"
        case .increaseConflict: return "Increase Conflict"
        case .simplify: return "Simplify"
        case .addTwist: return "Add a Twist"
        case .changeGenre: return "Change Genre"
        }
    }
}

// MARK: - Engine 01: Premise Roulette Generator

public enum SLPremiseRouletteEngine {

    public static func generate(
        inputText: String = "",
        projectContext: SLProject? = nil,
        mode: SLPremiseMode = .randomEverything,
        outputType: SLPremiseOutputType = .shortParagraph,
        controls: SLPremiseControls = .normal,
        pools: [SLPoolItem] = SLBuiltInPools.all,
        recentPoolIds: Set<String> = [],
        recentTemplateIds: Set<String> = [],
        baseSeed: UInt64? = nil
    ) -> [SLPremiseRecord] {
        let rootSeed = baseSeed ?? UInt64.random(in: 1...UInt64.max)
        let activePools = eligiblePools(from: pools, controls: controls)
        let count = max(1, min(10, controls.resultsCount))
        let cleanedInput = inputText.trimmingCharacters(in: .whitespacesAndNewlines)

        var records: [SLPremiseRecord] = []
        var usedHashes: Set<String> = []
        var runningRecentIds = recentPoolIds
        var runningTemplates = recentTemplateIds

        for idx in 0..<count {
            let itemSeed = rootSeed ^ (UInt64(idx + 1) &* 0x9E3779B97F4A7C15)
            var rng = SLSeededRNG(seed: itemSeed)

            let effectiveOutput = resolvedOutputType(
                requested: outputType,
                mode: mode,
                index: idx,
                recentTemplateIds: runningTemplates
            )
            let templateId = "tpl::\(effectiveOutput.rawValue)::\(idx % 3)"

            var pickedIds: [String] = []

            let charPick = pickSlot(
                categories: characterCategories(for: mode, controls: controls),
                pools: activePools,
                keywordHint: cleanedInput,
                filterText: controls.characterTypeFilter,
                recentIds: runningRecentIds,
                controls: controls,
                rng: &rng
            )
            if let id = charPick.poolId { pickedIds.append(id) }

            let locPick = pickSlot(
                categories: locationCategories(controls: controls),
                pools: activePools,
                keywordHint: cleanedInput,
                filterText: "",
                recentIds: runningRecentIds,
                controls: controls,
                rng: &rng
            )
            if let id = locPick.poolId { pickedIds.append(id) }

            let goalPick = pickSlot(
                categories: [.goalMotivation, .activity],
                pools: activePools,
                keywordHint: cleanedInput,
                filterText: "",
                recentIds: runningRecentIds,
                controls: controls,
                rng: &rng
            )
            if let id = goalPick.poolId { pickedIds.append(id) }

            let conflictPick = pickSlot(
                categories: [.conflictAntagonist, .obstacle, .conditionConstraint],
                pools: activePools,
                keywordHint: cleanedInput,
                filterText: "",
                recentIds: runningRecentIds,
                controls: controls,
                rng: &rng
            )
            if let id = conflictPick.poolId { pickedIds.append(id) }

            let mechPick = pickSlot(
                categories: mechanismCategories(controls: controls),
                pools: activePools,
                keywordHint: cleanedInput,
                filterText: "",
                recentIds: runningRecentIds,
                controls: controls,
                rng: &rng
            )
            if let id = mechPick.poolId { pickedIds.append(id) }

            let twistPick = pickSlot(
                categories: [.twistRevelation, .discovery, .themeMotif],
                pools: activePools,
                keywordHint: cleanedInput,
                filterText: "",
                recentIds: runningRecentIds,
                controls: controls,
                rng: &rng
            )
            if let id = twistPick.poolId { pickedIds.append(id) }

            let genrePick = pickGenreText(
                pools: activePools,
                selectedGenres: controls.selectedGenres,
                mode: mode,
                recentIds: runningRecentIds,
                controls: controls,
                rng: &rng
            )
            if let id = genrePick.poolId { pickedIds.append(id) }

            let tonePick = pickToneText(
                pools: activePools,
                mode: mode,
                controls: controls,
                recentIds: runningRecentIds,
                rng: &rng
            )
            if let id = tonePick.poolId { pickedIds.append(id) }

            var record = SLPremiseRecord(
                projectId: projectContext?.id,
                mode: mode,
                outputType: effectiveOutput,
                seed: itemSeed,
                premiseText: "",
                characterSlot: applyKeywordAccent(charPick.text, input: cleanedInput, slot: .character, rng: &rng),
                locationSlot: locPick.text,
                goalSlot: goalPick.text,
                conflictSlot: conflictPick.text,
                mechanismSlot: mechPick.text,
                twistSlot: twistPick.text,
                genreSlot: genrePick.text,
                toneSlot: tonePick.text,
                lockedSlots: [],
                componentPoolIds: pickedIds,
                templateId: templateId,
                tags: deriveTags(mode: mode, genre: genrePick.text, controls: controls)
            )
            record.premiseText = renderPremiseText(record: record, inputHint: cleanedInput, length: controls.length, variant: idx)

            let sig = SLTextSimilarity.normalize(record.premiseText)
            if !usedHashes.contains(sig) {
                usedHashes.insert(sig)
                records.append(record)
                runningRecentIds.formUnion(pickedIds)
                runningTemplates.insert(templateId)
            } else {
                // Retry one shift variant to maximize uniqueness
                let backup = reroll(record: record, onlySlot: .conflict, controls: controls, pools: activePools, recentPoolIds: runningRecentIds, seed: itemSeed ^ 0xA5A5A5A5)
                records.append(backup)
            }
        }

        return records
    }

    public static func reroll(
        record: SLPremiseRecord,
        onlySlot: SLPremiseSlot?,
        controls: SLPremiseControls,
        pools: [SLPoolItem],
        recentPoolIds: Set<String> = [],
        seed: UInt64 = UInt64.random(in: 1...UInt64.max)
    ) -> SLPremiseRecord {
        let activePools = eligiblePools(from: pools, controls: controls)
        var rng = SLSeededRNG(seed: seed)
        var updated = record
        updated.seed = seed

        let slotsToRoll: [SLPremiseSlot]
        if let onlySlot {
            guard !updated.isLocked(onlySlot) else { return updated }
            slotsToRoll = [onlySlot]
        } else {
            slotsToRoll = SLPremiseSlot.allCases.filter { !updated.isLocked($0) }
        }

        for slot in slotsToRoll {
            let newVal = rollValue(
                for: slot,
                mode: updated.mode,
                controls: controls,
                activePools: activePools,
                recentIds: recentPoolIds,
                avoiding: updated.value(for: slot),
                rng: &rng
            )
            updated.setValue(newVal.text, for: slot)
            if let pid = newVal.poolId, !updated.componentPoolIds.contains(pid) {
                updated.componentPoolIds.append(pid)
            }
        }

        updated.premiseText = renderPremiseText(
            record: updated,
            inputHint: "",
            length: controls.length,
            variant: Int(seed % 3)
        )
        return updated
    }

    public static func refine(
        record: SLPremiseRecord,
        refinement: SLPremiseRefinement,
        controls: SLPremiseControls,
        pools: [SLPoolItem],
        seed: UInt64 = UInt64.random(in: 1...UInt64.max)
    ) -> SLPremiseRecord {
        var nextControls = controls
        let activePools = eligiblePools(from: pools, controls: controls)
        var rng = SLSeededRNG(seed: seed)
        var updated = record
        updated.seed = seed

        switch refinement {
        case .remix:
            return reroll(record: record, onlySlot: nil, controls: controls, pools: pools, seed: seed)

        case .makeWeirder:
            nextControls.absurdity = min(1.0, controls.absurdity + 0.35)
            nextControls.novelty = min(1.0, controls.novelty + 0.3)
            if !updated.isLocked(.mechanism) {
                updated.mechanismSlot = rollValue(for: .mechanism, mode: .absurdity, controls: nextControls, activePools: activePools, recentIds: [], avoiding: updated.mechanismSlot, rng: &rng).text
            }
            if !updated.isLocked(.twist) {
                updated.twistSlot = rollValue(for: .twist, mode: .absurdity, controls: nextControls, activePools: activePools, recentIds: [], avoiding: updated.twistSlot, rng: &rng).text
            }
            updated.toneSlot = updated.isLocked(.tone) ? updated.toneSlot : "Surreal & Uncanny"

        case .makeMoreCoherent:
            nextControls.coherence = 0.95
            nextControls.absurdity = 0.15
            if !updated.isLocked(.tone) {
                updated.toneSlot = "Grounded & Causal"
            }
            if !updated.isLocked(.goal) {
                updated.goalSlot = rollValue(for: .goal, mode: .logicalContinuationOrGoal, controls: nextControls, activePools: activePools, recentIds: [], avoiding: updated.goalSlot, rng: &rng).text
            }

        case .increaseConflict:
            nextControls.conflict = 1.0
            if !updated.isLocked(.conflict) {
                updated.conflictSlot = rollValue(for: .conflict, mode: .conflictFirst, controls: nextControls, activePools: activePools, recentIds: [], avoiding: updated.conflictSlot, rng: &rng).text
            }

        case .simplify:
            updated.outputType = .oneLine
            return SLPremiseRecord(
                id: updated.id,
                projectId: updated.projectId,
                mode: updated.mode,
                outputType: .oneLine,
                seed: seed,
                premiseText: renderPremiseText(record: updated, inputHint: "", length: .short, variant: 0),
                characterSlot: updated.characterSlot,
                locationSlot: updated.locationSlot,
                goalSlot: updated.goalSlot,
                conflictSlot: updated.conflictSlot,
                mechanismSlot: updated.mechanismSlot,
                twistSlot: updated.twistSlot,
                genreSlot: updated.genreSlot,
                toneSlot: updated.toneSlot,
                lockedSlots: updated.lockedSlots,
                componentPoolIds: updated.componentPoolIds,
                templateId: "tpl::simplify",
                tags: updated.tags,
                isFavorite: updated.isFavorite,
                isSaved: updated.isSaved,
                isRejected: updated.isRejected,
                createdAt: updated.createdAt
            )

        case .addTwist:
            if !updated.isLocked(.twist) {
                updated.twistSlot = rollValue(for: .twist, mode: updated.mode, controls: nextControls, activePools: activePools, recentIds: [], avoiding: updated.twistSlot, rng: &rng).text
            }

        case .changeGenre:
            if !updated.isLocked(.genre) {
                updated.genreSlot = rollValue(for: .genre, mode: .genreCollision, controls: nextControls, activePools: activePools, recentIds: [], avoiding: updated.genreSlot, rng: &rng).text
            }
        }

        updated.premiseText = renderPremiseText(
            record: updated,
            inputHint: "",
            length: refinement == .makeWeirder ? .long : controls.length,
            variant: Int(seed % 3)
        )
        return updated
    }

    // MARK: - Markdown / Plain Text Render

    public static func renderPremiseMarkdown(_ record: SLPremiseRecord) -> String {
        """
        # Premise (\(record.outputType.displayName))
        - **Mode:** \(record.mode.displayName)
        - **Genre:** \(record.genreSlot)
        - **Tone:** \(record.toneSlot)
        - **Seed:** \(record.seed)

        \(record.premiseText)

        ## Components
        - **Character:** \(record.characterSlot)
        - **Location:** \(record.locationSlot)
        - **Goal:** \(record.goalSlot)
        - **Conflict:** \(record.conflictSlot)
        - **Mechanism / Key Detail:** \(record.mechanismSlot)
        - **Twist:** \(record.twistSlot)
        """
    }

    public static func renderPremisePlainText(_ record: SLPremiseRecord) -> String {
        renderPremiseMarkdown(record)
            .replacingOccurrences(of: "## ", with: "")
            .replacingOccurrences(of: "# ", with: "")
            .replacingOccurrences(of: "**", with: "")
    }

    // MARK: - Slot Picking Helpers

    private static func eligiblePools(from pools: [SLPoolItem], controls: SLPremiseControls) -> [SLPoolItem] {
        pools.filter { item in
            if item.isExcluded { return false }
            if item.isAdultThemed && !controls.adultThemesEnabled { return false }
            if !controls.includeFactoryPack && item.category.groupName == "Factory Setting Pack" {
                return false
            }
            return true
        }
    }

    private static func characterCategories(for mode: SLPremiseMode, controls: SLPremiseControls) -> [SLPoolCategory] {
        if mode == .relationshipFirst || controls.romance >= 0.65 {
            return [.relationship, .characterArchetype, .occupationRole, .speciesDescriptor]
        }
        return [.characterArchetype, .occupationRole, .speciesDescriptor]
    }

    private static func locationCategories(controls: SLPremiseControls) -> [SLPoolCategory] {
        controls.includeFactoryPack
            ? [.factoryLocation, .locationEnvironment]
            : [.locationEnvironment]
    }

    private static func mechanismCategories(controls: SLPremiseControls) -> [SLPoolCategory] {
        controls.includeFactoryPack
            ? [.mechanismSystem, .cableTentacleMechanism, .tubePumpSystem, .breedingIncubation, .objectTool, .themeMotif]
            : [.mechanismSystem, .objectTool, .themeMotif]
    }

    private static func rollValue(
        for slot: SLPremiseSlot,
        mode: SLPremiseMode,
        controls: SLPremiseControls,
        activePools: [SLPoolItem],
        recentIds: Set<String>,
        avoiding currentValue: String,
        rng: inout SLSeededRNG
    ) -> (text: String, poolId: String?) {
        let filtered = activePools.filter { SLTextSimilarity.normalize($0.text) != SLTextSimilarity.normalize(currentValue) }
        switch slot {
        case .character:
            return pickSlot(categories: characterCategories(for: mode, controls: controls), pools: filtered.isEmpty ? activePools : filtered, keywordHint: "", filterText: controls.characterTypeFilter, recentIds: recentIds, controls: controls, rng: &rng)
        case .location:
            return pickSlot(categories: locationCategories(controls: controls), pools: filtered.isEmpty ? activePools : filtered, keywordHint: "", filterText: "", recentIds: recentIds, controls: controls, rng: &rng)
        case .goal:
            return pickSlot(categories: [.goalMotivation, .activity], pools: filtered.isEmpty ? activePools : filtered, keywordHint: "", filterText: "", recentIds: recentIds, controls: controls, rng: &rng)
        case .conflict:
            return pickSlot(categories: [.conflictAntagonist, .obstacle, .conditionConstraint], pools: filtered.isEmpty ? activePools : filtered, keywordHint: "", filterText: "", recentIds: recentIds, controls: controls, rng: &rng)
        case .mechanism:
            return pickSlot(categories: mechanismCategories(controls: controls), pools: filtered.isEmpty ? activePools : filtered, keywordHint: "", filterText: "", recentIds: recentIds, controls: controls, rng: &rng)
        case .twist:
            return pickSlot(categories: [.twistRevelation, .discovery, .themeMotif], pools: filtered.isEmpty ? activePools : filtered, keywordHint: "", filterText: "", recentIds: recentIds, controls: controls, rng: &rng)
        case .genre:
            return pickGenreText(pools: filtered.isEmpty ? activePools : filtered, selectedGenres: controls.selectedGenres, mode: mode, recentIds: recentIds, controls: controls, rng: &rng)
        case .tone:
            return pickToneText(pools: filtered.isEmpty ? activePools : filtered, mode: mode, controls: controls, recentIds: recentIds, rng: &rng)
        }
    }

    private static func pickSlot(
        categories: [SLPoolCategory],
        pools: [SLPoolItem],
        keywordHint: String,
        filterText: String,
        recentIds: Set<String>,
        controls: SLPremiseControls,
        rng: inout SLSeededRNG
    ) -> (text: String, poolId: String?) {
        var candidates = pools.filter { categories.contains($0.category) }
        let cleanFilter = filterText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !cleanFilter.isEmpty {
            let narrowed = candidates.filter { "\($0.text) \($0.tags.joined(separator: " "))".lowercased().contains(cleanFilter) }
            if !narrowed.isEmpty { candidates = narrowed }
        }
        guard !candidates.isEmpty else { return ("An unexpected outsider", nil) }

        let inputTokens = SLTextSimilarity.tokens(keywordHint)
        let weighted: [(SLPoolItem, Double)] = candidates.map { item in
            var w = max(0.1, item.weight)
            if item.isFavorite { w *= 1.6 }
            if recentIds.contains(item.id) { w *= 0.2 } // anti-repetition penalty
            if item.isAdultThemed && controls.adultThemesEnabled { w *= 1.35 }
            if !inputTokens.isEmpty && !inputTokens.intersection(SLTextSimilarity.tokens(item.text)).isEmpty {
                w *= 2.2
            }
            w *= (1.0 - controls.randomness * 0.45) + controls.randomness * 0.65
            return (item, w)
        }

        let totalWeight = weighted.reduce(0.0) { $0 + $1.1 }
        var ticket = rng.nextDouble() * max(0.001, totalWeight)
        for (item, w) in weighted {
            ticket -= w
            if ticket <= 0 {
                return (item.text, item.id)
            }
        }
        let last = candidates[candidates.count - 1]
        return (last.text, last.id)
    }

    private static func pickGenreText(
        pools: [SLPoolItem],
        selectedGenres: [String],
        mode: SLPremiseMode,
        recentIds: Set<String>,
        controls: SLPremiseControls,
        rng: inout SLSeededRNG
    ) -> (text: String, poolId: String?) {
        if !selectedGenres.isEmpty {
            let idx = Int(rng.next() % UInt64(selectedGenres.count))
            return (selectedGenres[idx], nil)
        }
        let first = pickSlot(categories: [.genreConvention], pools: pools, keywordHint: "", filterText: "", recentIds: recentIds, controls: controls, rng: &rng)
        if mode == .genreCollision {
            let second = pickSlot(categories: [.genreConvention], pools: pools.filter { $0.text != first.text }, keywordHint: "", filterText: "", recentIds: recentIds, controls: controls, rng: &rng)
            return ("\(first.text) × \(second.text)", first.poolId)
        }
        return first
    }

    private static func pickToneText(
        pools: [SLPoolItem],
        mode: SLPremiseMode,
        controls: SLPremiseControls,
        recentIds: Set<String>,
        rng: inout SLSeededRNG
    ) -> (text: String, poolId: String?) {
        if mode == .dark || controls.darkness >= 0.8 {
            return ("Bleak & High-Stakes", nil)
        }
        if mode == .absurdity || controls.absurdity >= 0.8 {
            return ("Surreal & Off-Kilter", nil)
        }
        if mode == .romance || controls.romance >= 0.8 {
            return ("Charged & Intimate", nil)
        }
        return pickSlot(categories: [.toneDescriptor], pools: pools, keywordHint: "", filterText: "", recentIds: recentIds, controls: controls, rng: &rng)
    }

    private static func resolvedOutputType(
        requested: SLPremiseOutputType,
        mode: SLPremiseMode,
        index: Int,
        recentTemplateIds: Set<String>
    ) -> SLPremiseOutputType {
        if mode == .genreCollision { return .genreCollision }
        if index > 0 && recentTemplateIds.count > 2 && index % 3 == 2 && requested == .shortParagraph {
            return .contradictionPremise
        }
        return requested
    }

    private static func applyKeywordAccent(
        _ picked: String,
        input: String,
        slot: SLPremiseSlot,
        rng: inout SLSeededRNG
    ) -> String {
        guard !input.isEmpty, slot == .character else { return picked }
        let words = input.split(separator: " ").map(String.init)
        if words.count <= 4 && Int(rng.next() % 3) == 0 {
            return "\(picked) (\(input))"
        }
        return picked
    }

    private static func deriveTags(mode: SLPremiseMode, genre: String, controls: SLPremiseControls) -> [String] {
        var result = [mode.displayName.lowercased(), genre.lowercased()]
        if controls.adultThemesEnabled { result.append("adult-themes") }
        return result.filter { !$0.isEmpty }
    }

    private static func renderPremiseText(
        record: SLPremiseRecord,
        inputHint: String,
        length: SLOutputLength,
        variant: Int
    ) -> String {
        let c = record.characterSlot
        let l = record.locationSlot
        let g = record.goalSlot
        let cf = record.conflictSlot
        let m = record.mechanismSlot
        let tw = record.twistSlot
        let hintSuffix = inputHint.isEmpty ? "" : " Seeded by: '\(inputHint)'."

        switch record.outputType {
        case .oneLine:
            return "In \(l), \(c) tries to \(g.lowercased()), until \(m.lowercased()) and \(cf.lowercased()) block the way."

        case .characterConcept:
            return "\(c) operates near \(l), driven to \(g.lowercased()), while secretly entangled with \(m.lowercased()) — complicated when \(tw.lowercased())."

        case .situationFragment:
            return "Routine breaks inside \(l) around \(m.lowercased()): \(c) must respond before \(cf.lowercased()) escalates."

        case .conflictFragment:
            return "\(c) needs to \(g.lowercased()) in \(l), but \(cf.lowercased()) forces direct reliance on \(m.lowercased())."

        case .discovery:
            return "Deep inside \(l), \(c) uncovers \(m.lowercased()) and learns that \(tw.lowercased())."

        case .worldConcept:
            return "A \(record.genreSlot.lowercased()) setting anchored by \(l), governed through \(m.lowercased()), where survival turns on \(cf.lowercased())."

        case .objectMechanismConcept:
            return "\(m) inside \(l) drives the sector's balance — \(c) wants to \(g.lowercased()), unaware that \(tw.lowercased())."

        case .relationshipPremise:
            return "Between \(c) inside \(l), shifting leverage around \(m.lowercased()) collides with \(cf.lowercased())."

        case .contradictionPremise:
            return "Although \(c) enters \(l) to \(g.lowercased()), \(tw.lowercased()) — turning \(m.lowercased()) into both threat and lifeline."

        case .genreCollision:
            return "[\(record.genreSlot)] \(c) navigates \(l) to \(g.lowercased()) amidst \(m.lowercased()), while \(cf.lowercased()) forces an unexpected turn."

        case .goalObstacleSetup:
            return "Goal: \(g) inside \(l). Key obstacle: \(cf). Complicating factor: \(m)."

        case .shortParagraph:
            if length == .short || variant == 1 {
                return "Inside \(l), \(c) attempts to \(g.lowercased()) while \(m.lowercased()) governs the floor. Complications erupt when \(cf.lowercased()).\(hintSuffix)"
            }
            if length == .long {
                return "Inside \(l) (\(record.genreSlot) · \(record.toneSlot)), \(c) enters with one clear objective: \(g.lowercased()). Almost immediately, \(m.lowercased()) alters the terms of the room, and \(cf.lowercased()). Worst of all, \(tw.lowercased()).\(hintSuffix)"
            }
            return "Inside \(l), \(c) sets out to \(g.lowercased()) amidst \(m.lowercased()). Progress stalls when \(cf.lowercased()), and deeper inspection hints that \(tw.lowercased()).\(hintSuffix)"
        }
    }
}

private extension SLPremiseMode {
    static var logicalContinuationOrGoal: SLPremiseMode { .goalFirst }
}
