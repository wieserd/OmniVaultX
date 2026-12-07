import Foundation

// MARK: - Story Generation Protocol

public protocol StoryGenerationEngine: Sendable {
    var engineName: String { get }
    func generate(request: SLGenerationRequest) async throws -> SLGenerationResult
}

// MARK: - Text Utilities

public enum SLTextSimilarity {
    public static func normalize(_ text: String) -> String {
        let lower = text.lowercased()
        let allowed = lower.unicodeScalars.map { scalar -> Character in
            CharacterSet.alphanumerics.contains(scalar) ? Character(scalar) : " "
        }
        return String(allowed)
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    public static func tokens(_ text: String) -> Set<String> {
        let stopWords: Set<String> = [
            "the", "and", "that", "this", "with", "from", "into", "onto", "for",
            "are", "was", "were", "has", "have", "had", "not", "but", "what",
            "when", "where", "who", "why", "how", "can", "could", "would", "should",
            "its", "their", "them", "they", "his", "her", "she", "him"
        ]
        return Set(
            normalize(text)
                .split(separator: " ")
                .map(String.init)
                .filter { $0.count >= 2 && !stopWords.contains($0) }
        )
    }

    public static func jaccard(_ lhs: String, _ rhs: String) -> Double {
        let a = tokens(lhs)
        let b = tokens(rhs)
        guard !a.isEmpty || !b.isEmpty else { return 0 }
        let intersection = a.intersection(b).count
        let union = a.union(b).count
        guard union > 0 else { return 0 }
        return Double(intersection) / Double(union)
    }
}

// MARK: - Free-Form Input Analyzer

public enum SLInputAnalyzer {

    public static func analyze(
        rawText: String,
        projectId: String,
        existingElements: [SLStoryElement]
    ) -> SLInputAnalysisResult {
        let fragments = splitFragments(rawText)
        var existingNorms = Set(existingElements.map { SLTextSimilarity.normalize($0.name) })
        var extracted: [SLStoryElement] = []

        for fragment in fragments {
            let cleanTitle = cleanFragmentTitle(fragment)
            guard cleanTitle.count >= 2 else { continue }
            let norm = SLTextSimilarity.normalize(cleanTitle)
            guard !norm.isEmpty, !existingNorms.contains(norm) else { continue }
            existingNorms.insert(norm)

            let inferredType = classifyFragment(fragment)
            let element = SLStoryElement(
                projectId: projectId,
                name: cleanTitle,
                type: inferredType,
                description: fragment == cleanTitle ? "" : fragment,
                tags: extractTags(from: fragment, type: inferredType),
                source: .originalInput,
                status: .accepted,
                isInOutline: inferredType == .event || inferredType == .scene
            )
            extracted.append(element)
        }

        let allKnown = existingElements + extracted
        let relationships = inferStarterRelationships(
            projectId: projectId,
            newlyExtracted: extracted,
            allKnown: allKnown
        )

        var ambiguities: [String] = []
        var missingInfo: [String] = []

        if allKnown.contains(where: { $0.name.lowercased().contains("protagonist") || $0.name.lowercased().contains("someone") }) {
            ambiguities.append("Unnamed lead figure detected ('protagonist' / 'someone') — optional to name or keep anonymous.")
        }
        if !allKnown.contains(where: { $0.type == .goal }) {
            missingInfo.append("No explicit Goal extracted yet — consider running Discovery or Logical Continuation.")
        }
        if !allKnown.contains(where: { $0.type == .conflict }) {
            missingInfo.append("No explicit Conflict extracted yet — try Conflict mode on a character or mechanism.")
        }
        if !allKnown.contains(where: { $0.type == .setting || $0.type == .location }) {
            missingInfo.append("No Location or Setting extracted yet — Environmental Reaction can ground the scene.")
        }

        return SLInputAnalysisResult(
            extractedElements: extracted,
            inferredRelationships: relationships,
            ambiguities: ambiguities,
            missingInfoNotes: missingInfo
        )
    }

    private static func splitFragments(_ rawText: String) -> [String] {
        var chunks: [String] = []
        let lines = rawText.components(separatedBy: .newlines)
        for line in lines {
            var trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            for bulletPrefix in ["- ", "* ", "• ", "– ", "— "] {
                if trimmed.hasPrefix(bulletPrefix) {
                    trimmed = String(trimmed.dropFirst(bulletPrefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
            guard !trimmed.isEmpty else { continue }
            let sentences = trimmed.components(separatedBy: CharacterSet(charactersIn: ".!?;"))
            for sentence in sentences {
                let piece = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
                if !piece.isEmpty {
                    chunks.append(piece)
                }
            }
        }
        return chunks
    }

    private static func cleanFragmentTitle(_ fragment: String) -> String {
        let trimmed = fragment.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters))
        if trimmed.count <= 84 { return trimmed }
        return String(trimmed.prefix(81)).trimmingCharacters(in: .whitespaces) + "..."
    }

    public static func classifyFragment(_ text: String) -> SLElementType {
        let lower = text.lowercased()

        let motifKeywords = ["motif", "resembling", "symbol", "echo", "cable", "cables", "tubing", "tubes", "pattern", "recur"]
        if motifKeywords.contains(where: { lower.contains($0) }) && !lower.contains("machine") {
            return .motif
        }
        let mechanismKeywords = ["machine", "machinery", "engine", "system", "device", "apparatus", "reactor", "mechanism", "console", "generator", "breeding machine"]
        if mechanismKeywords.contains(where: { lower.contains($0) }) {
            return .mechanism
        }
        let locationKeywords = ["room", "chamber", "hall", "corridor", "stand", "lake", "forest", "diner", "vault", "station", "wing", "floor", "basement", "alley", "bridge"]
        if locationKeywords.contains(where: { lower.contains($0) }) {
            return .location
        }
        let settingKeywords = ["factory", "world", "city", "kingdom", "planet", "facility", "society", "era", "empire", "futuristic"]
        if settingKeywords.contains(where: { lower.contains($0) }) {
            return .setting
        }
        let eventKeywords = ["gets ", "pulled", "arrives", "enters", "discovers", "happens", "triggers", "breaks", "finds", "opens", "starts", "begins", "confronts"]
        if eventKeywords.contains(where: { lower.contains($0) }) {
            return .event
        }
        let characterKeywords = ["character", "characters", "protagonist", "antagonist", "hero", "owner", "operator", "guard", "worker", "dragon", "swine", "creature", "doctor", "captain"]
        if characterKeywords.contains(where: { lower.contains($0) }) {
            return .character
        }
        let goalKeywords = ["wants", "seeks", "trying to", "goal", "escape", "objective", "needs to"]
        if goalKeywords.contains(where: { lower.contains($0) }) {
            return .goal
        }
        let conflictKeywords = ["conflict", "blocks", "out of", "obstacle", "threat", "malfunction", "refuses", "prevents", "against", "danger"]
        if conflictKeywords.contains(where: { lower.contains($0) }) {
            return .conflict
        }
        if lower.contains("tub") || lower.contains("pipe") || lower.contains("wire") {
            return .motif
        }
        return .concept
    }

    private static func extractTags(from fragment: String, type: SLElementType) -> [String] {
        var tags: [String] = [type.displayName.lowercased()]
        let interestingTokens = SLTextSimilarity.tokens(fragment).filter { $0.count >= 4 }.sorted()
        for tok in interestingTokens.prefix(3) where !tags.contains(tok) {
            tags.append(tok)
        }
        return tags
    }

    private static func inferStarterRelationships(
        projectId: String,
        newlyExtracted: [SLStoryElement],
        allKnown: [SLStoryElement]
    ) -> [SLRelationship] {
        guard !newlyExtracted.isEmpty else { return [] }
        var rels: [SLRelationship] = []
        let settings = allKnown.filter { $0.type == .setting }
        let mechanisms = allKnown.filter { $0.type == .mechanism }

        if let primarySetting = settings.first {
            for el in newlyExtracted where el.id != primarySetting.id && [.location, .mechanism, .character, .event].contains(el.type) {
                rels.append(
                    SLRelationship(
                        projectId: projectId,
                        sourceElementId: el.id,
                        targetElementId: primarySetting.id,
                        type: .locatedIn,
                        note: "Inferred from initial input"
                    )
                )
            }
        }

        if let primaryMechanism = mechanisms.first {
            for motif in newlyExtracted where motif.type == .motif {
                rels.append(
                    SLRelationship(
                        projectId: projectId,
                        sourceElementId: primaryMechanism.id,
                        targetElementId: motif.id,
                        type: .uses,
                        note: "Structural motif link"
                    )
                )
            }
        }

        let newEvents = newlyExtracted.filter { $0.type == .event || $0.type == .scene }
        if newEvents.count > 1 {
            for idx in 1..<newEvents.count {
                rels.append(
                    SLRelationship(
                        projectId: projectId,
                        sourceElementId: newEvents[idx].id,
                        targetElementId: newEvents[idx - 1].id,
                        type: .follows,
                        note: "Sequential input order"
                    )
                )
            }
        }
        return rels
    }
}

// MARK: - Rule-Based Generation Engine

public struct RuleBasedGenerationEngine: StoryGenerationEngine {
    public let engineName = "RuleBasedEngine"

    public init() {}

    public func generate(request: SLGenerationRequest) async throws -> SLGenerationResult {
        let anchorName = request.targetElement?.name ?? request.project.title
        let anchorType = request.targetElement?.type ?? .concept

        let activeOthers = request.allElements.filter {
            $0.status != .rejected && $0.id != request.targetElement?.id
        }
        let character = activeOthers.first(where: { $0.type == .character })?.name ?? "the protagonist"
        let location = activeOthers.first(where: { $0.type == .location })?.name
            ?? activeOthers.first(where: { $0.type == .setting })?.name
            ?? "the next area"
        let mechanism = activeOthers.first(where: { $0.type == .mechanism })?.name ?? "the core system"
        let motif = activeOthers.first(where: { $0.type == .motif })?.name ?? "the recurring detail"
        let goal = activeOthers.first(where: { $0.type == .goal })?.name ?? "their immediate objective"
        let conflict = activeOthers.first(where: { $0.type == .conflict })?.name ?? "an unexpected barrier"

        var raw: [(String, String, SLElementType, SLRelationshipType, SLGenerationCategory, Double, Double, Double)] = []

        switch request.mode {
        case .logicalContinuation:
            raw = [
                ("Inspect how \(anchorName) affects \(character)", "Trace the immediate practical action \(character) takes right after encountering \(anchorName).", .event, .follows, .transition, 0.90, 0.90, 0.45),
                ("Move from \(anchorName) toward \(location)", "Establish the physical corridor, access route, or trigger connecting \(anchorName) to \(location).", .scene, .follows, .transition, 0.86, 0.88, 0.50),
                ("Use \(anchorName) to advance \(goal)", "Show what concrete leverage or problem \(anchorName) creates for \(goal).", .event, .enables, .causal, 0.85, 0.84, 0.55),
                ("Uncover who relies on \(anchorName)", "Identify the operator, gatekeeper, or dependent party tied to \(anchorName).", .character, .requires, .motivational, 0.78, 0.82, 0.62),
                ("Test a safeguard around \(anchorName)", "A routine check reveals whether \(anchorName) is stable or strained.", .event, .causes, .causal, 0.74, 0.80, 0.58)
            ]

        case .causalExpansion:
            raw = [
                ("Precondition: why \(anchorName) exists here", "Clarify what resource, labor, or crisis made \(anchorName) necessary.", .condition, .requires, .causal, 0.92, 0.92, 0.48),
                ("Trigger event behind \(anchorName)", "Identify the recent failure, command, or shift that activated \(anchorName).", .event, .causes, .causal, 0.88, 0.89, 0.52),
                ("Motivation driving \(character) toward \(anchorName)", "Define what \(character) stands to gain or lose if \(anchorName) continues.", .goal, .motivatedBy, .motivational, 0.86, 0.86, 0.55),
                ("Hidden dependency linking \(anchorName) and \(mechanism)", "Reveal a resource or signal pipe \(anchorName) secretly draws from.", .condition, .requires, .resource, 0.80, 0.82, 0.68),
                ("Past compromise embedded in \(anchorName)", "Someone took a shortcut earlier, leaving a latent flaw.", .concept, .causes, .information, 0.75, 0.78, 0.72)
            ]

        case .consequences:
            raw = [
                ("Immediate fallout of \(anchorName) on \(location)", "Access routes, output, or safety in \(location) change visibly.", .consequence, .causes, .consequence, 0.90, 0.90, 0.50),
                ("\(character) adapts plans after \(anchorName)", "\(character) must revise their approach or abandon a fallback.", .event, .causes, .motivational, 0.87, 0.86, 0.55),
                ("Resource shortage triggered by \(anchorName)", "A downstream room or party loses power, supply, or time.", .conflict, .causes, .resource, 0.84, 0.84, 0.62),
                ("\(motif) echoes the aftermath of \(anchorName)", "The physical pattern of \(motif) shifts to signal the new state.", .motif, .transformsInto, .consequence, 0.78, 0.78, 0.72),
                ("Unintended alert elsewhere in \(location)", "An uninvolved observer notices the ripple from \(anchorName).", .event, .enables, .escalation, 0.76, 0.76, 0.74)
            ]

        case .alternatives:
            raw = [
                ("Bypass \(anchorName) instead of engaging it", "\(character) looks for an overlooked maintenance duct or indirect path.", .event, .branchesInto, .alternative, 0.86, 0.84, 0.65),
                ("Re-purpose \(anchorName) for an unintended use", "Instead of following normal procedure, \(character) hijacks \(anchorName).", .event, .transformsInto, .alternative, 0.84, 0.78, 0.78),
                ("Delayed engagement with \(anchorName)", "Postpone resolving \(anchorName) until \(conflict) forces a harsher trade-off.", .sequence, .branchesInto, .alternative, 0.80, 0.85, 0.62),
                ("Cooperation vs. sabotage around \(anchorName)", "Split the branch: protect \(anchorName) for allies or disable it permanently.", .conflict, .contrastsWith, .alternative, 0.82, 0.80, 0.70),
                ("Flip observer perspective on \(anchorName)", "Experience \(anchorName) first from the operator's or antagonist's viewpoint.", .scene, .contrastsWith, .alternative, 0.76, 0.74, 0.80)
            ]

        case .conflict:
            raw = [
                ("Physical choke point guarding \(anchorName)", "Access to \(anchorName) is locked, flooded, noisy, or under surveillance.", .conflict, .prevents, .conflict, 0.89, 0.88, 0.52),
                ("Opposing goal: custodian defends \(anchorName)", "An insider treats \(anchorName) as essential infrastructure and resists interference.", .conflict, .contrastsWith, .conflict, 0.88, 0.86, 0.60),
                ("Time limit forcing risk around \(anchorName)", "A cycle or shift change in \(location) leaves only minutes to act.", .condition, .prevents, .escalation, 0.85, 0.85, 0.58),
                ("Moral cost of tampering with \(anchorName)", "Helping \(character) harms someone else downstream in \(location).", .conflict, .prevents, .motivational, 0.82, 0.80, 0.72),
                ("Partial failure complicates \(anchorName)", "Fixing one part of \(anchorName) breaks a connected safeguard.", .consequence, .causes, .conflict, 0.79, 0.82, 0.68)
            ]

        case .characterReaction:
            raw = [
                ("\(character) misreads what \(anchorName) means", "Acting on incomplete knowledge, \(character) draws a flawed conclusion.", .event, .motivatedBy, .information, 0.88, 0.84, 0.64),
                ("\(character) refuses to stay near \(anchorName)", "A personal fear, boundary, or past memory pushes them back.", .conflict, .prevents, .motivational, 0.85, 0.86, 0.60),
                ("Calm improvisation around \(anchorName)", "\(character) notices a small detail others panic past.", .activity, .uses, .motivational, 0.83, 0.85, 0.58),
                ("Friction between cast members over \(anchorName)", "Two characters disagree on whether \(anchorName) is a threat or tool.", .conflict, .contrastsWith, .conflict, 0.82, 0.82, 0.66),
                ("Hidden familiarity with \(anchorName)", "Someone knows the controls or rules of \(anchorName) suspiciously well.", .concept, .introduces, .information, 0.78, 0.78, 0.76)
            ]

        case .environmentalReaction:
            raw = [
                ("Environment around \(anchorName) surges or shifts", "Heat, pressure, noise, or lighting in \(location) responds to activity.", .event, .influences, .environmental, 0.90, 0.88, 0.54),
                ("\(location) isolates \(character) near \(anchorName)", "Doors seal, routes lock, or visibility drops.", .condition, .prevents, .environmental, 0.86, 0.86, 0.60),
                ("Trace evidence left on \(location) surfaces", "Condensation, wear marks, or residue hint at prior cycles.", .concept, .introduces, .information, 0.82, 0.84, 0.64),
                ("Connected room reacts to \(anchorName)", "Airflow, vibration, or flow rates in \(location) spike in sync.", .consequence, .causes, .environmental, 0.80, 0.82, 0.68),
                ("Automated cycle overrides manual control", "The wider setting enforces its schedule regardless of intent.", .mechanism, .prevents, .conflict, 0.77, 0.80, 0.70)
            ]

        case .motifExpansion:
            raw = [
                ("\(anchorName) shifts from passive scenery to control", "Show the motif visibly guiding, trapping, or feeding something.", .motif, .transformsInto, .escalation, 0.89, 0.84, 0.70),
                ("Link \(anchorName) directly to \(character)", "A gesture, object, or restraint mirrors the motif's geometry.", .relationship, .connectsTo, .motivational, 0.85, 0.82, 0.72),
                ("Contrast \(anchorName) inside \(location)", "Where \(motif) looks sterile in one room, it looks worn or organic in the next.", .motif, .contrastsWith, .environmental, 0.84, 0.85, 0.68),
                ("Functional secret behind \(anchorName)", "What seems purely atmospheric actually measures, feeds, or signals.", .mechanism, .enables, .information, 0.82, 0.80, 0.76),
                ("Motif variation returns at the turning point", "Reintroduce \(motif) under high stakes with inverted meaning.", .scene, .repeats, .consequence, 0.78, 0.78, 0.74)
            ]

        case .mechanismExpansion:
            raw = [
                ("What \(anchorName) requires to keep running", "Trace the fuel, subjects, operators, or biological input entering \(anchorName).", .condition, .requires, .resource, 0.92, 0.90, 0.52),
                ("Malfunction scenario in \(anchorName)", "A pressure line, sensor, or feed valve stalls or overproduces.", .event, .causes, .conflict, 0.90, 0.88, 0.64),
                ("Who operates and maintains \(anchorName)", "Give \(anchorName) a specific handler with routines, fatigue, and blind spots.", .character, .uses, .motivational, 0.86, 0.86, 0.60),
                ("Downstream output connecting \(anchorName) to \(location)", "Follow where the product, waste, or telemetry goes next.", .location, .produces, .causal, 0.85, 0.88, 0.56),
                ("Emergency bypass or shutdown cost", "Turning \(anchorName) off creates a secondary hazard elsewhere.", .constraint, .prevents, .consequence, 0.82, 0.82, 0.70)
            ]

        case .discovery:
            raw = [
                ("\(character) discovers a hidden log or gauge on \(anchorName)", "A small readout proves \(anchorName) has been running longer or differently than claimed.", .event, .introduces, .information, 0.89, 0.88, 0.62),
                ("Unexpected link between \(anchorName) and \(mechanism)", "Tracing conduits reveals two separate systems share one core.", .relationship, .connectsTo, .information, 0.86, 0.85, 0.68),
                ("Former occupant left a warning near \(anchorName)", "Scratched notes, tools, or discarded gear reveal someone tried before.", .object, .introduces, .information, 0.83, 0.82, 0.72),
                ("Real purpose of \(location) contradicts official story", "What looked like routine production serves a stranger aim.", .concept, .contrastsWith, .information, 0.81, 0.78, 0.78),
                ("Discover a blind spot in surveillance or rules", "One gap in the cycle allows brief unmonitored movement.", .condition, .enables, .information, 0.77, 0.82, 0.66)
            ]

        case .escalation:
            raw = [
                ("Cycle accelerates around \(anchorName)", "Timers shorten, pressure climbs, and hesitation stops being free.", .event, .causes, .escalation, 0.90, 0.88, 0.56),
                ("A minor failure in \(anchorName) cascades into \(location)", "Fixing one valve pushes strain into a neighboring room.", .consequence, .causes, .escalation, 0.87, 0.86, 0.64),
                ("Authority or antagonist closes off exit near \(anchorName)", "Retreating back the safe way is no longer possible.", .conflict, .prevents, .escalation, 0.85, 0.84, 0.62),
                ("Public or forced demonstration involving \(anchorName)", "Stakes become irreversible once others witness or lock the state.", .scene, .enables, .escalation, 0.80, 0.79, 0.72),
                ("Personal compromise required to stop \(anchorName)", "\(character) must risk identity, ally, or resource right now.", .event, .requires, .motivational, 0.79, 0.80, 0.74)
            ]

        case .randomAssociation:
            raw = [
                ("Bridge \(anchorName) with \(motif) and \(conflict)", "Have \(motif) physically snag or signal just as \(conflict) peaks.", .scene, .connectsTo, .alternative, 0.72, 0.68, 0.88),
                ("Unlikely utility: treat \(anchorName) as communication", "Someone uses vibrations, rhythm, or output from \(anchorName) as code.", .concept, .transformsInto, .information, 0.68, 0.64, 0.92),
                ("Everyday routine inside extreme \(anchorName)", "Show workers eating, complaining, or betting casually beside \(anchorName).", .scene, .contrastsWith, .environmental, 0.74, 0.72, 0.84),
                ("Object swap tying \(character) to \(location)", "An ordinary personal item accidentally gets caught in \(mechanism).", .object, .introduces, .causal, 0.70, 0.70, 0.86),
                ("Unexpected calm right before failure", "Everything drops silent around \(anchorName) for ten seconds.", .condition, .introduces, .transition, 0.71, 0.75, 0.80)
            ]

        case .contradiction:
            raw = [
                ("Invert assumption: \(anchorName) is protecting \(character)", "What feels threatening about \(anchorName) actually shields against something worse outside.", .concept, .contrastsWith, .information, 0.80, 0.72, 0.88),
                ("The weakest element controls \(anchorName)", "A supposedly powerless worker or minor detail holds the real switch.", .character, .influences, .alternative, 0.78, 0.74, 0.86),
                ("Cooperation breaks expectation near \(anchorName)", "Expected rival helps instead — for a private selfish reason.", .event, .contrastsWith, .motivational, 0.76, 0.72, 0.84),
                ("Break a rule implied by \(anchorType.displayName)", "Introduce an anomaly where \(anchorName) behaves opposite to its design.", .event, .contradictionRelationFallback, .alternative, 0.72, 0.65, 0.90),
                ("Success with \(anchorName) makes things worse", "Getting what \(character) wanted locks them deeper inside \(location).", .consequence, .causes, .consequence, 0.82, 0.76, 0.85)
            ]

        case .whatIf:
            raw = [
                ("What if \(anchorName) suddenly vanished or stopped?", "Trace immediate panic, power shift, and who secretly celebrates.", .concept, .branchesInto, .alternative, 0.82, 0.75, 0.85),
                ("What if \(character) started on the inside of \(anchorName)?", "Flip outsider exploration into insider complicity or escape.", .scene, .branchesInto, .alternative, 0.80, 0.72, 0.88),
                ("What if \(conflict) had already happened before arrival?", "Let the story begin in the aftermath rather than before the crisis.", .sequence, .branchesInto, .alternative, 0.78, 0.74, 0.84),
                ("What if \(mechanism) depends on voluntary consent?", "Replace pure force with persuasion, contracts, or manipulation.", .condition, .branchesInto, .motivational, 0.76, 0.74, 0.86),
                ("What if \(motif) was deliberately left as a map?", "Turn a creepy visual detail into an intentional trail.", .motif, .enables, .information, 0.79, 0.76, 0.83)
            ]

        case .obstacle:
            raw = [
                ("Locked access barrier isolating \(anchorName)", "A sealed bulkhead, missing keycard, or jammed hatch halts entry.", .condition, .prevents, .conflict, 0.90, 0.88, 0.54),
                ("Incompatible coupling or broken component at \(anchorName)", "Standard tools won't fit; \(character) needs an improvised part.", .object, .prevents, .resource, 0.86, 0.86, 0.60),
                ("Acoustic or optical checkpoint near \(location)", "Noise, steam, or light sensitivity forces slow movement.", .condition, .prevents, .environmental, 0.84, 0.84, 0.62),
                ("Conflicting orders delay action around \(anchorName)", "Two supervisors or systems issue contradictory protocols.", .conflict, .prevents, .conflict, 0.82, 0.82, 0.64)
            ]

        case .dialogueSituation:
            raw = [
                ("Forced whisper exchange near active \(mechanism)", "Background noise forces \(character) and another party close to speak safely.", .scene, .enables, .motivational, 0.88, 0.86, 0.60),
                ("Bluffing an insider about \(anchorName)", "\(character) pretends to hold clearance or knowledge they do not yet possess.", .event, .uses, .information, 0.86, 0.82, 0.68),
                ("Guarded confession triggered by \(motif)", "Recognizing \(motif) cracks a veteran's silence for thirty seconds.", .scene, .motivatedBy, .motivational, 0.84, 0.84, 0.66),
                ("Silent ultimatum across a locked partition", "Gestures, log notes, or gauges settle a pact without speaking.", .scene, .contrastsWith, .conflict, 0.80, 0.80, 0.74)
            ]

        case .reversal:
            raw = [
                ("Intended trap around \(anchorName) protects the target", "Shutting \(anchorName) down strips away cover and exposes \(character).", .consequence, .resolves, .consequence, 0.88, 0.80, 0.80),
                ("Rescuer turns out to operate \(anchorName)", "The ally helping \(character) quietly profits from keeping \(mechanism) running.", .character, .controlledBy, .information, 0.86, 0.82, 0.82),
                ("Hunter becomes dependent on escaped quarry", "Only the fugitive knows how to stabilize \(anchorName) before overload.", .event, .transformsInto, .escalation, 0.84, 0.78, 0.84),
                ("Official malfunction is an alibi", "Someone faked failure at \(anchorName) to smuggle output unseen.", .event, .foreshadows, .information, 0.82, 0.82, 0.78)
            ]

        case .transition:
            raw = [
                ("Service corridor linking \(anchorName) and \(location)", "Low steam-pipes and stenciled floor lines carry \(character) between wings.", .location, .locatedNear, .transition, 0.90, 0.92, 0.45),
                ("Scheduled shift handoff opens a brief gap", "Changing crews allow a single quiet crossing toward \(location).", .event, .enables, .transition, 0.86, 0.88, 0.54),
                ("Follow the warm conduit line from \(anchorName)", "Tracing physical tubing leads naturally into the next chamber.", .event, .follows, .transition, 0.88, 0.88, 0.56),
                ("Decontamination pause forces reflection", "Thirty seconds locked in an airlock bridges intense action to quiet planning.", .scene, .follows, .transition, 0.82, 0.86, 0.58)
            ]

        case .sceneExpansion:
            raw = [
                ("Sensory anchor: establish temperature, sound & rhythm of \(anchorName)", "Open the scene with mechanical pulse, condensation, and sightlines.", .condition, .contains, .environmental, 0.88, 0.90, 0.52),
                ("Micro-objective before leaving \(anchorName)", "Give \(character) one concrete physical task inside this single beat.", .goal, .enables, .motivational, 0.88, 0.88, 0.55),
                ("Complication mid-task: unexpected cycle near \(anchorName)", "Midway through the beat, a valve or sensor interrupts timing.", .event, .prevents, .escalation, 0.86, 0.86, 0.62),
                ("Clean exit cost leading toward \(location)", "Escaping succeeds only by leaving an object, clue, or unlocked lock behind.", .consequence, .causes, .consequence, 0.84, 0.85, 0.64)
            ]

        case .locationExpansion:
            raw = [
                ("Upper observation gallery overlooking \(anchorName)", "A narrow catwalk or one-way glass bay monitors the main floor silently.", .location, .locatedNear, .environmental, 0.90, 0.90, 0.56),
                ("Adjacent supply / cold-storage annex", "Crates, chill units, and back doors feed raw material into \(anchorName).", .location, .locatedNear, .resource, 0.86, 0.88, 0.54),
                ("Sub-floor drainage and cable crawlway under \(anchorName)", "Damp utility trenches connect rooms without touching locked corridors.", .location, .contains, .transition, 0.86, 0.86, 0.64),
                ("Sector airlock rule restricting \(location)", "Access logs badge weights, shifts, and time spent inside.", .constraint, .prevents, .environmental, 0.82, 0.84, 0.58)
            ]

        case .worldExpansion:
            raw = [
                ("Supply chain feeding \(anchorName) from outside", "Define what outside society sends in — and what it quietly expects back.", .concept, .requires, .resource, 0.86, 0.88, 0.64),
                ("Quota economics driving workers near \(location)", "Daily production metrics explain why people obey dangerous routines.", .constraint, .influences, .motivational, 0.85, 0.86, 0.62),
                ("Unwritten shift-floor superstition around \(motif)", "Workers follow quiet rituals to avoid drawing attention from \(mechanism).", .motif, .influences, .environmental, 0.82, 0.80, 0.76),
                ("Emergency quarantine doctrine for \(location)", "Establish what command seals off first if anything goes wrong.", .condition, .prevents, .escalation, 0.80, 0.84, 0.62)
            ]

        case .relationshipDevelopment:
            raw = [
                ("Shared risk forces reluctant trust near \(anchorName)", "One covers the other's badge error during a checkpoint sweep.", .relationship, .enables, .motivational, 0.88, 0.86, 0.60),
                ("Asymmetric leverage: one knows what the other broke", "Private evidence about \(anchorName) creates silent blackmail or debt.", .relationship, .dependsOn, .conflict, 0.86, 0.84, 0.68),
                ("Diverging loyalties inside \(location)", "One wants to shut \(mechanism) down; the other relies on its output.", .conflict, .conflictsWith, .motivational, 0.86, 0.85, 0.64),
                ("Small unexpected mercy changes dynamic", "Leaving an unlocked hatch or spare coat subtly rewrites hostility.", .event, .transformsInto, .motivational, 0.82, 0.82, 0.72)
            ]

        case .mysteryBuilder:
            raw = [
                ("Discrepancy between official log and live state of \(anchorName)", "Paperwork shows \(anchorName) idle all week, yet pipes run warm.", .concept, .foreshadows, .information, 0.90, 0.88, 0.66),
                ("Clue embedded in \(motif) numbering or wear", "Scratches, color bands, or valve stamps form a sequence pointing to \(location).", .object, .discoveredIn, .information, 0.86, 0.85, 0.70),
                ("Missing witness erased from shift roster", "Someone who handled \(anchorName) yesterday has no record today.", .character, .foreshadows, .information, 0.84, 0.82, 0.74),
                ("Red herring blaming mechanical failure", "Sabotage was disguised cleanly as a routine pressure overload.", .concept, .contrastsWith, .information, 0.80, 0.78, 0.78)
            ]

        case .complicationGenerator:
            raw = [
                ("Tool or keycard lost halfway through \(anchorName)", "Solving the main task triggers a frantic secondary scramble.", .conflict, .prevents, .escalation, 0.88, 0.86, 0.60),
                ("Unrelated arrival interrupts delicate step", "A routine cleaner or courier walks into \(location) at the worst moment.", .event, .conflictsWith, .conflict, 0.86, 0.86, 0.64),
                ("Solution fixes \(anchorName) but alerts \(location)", "Clearing pressure here opens a loud valve or beacon two doors over.", .consequence, .causes, .escalation, 0.86, 0.84, 0.68),
                ("Secondary countdown shortens margin", "Power reroute drops backup lighting before work finishes.", .condition, .prevents, .resource, 0.82, 0.84, 0.62)
            ]
        }

        let candidates = raw.map { tuple in
            SLSuggestionCandidate(
                title: tuple.0,
                detail: tuple.1,
                suggestedType: tuple.2,
                suggestedRelation: tuple.3,
                category: tuple.4,
                mode: request.mode,
                engineTag: engineName,
                relevanceScore: tuple.5,
                coherenceScore: tuple.6,
                noveltyScore: tuple.7,
                totalScore: 0,
                rationale: "\(request.mode.displayName) · contextualized from \(anchorName)"
            )
        }
        return SLGenerationResult(engineName: engineName, candidates: candidates)
    }
}

private extension SLRelationshipType {
    static var contradictionRelationFallback: SLRelationshipType { .contrastsWith }
}

// MARK: - Association Generation Engine

public struct AssociationGenerationEngine: StoryGenerationEngine {
    public let engineName = "AssociationEngine"

    private static let domainAssociations: [(keywords: [String], concepts: [(String, SLElementType, String)])] = [
        (["factory", "industrial", "plant", "breeding"], [
            ("Shift-change inspection bottlenecks", .condition, "Workers rotate and blind spots open between supervisor handoffs."),
            ("Maintenance crawlway beneath the main floor", .location, "Warm pipes and damp gratings bypass locked security doors."),
            ("Production quota pressure triggers shortcuts", .conflict, "Meeting target output forces corners to be cut on safety locks.")
        ]),
        (["tube", "tubing", "cable", "pipe", "wire", "tentacle"], [
            ("Color-coded or pulsing supply lines", .motif, "Tracing which lines warm up reveals which chamber is active."),
            ("Tangled junction overhead restricts movement", .conflict, "Low-hanging bundles force characters to crouch or cut through."),
            ("Vibration carried through conduit walls", .concept, "Sounds and warnings travel faster through tubing than corridors.")
        ]),
        (["machine", "machinery", "engine", "device", "system"], [
            ("Manual override key kept off-site", .object, "Stopping or resetting the machine requires finding a physical override."),
            ("Calibration chamber where output is tested", .location, "Before full operation, specimens or parts pass an observation bay."),
            ("Residue leak stains the threshold", .event, "A minor seal failure gives early warning of an imminent breakdown.")
        ]),
        (["lake", "water", "river", "harbor", "shore"], [
            ("Fog rolls in across the shoreline at dusk", .condition, "Visibility drops to ten paces and sounds carry weirdly."),
            ("Submerged dock pilings hide old supplies", .location, "Low tide or clear water reveals something dumped earlier."),
            ("Contamination or odd stillness in the water", .motif, "Local wildlife vanishes from one specific inlet.")
        ]),
        (["burger", "food", "feeding", "kitchen", "diner", "stand"], [
            ("Missing key ingredient before rush hour", .conflict, "A regular delivery never arrived, forcing an improvised errand."),
            ("Late-night regular who only watches", .character, "Someone lingers near closing time waiting for another party."),
            ("Grease trap / back-door delivery alley", .location, "Private conversations happen out back away from customers.")
        ]),
        (["dragon", "swine", "creature", "monster", "beast"], [
            ("Territory boundary marked subtly", .condition, "Locals know never to cross a specific line after dark."),
            ("Unexpected practical habit or vulnerability", .concept, "A non-obvious sensory sensitivity flips how others approach them."),
            ("Unspoken past truce starting to fray", .conflict, "An old arrangement is ending and both sides know it.")
        ]),
        (["room", "corridor", "door", "vault", "chamber"], [
            ("One-way observation window", .location, "Someone can watch the room from a narrow gallery above."),
            ("Emergency hatch jammed from disuse", .object, "A potential escape route takes tools or strength to clear."),
            ("Acoustic echo betrays footsteps", .condition, "Stealth fails unless background machinery masks the sound.")
        ])
    ]

    public init() {}

    public func generate(request: SLGenerationRequest) async throws -> SLGenerationResult {
        let contextText = ([request.targetElement?.name, request.targetElement?.description, request.project.initialIdeas] + request.allElements.prefix(12).map(\.name))
            .compactMap { $0 }
            .joined(separator: " ")
            .lowercased()

        var candidates: [SLSuggestionCandidate] = []
        for entry in Self.domainAssociations where entry.keywords.contains(where: { contextText.contains($0) }) {
            for item in entry.concepts {
                candidates.append(
                    SLSuggestionCandidate(
                        title: item.0,
                        detail: item.2,
                        suggestedType: item.1,
                        suggestedRelation: .connectsTo,
                        category: .environmental,
                        mode: request.mode,
                        engineTag: engineName,
                        relevanceScore: 0.78,
                        coherenceScore: 0.76,
                        noveltyScore: 0.78,
                        totalScore: 0,
                        rationale: "Association match from story context"
                    )
                )
            }
        }

        // Cross-element recombination so projects without matching domain keywords still get sharp bridges
        let active = request.allElements.filter { $0.status != .rejected && $0.id != request.targetElement?.id }
        if active.count >= 2, let first = active.first, let second = active.last {
            candidates.append(
                SLSuggestionCandidate(
                    title: "Cross-link: \(first.name) collides with \(second.name)",
                    detail: "Bring \(first.name) and \(second.name) into direct physical or causal contact in one beat.",
                    suggestedType: .scene,
                    suggestedRelation: .connectsTo,
                    category: .causal,
                    mode: request.mode,
                    engineTag: engineName,
                    relevanceScore: 0.76,
                    coherenceScore: 0.74,
                    noveltyScore: 0.80,
                    totalScore: 0,
                    rationale: "Cross-element association"
                )
            )
        }

        // Pull compatible ideas from editable / built-in Element Pools (Factory, Obstacles, Discoveries, etc.)
        let poolCategories: [SLPoolCategory] = {
            switch request.mode {
            case .locationExpansion, .transition, .worldExpansion:
                return [.factoryLocation, .locationEnvironment]
            case .mechanismExpansion:
                return [.mechanismSystem, .cableTentacleMechanism, .tubePumpSystem, .breedingIncubation]
            case .obstacle, .conflict, .complicationGenerator:
                return [.obstacle, .conflictAntagonist]
            case .discovery, .mysteryBuilder, .reversal:
                return [.discovery, .twistRevelation]
            default:
                return [.eventIncident, .objectTool, .goalMotivation]
            }
        }()
        let matchingPoolItems = request.pools.filter { item in
            guard !item.isExcluded else { return false }
            if item.isAdultThemed && !request.controls.adultThemesEnabled { return false }
            return poolCategories.contains(item.category)
        }
        if !matchingPoolItems.isEmpty {
            let anchorTokens = SLTextSimilarity.tokens(contextText)
            let rankedPool = matchingPoolItems.sorted { lhs, rhs in
                let lHit = anchorTokens.intersection(SLTextSimilarity.tokens("\(lhs.text) \(lhs.tags.joined(separator: " "))")).count
                let rHit = anchorTokens.intersection(SLTextSimilarity.tokens("\(rhs.text) \(rhs.tags.joined(separator: " "))")).count
                let lScore = Double(lHit) + (lhs.isFavorite ? 1.5 : 0.0) + lhs.weight * 0.25
                let rScore = Double(rHit) + (rhs.isFavorite ? 1.5 : 0.0) + rhs.weight * 0.25
                return lScore > rScore
            }
            let targetTitle = request.targetElement?.name ?? request.project.title
            for poolItem in rankedPool.prefix(3) {
                candidates.append(
                    SLSuggestionCandidate(
                        title: "\(poolItem.text) (linked to \(targetTitle))",
                        detail: "Drawn from \(poolItem.category.displayName) pool to ground '\(targetTitle)' with concrete detail.",
                        suggestedType: poolItem.category.suggestedElementType,
                        suggestedRelation: .connectsTo,
                        category: .environmental,
                        mode: request.mode,
                        engineTag: engineName,
                        relevanceScore: 0.79,
                        coherenceScore: 0.78,
                        noveltyScore: 0.75,
                        totalScore: 0,
                        rationale: "Pool suggestion (\(poolItem.category.displayName))"
                    )
                )
            }
        }

        return SLGenerationResult(engineName: engineName, candidates: candidates)
    }
}

// MARK: - Generation Pipeline & Scoring

public enum SLGenerationPipeline {
    public static func generate(request: SLGenerationRequest) async -> SLGenerationResult {
        let ruleEngine = RuleBasedGenerationEngine()
        let assocEngine = AssociationGenerationEngine()

        let ruleResult = (try? await ruleEngine.generate(request: request)) ?? SLGenerationResult(engineName: ruleEngine.engineName, candidates: [])
        let assocResult = (try? await assocEngine.generate(request: request)) ?? SLGenerationResult(engineName: assocEngine.engineName, candidates: [])

        let existingTexts = request.allElements.map { "\($0.name) \($0.description)" }
        let rejectedTexts = request.allElements.filter { $0.status == .rejected }.map(\.name)

        let combined = ruleResult.candidates + assocResult.candidates
        var filtered: [SLSuggestionCandidate] = []
        var seenTitles: Set<String> = []

        for var candidate in combined {
            let normTitle = SLTextSimilarity.normalize(candidate.title)
            guard !normTitle.isEmpty, !seenTitles.contains(normTitle) else { continue }

            // Suppress ideas matching rejected ideas (Spec Section 9)
            let matchesRejected = rejectedTexts.contains {
                SLTextSimilarity.normalize($0) == normTitle || SLTextSimilarity.jaccard($0, candidate.title) >= 0.65
            }
            if matchesRejected { continue }

            // Similarity duplication penalty against existing non-rejected items
            let maxExistingSim = existingTexts.map { SLTextSimilarity.jaccard($0, candidate.title) }.max() ?? 0
            if maxExistingSim >= 0.85 { continue }

            // Soft contradiction penalty against explicit project rules / constraints
            let constraintTexts = ([request.project.projectRules] + request.allElements.filter { $0.type == .constraint }.map(\.name))
                .joined(separator: " ")
                .lowercased()
            let rulePenalty: Double = containsProhibitionClash(candidate: candidate, rulesText: constraintTexts) ? 0.28 : 0.0

            // Relevance scoring formula: S = w_r R + w_c C + w_n N + w_u U - w_d D
            let controls = request.controls
            let wR = 0.35 + controls.relevance * 0.35
            let wC = 0.25 + controls.coherence * 0.35
            let wN = 0.15 + controls.novelty * 0.35 + controls.creativity * 0.15
            let wU = alignmentWeight(candidate: candidate, preset: controls.preset)
            let wD = 0.45
            let historyPenalty = request.recentTitles.contains(normTitle) ? 0.25 : 0.0

            let score = (wR * candidate.relevanceScore)
                + (wC * candidate.coherenceScore)
                + (wN * candidate.noveltyScore)
                + (wU * 0.25)
                - (wD * maxExistingSim)
                - rulePenalty
                - historyPenalty

            candidate.totalScore = max(0.01, min(1.0, score / 1.85))
            if rulePenalty > 0 {
                candidate.rationale += " (note: check against Project Rules)"
            }
            seenTitles.insert(normTitle)
            filtered.append(candidate)
        }

        filtered.sort { lhs, rhs in
            if abs(lhs.totalScore - rhs.totalScore) > 0.001 {
                return lhs.totalScore > rhs.totalScore
            }
            return lhs.title < rhs.title
        }

        let limit = max(1, min(12, request.controls.suggestionCount))
        return SLGenerationResult(
            engineName: "Rule + Association Engine (Local Offline)",
            candidates: Array(filtered.prefix(limit))
        )
    }

    private static func alignmentWeight(candidate: SLSuggestionCandidate, preset: SLGenerationPreset) -> Double {
        switch preset {
        case .characterDriven:
            return (candidate.suggestedType == .character || candidate.category == .motivational) ? 1.0 : 0.3
        case .worldDriven:
            return ([.location, .setting, .mechanism, .motif].contains(candidate.suggestedType) || candidate.category == .environmental) ? 1.0 : 0.3
        case .plotDriven:
            return ([.event, .scene, .conflict, .consequence].contains(candidate.suggestedType) || candidate.category == .causal || candidate.category == .escalation) ? 1.0 : 0.3
        case .logical:
            return candidate.coherenceScore
        case .creative, .wild, .chaotic, .unhinged:
            return candidate.noveltyScore
        case .conflict, .dark:
            return (candidate.suggestedType == .conflict || candidate.category == .conflict || candidate.category == .escalation) ? 1.0 : 0.4
        case .mystery:
            return (candidate.category == .information || candidate.suggestedType == .condition) ? 1.0 : 0.35
        case .romance, .adultThemes:
            return (candidate.suggestedType == .relationship || candidate.category == .motivational) ? 1.0 : 0.4
        case .balanced:
            return 0.55
        }
    }

    private static func containsProhibitionClash(candidate: SLSuggestionCandidate, rulesText: String) -> Bool {
        let lowerCandidate = "\(candidate.title) \(candidate.detail)".lowercased()
        for prefix in ["no ", "never ", "without "] {
            if let range = rulesText.range(of: prefix) {
                let tail = String(rulesText[range.upperBound...])
                let forbiddenWord = tail.split(whereSeparator: { !$0.isLetter }).first.map(String.init) ?? ""
                if forbiddenWord.count >= 4 && lowerCandidate.contains(forbiddenWord) {
                    return true
                }
            }
        }
        return false
    }
}

// MARK: - Story Logic Checker

public enum SLLogicChecker {
    public static func inspect(
        project: SLProject,
        elements: [SLStoryElement],
        relationships: [SLRelationship]
    ) -> [SLLogicIssue] {
        var issues: [SLLogicIssue] = []
        let active = elements.filter { $0.status != .rejected }
        let elementMap = Dictionary(uniqueKeysWithValues: elements.map { ($0.id, $0) })

        // 1. Unused Accepted Ideas (accepted/locked but not in Outline and no outline relationships)
        for el in active where (el.status == .accepted || el.status == .locked) && !el.isInOutline {
            if [.event, .scene, .conflict, .goal, .consequence].contains(el.type) {
                issues.append(
                    SLLogicIssue(
                        id: "unused::\(el.id)",
                        type: .unusedIdea,
                        title: "Unused accepted idea: \(el.name)",
                        detail: "'\(el.name)' is marked \(el.status.displayName) but isn't placed in the Outline yet.",
                        suggestedSteps: [
                            "Add '\(el.name)' to the Outline sequence.",
                            "Connect '\(el.name)' to an existing outline event with a relationship."
                        ],
                        relatedElementIds: [el.id],
                        isElevated: false
                    )
                )
            }
        }

        // 2. Unresolved branches on active items
        let childrenByParent = Dictionary(grouping: active.compactMap { child -> (String, SLStoryElement)? in
            guard let pid = child.parentId else { return nil }
            return (pid, child)
        }, by: { $0.0 }).mapValues { $0.map(\.1) }

        for el in active where (el.status == .accepted || el.status == .locked) {
            if let children = childrenByParent[el.id], !children.isEmpty,
               children.allSatisfy({ $0.status == .unresolved || $0.status == .suggested }) {
                issues.append(
                    SLLogicIssue(
                        id: "unresolved_branch::\(el.id)",
                        type: .unresolvedBranch,
                        title: "Unresolved branches under '\(el.name)'",
                        detail: "\(children.count) child branch(es) exist under '\(el.name)', none accepted or resolved yet.",
                        suggestedSteps: [
                            "Accept one branch under '\(el.name)' to advance the sequence.",
                            "Reject branches you don't want to carry forward."
                        ],
                        relatedElementIds: [el.id] + children.map(\.id),
                        isElevated: false
                    )
                )
            }
        }

        // 3. Missing Motivation for Characters / Accepted Events
        for el in active where el.type == .character {
            let hasMot = !el.field("motivation").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || !el.field("goals").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || relationships.contains(where: { ($0.sourceElementId == el.id || $0.targetElementId == el.id) && $0.type == .motivatedBy })
            if !hasMot {
                issues.append(
                    SLLogicIssue(
                        id: "missing_motivation::\(el.id)",
                        type: .missingMotivation,
                        title: "Open motivation for \(el.name)",
                        detail: "'\(el.name)' has no stated motivation, goal, or 'motivated by' link yet (optional).",
                        suggestedSteps: [
                            "Add what \(el.name) wants or refuses to do in Character notes.",
                            "Run Character Reaction mode on '\(el.name)'."
                        ],
                        relatedElementIds: [el.id],
                        isElevated: false
                    )
                )
            }
        }

        // 4. Broken Dependencies & Missing Prerequisites
        for rel in relationships where rel.type == .requires {
            if let src = elementMap[rel.sourceElementId], let dst = elementMap[rel.targetElementId] {
                if dst.status == .rejected {
                    issues.append(
                        SLLogicIssue(
                            id: "broken_dep::\(rel.id)",
                            type: .brokenDependency,
                            title: "'\(src.name)' requires rejected '\(dst.name)'",
                            detail: "'\(src.name)' depends on '\(dst.name)', which was marked Rejected.",
                            suggestedSteps: [
                                "Restore '\(dst.name)' to Accepted/Unresolved.",
                                "Replace the prerequisite with a different element."
                            ],
                            relatedElementIds: [src.id, dst.id],
                            isElevated: true
                        )
                    )
                } else if src.isInOutline && dst.isInOutline && src.outlineOrder < dst.outlineOrder {
                    issues.append(
                        SLLogicIssue(
                            id: "prereq_order::\(rel.id)",
                            type: .missingPrerequisite,
                            title: "Outline order puts '\(src.name)' before prerequisite '\(dst.name)'",
                            detail: "'\(src.name)' requires '\(dst.name)', but appears earlier in the Outline.",
                            suggestedSteps: [
                                "Move '\(dst.name)' earlier in the Outline.",
                                "Clarify how '\(src.name)' proceeds beforehand."
                            ],
                            relatedElementIds: [src.id, dst.id],
                            isElevated: true
                        )
                    )
                }
            }
        }

        // 5. Missing Transitions between consecutive Outline items in differing locations
        let outlineItems = active.filter(\.isInOutline).sorted { $0.outlineOrder < $1.outlineOrder }
        if outlineItems.count > 1 {
            for idx in 1..<outlineItems.count {
                let prev = outlineItems[idx - 1]
                let curr = outlineItems[idx]
                let prevLoc = relationships.first(where: { $0.sourceElementId == prev.id && $0.type == .locatedIn })?.targetElementId
                let currLoc = relationships.first(where: { $0.sourceElementId == curr.id && $0.type == .locatedIn })?.targetElementId
                let hasLink = relationships.contains {
                    ($0.sourceElementId == curr.id && $0.targetElementId == prev.id)
                    || ($0.sourceElementId == prev.id && $0.targetElementId == curr.id)
                }
                if let pLoc = prevLoc, let cLoc = currLoc, pLoc != cLoc, !hasLink {
                    let pName = elementMap[pLoc]?.name ?? "previous room"
                    let cName = elementMap[cLoc]?.name ?? "next room"
                    issues.append(
                        SLLogicIssue(
                            id: "missing_transition::\(prev.id)::\(curr.id)",
                            type: .missingTransition,
                            title: "Potential transition gap: \(pName) → \(cName)",
                            detail: "'\(prev.name)' occurs in \(pName), and the next outline item '\(curr.name)' jumps to \(cName) with no connecting link.",
                            suggestedSteps: [
                                "Add a corridor, transport, or transition beat between \(pName) and \(cName).",
                                "Link '\(curr.name)' to '\(prev.name)' as 'follows' or note direct access."
                            ],
                            relatedElementIds: [prev.id, curr.id],
                            isElevated: false
                        )
                    )
                }
            }
        }

        // 6. Repetition check among active elements
        for i in 0..<active.count {
            for j in (i + 1)..<active.count {
                let a = active[i]
                let b = active[j]
                if SLTextSimilarity.jaccard(a.name, b.name) >= 0.72 {
                    issues.append(
                        SLLogicIssue(
                            id: "repetition::\(min(a.id, b.id))::\(max(a.id, b.id))",
                            type: .repetition,
                            title: "Possible duplicate / overlap: '\(a.name)' & '\(b.name)'",
                            detail: "These two elements share closely overlapping phrasing.",
                            suggestedSteps: [
                                "Merge their notes into one element and remove the duplicate.",
                                "Clarify how they differ (e.g., 'contrasts with')."
                            ],
                            relatedElementIds: [a.id, b.id],
                            isElevated: false
                        )
                    )
                }
            }
        }

        // 7. Missing consequence on major accepted events/conflicts
        for el in outlineItems where el.type == .event || el.type == .conflict {
            let hasConsequence = relationships.contains(where: {
                $0.sourceElementId == el.id && [.causes, .transformsInto, .enables, .prevents].contains($0.type)
            })
            if !hasConsequence {
                issues.append(
                    SLLogicIssue(
                        id: "missing_consequence::\(el.id)",
                        type: .missingConsequence,
                        title: "No downstream consequence linked from '\(el.name)'",
                        detail: "Outline \(el.type.displayName.lowercased()) '\(el.name)' does not yet link to a resulting outcome.",
                        suggestedSteps: [
                            "Run Consequences mode on '\(el.name)'.",
                            "Add a 'causes' relationship to the next affected element."
                        ],
                        relatedElementIds: [el.id],
                        isElevated: false
                    )
                )
            }
        }

        // 8. Unconnected Motifs
        for motif in active where motif.type == .motif {
            let connected = relationships.contains(where: { $0.sourceElementId == motif.id || $0.targetElementId == motif.id })
            if !connected {
                issues.append(
                    SLLogicIssue(
                        id: "motif_unlinked::\(motif.id)",
                        type: .motifInconsistency,
                        title: "Motif '\(motif.name)' isn't linked to any scene or character",
                        detail: "Connect '\(motif.name)' to places or events so its recurring function stays trackable.",
                        suggestedSteps: [
                            "Run Motif Expansion on '\(motif.name)'.",
                            "Link '\(motif.name)' to a Location, Mechanism, or Character."
                        ],
                        relatedElementIds: [motif.id],
                        isElevated: false
                    )
                )
            }
        }

        // 9. Project Rules / Setting Constraint check
        let rulesLower = project.projectRules.lowercased()
        if !rulesLower.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            for prefix in ["no ", "never ", "without "] {
                if let range = rulesLower.range(of: prefix) {
                    let tail = String(rulesLower[range.upperBound...])
                    let keyword = tail.split(whereSeparator: { !$0.isLetter }).first.map(String.init) ?? ""
                    if keyword.count >= 4 {
                        for el in active where el.type != .constraint {
                            let text = "\(el.name) \(el.description)".lowercased()
                            if text.contains(keyword) {
                                issues.append(
                                    SLLogicIssue(
                                        id: "rule_obs::\(el.id)::\(keyword)",
                                        type: .settingInconsistency,
                                        title: "Rule check on '\(el.name)' ('\(keyword)')",
                                        detail: "Project Rules mention '\(prefix)\(keyword)', which also appears in '\(el.name)'.",
                                        suggestedSteps: [
                                            "Verify '\(el.name)' intentionally breaks or respects this rule.",
                                            "Adjust the rule or revise '\(el.name)'."
                                        ],
                                        relatedElementIds: [el.id],
                                        isElevated: true
                                    )
                                )
                            }
                        }
                    }
                }
            }
        }

        return issues
    }
}

// MARK: - Export & Import Engine

public enum SLExportEngine {

    public static func renderMarkdown(
        project: SLProject,
        elements: [SLStoryElement],
        relationships: [SLRelationship]
    ) -> String {
        let elementMap = Dictionary(uniqueKeysWithValues: elements.map { ($0.id, $0) })
        var lines: [String] = []
        lines.append("# Project: \(project.title)")
        if !project.genre.isEmpty {
            lines.append("**Genre:** \(project.genre)")
        }
        if !project.description.isEmpty {
            lines.append("\n\(project.description)")
        }

        lines.append("\n## Initial Ideas\n")
        if project.initialIdeas.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lines.append("_No initial ideas entered._")
        } else {
            lines.append(project.initialIdeas)
        }

        if !project.projectRules.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lines.append("\n## Project Rules & Constraints\n")
            lines.append(project.projectRules)
        }

        let outline = elements.filter { $0.isInOutline && $0.status != .rejected }.sorted { $0.outlineOrder < $1.outlineOrder }
        lines.append("\n## Accepted Story Outline\n")
        if outline.isEmpty {
            lines.append("_No outline items yet._")
        } else {
            var currentSection = ""
            for (idx, item) in outline.enumerated() {
                if item.outlineSection != currentSection {
                    currentSection = item.outlineSection
                    lines.append("\n### \(currentSection)\n")
                }
                lines.append("\(idx + 1). **[\(item.type.displayName)] \(item.name)**")
                if !item.description.isEmpty {
                    lines.append("   \(item.description)")
                }
                if !item.notes.isEmpty {
                    lines.append("   _Note:_ \(item.notes)")
                }
            }
        }

        let characters = elements.filter { $0.type == .character && $0.status != .rejected }
        if !characters.isEmpty {
            lines.append("\n## Characters\n")
            for char in characters {
                lines.append("### \(char.name)")
                if !char.description.isEmpty { lines.append(char.description) }
                for key in ["role", "species", "motivation", "goals", "fears"] {
                    let val = char.field(key)
                    if !val.isEmpty { lines.append("- **\(key.capitalized):** \(val)") }
                }
                lines.append("")
            }
        }

        let motifs = elements.filter { $0.type == .motif && $0.status != .rejected }
        if !motifs.isEmpty {
            lines.append("\n## Motifs\n")
            for motif in motifs {
                let desc = motif.description.isEmpty ? "" : " — \(motif.description)"
                lines.append("- **\(motif.name)**\(desc)")
            }
        }

        if !relationships.isEmpty {
            lines.append("\n## Relationships\n")
            for rel in relationships {
                let src = elementMap[rel.sourceElementId]?.name ?? rel.sourceElementId
                let dst = elementMap[rel.targetElementId]?.name ?? rel.targetElementId
                lines.append("- \(src) —*\(rel.displayRelationName)*→ \(dst)")
            }
        }

        let unresolved = elements.filter { !$0.isInOutline && ($0.status == .unresolved || $0.status == .suggested) }
        if !unresolved.isEmpty {
            lines.append("\n## Unresolved Ideas\n")
            for el in unresolved {
                lines.append("- [\(el.type.displayName)] \(el.name)")
            }
        }

        return lines.joined(separator: "\n")
    }

    public static func renderPlainText(
        project: SLProject,
        elements: [SLStoryElement],
        relationships: [SLRelationship]
    ) -> String {
        let md = renderMarkdown(project: project, elements: elements, relationships: relationships)
        return md
            .replacingOccurrences(of: "### ", with: "")
            .replacingOccurrences(of: "## ", with: "")
            .replacingOccurrences(of: "# ", with: "")
            .replacingOccurrences(of: "**", with: "")
    }

    public static func encodeJSON(
        project: SLProject,
        elements: [SLStoryElement],
        relationships: [SLRelationship]
    ) throws -> Data {
        let bundle = SLProjectExportBundle(
            project: project,
            elements: elements,
            relationships: relationships
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(bundle)
    }

    public static func decodeJSON(_ data: Data) throws -> SLProjectExportBundle {
        try JSONDecoder().decode(SLProjectExportBundle.self, from: data)
    }
}

// MARK: - Card Refiner (Structure Builder Spec Section 12)

public enum SLCardRefinementAction: String, CaseIterable, Identifiable, Sendable {
    case simplify = "Simplify"
    case makeStranger = "Make Stranger"
    case makeMoreLogical = "More Logical"
    case changeLocation = "Change Location"
    case changeCharacter = "Change Character"

    public var id: String { rawValue }
}

public enum SLCardRefiner {
    public static func refine(
        candidate: SLSuggestionCandidate,
        action: SLCardRefinementAction,
        elements: [SLStoryElement],
        pools: [SLPoolItem]
    ) -> SLSuggestionCandidate {
        var updated = candidate
        let activePools = pools.filter { !$0.isExcluded }

        switch action {
        case .simplify:
            updated.detail = updated.detail.split(separator: ".").first.map(String.init) ?? updated.detail
            updated.rationale = "Simplified · \(candidate.mode.displayName)"

        case .makeStranger:
            let weirdItem = activePools.first(where: { [.cableTentacleMechanism, .twistRevelation, .themeMotif].contains($0.category) })?.text ?? "an unexplained pulse"
            updated.detail = "\(candidate.detail) Strangely, it resonates directly with \(weirdItem.lowercased())."
            updated.noveltyScore = min(1.0, candidate.noveltyScore + 0.15)
            updated.rationale = "Heightened strangeness · \(candidate.mode.displayName)"

        case .makeMoreLogical:
            updated.detail = "\(candidate.detail) Triggered cleanly by an established physical cause or routine rule."
            updated.coherenceScore = min(1.0, candidate.coherenceScore + 0.15)
            updated.rationale = "Grounded causality · \(candidate.mode.displayName)"

        case .changeLocation:
            let existingLocs = elements.filter { ($0.type == .location || $0.type == .setting) && !$0.name.isEmpty }.map(\.name)
            let poolLocs = activePools.filter { $0.category == .factoryLocation || $0.category == .locationEnvironment }.map(\.text)
            let allLocs = (existingLocs + poolLocs).filter { !updated.title.contains($0) }
            if let nextLoc = allLocs.randomElement() {
                updated.title = "\(candidate.title) [in \(nextLoc)]"
                updated.rationale = "Relocated to \(nextLoc)"
            }

        case .changeCharacter:
            let existingChars = elements.filter { $0.type == .character && !$0.name.isEmpty }.map(\.name)
            let poolChars = activePools.filter { $0.category == .occupationRole || $0.category == .characterArchetype }.map(\.text)
            let allChars = (existingChars + poolChars).filter { !updated.title.contains($0) }
            if let nextChar = allChars.randomElement() {
                updated.detail = "Focus shifts onto \(nextChar): \(candidate.detail)"
                updated.rationale = "Cast shifted to \(nextChar)"
            }
        }
        return updated
    }
}

// MARK: - Scene Skeleton Engine (Structure Builder Spec Section 13)

public enum SLSceneSkeletonEngine {
    public static func expand(
        anchor: SLStoryElement?,
        customInput: String,
        preset: SLSceneBeatPreset,
        project: SLProject,
        elements: [SLStoryElement],
        pools: [SLPoolItem]
    ) -> [SLSceneSkeletonBeat] {
        let subject = !customInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? customInput.trimmingCharacters(in: .whitespacesAndNewlines)
            : (anchor?.name ?? project.title)
        let character = elements.first(where: { $0.type == .character && $0.status != .rejected })?.name ?? "The protagonist"
        let location = elements.first(where: { ($0.type == .location || $0.type == .setting) && $0.status != .rejected })?.name
            ?? pools.first(where: { $0.category == .factoryLocation && !$0.isExcluded })?.text
            ?? "the sector"
        let goal = elements.first(where: { $0.type == .goal && $0.status != .rejected })?.name ?? "reach the next objective"
        let obstacle = elements.first(where: { $0.type == .conflict && $0.status != .rejected })?.name
            ?? pools.first(where: { $0.category == .obstacle && !$0.isExcluded })?.text
            ?? "a locked barrier"

        let fullNine: [(String, String, String)] = [
            ("Entry", "Establish \(location) around \(subject)", "Ground physical atmosphere, exits, and sensory conditions before action starts."),
            ("Objective", "\(character) sets aim: \(goal)", "Clarify what \(character) immediately needs inside this scene and why waiting fails."),
            ("Initial Action", "\(character) engages \(subject)", "Take the first concrete step toward testing, crossing, or inspecting \(subject)."),
            ("Trigger", "Sudden shift alters \(subject)", "A mechanical cycle, arrival, or signal changes the baseline situation."),
            ("Reaction", "\(character) reads the shift", "Immediate practical or emotional adjustment before the room closes down."),
            ("Complication", "Escalation: \(obstacle)", "The straightforward path fails or incurs a visible secondary cost."),
            ("Decision", "Commit under pressure", "\(character) chooses between retreating, forcing \(subject), or risking a side path."),
            ("Result", "Immediate outcome lands", "Show the irreversible change to \(subject), relationships, or equipment."),
            ("Exit / Transition", "Move out from \(location)", "Carry new information, consequence, or constraint directly into the next scene.")
        ]

        let selectedSlices: [(String, String, String)]
        switch preset {
        case .three:
            selectedSlices = [fullNine[0], fullNine[5], fullNine[7]]
        case .five:
            selectedSlices = [fullNine[0], fullNine[1], fullNine[3], fullNine[5], fullNine[8]]
        case .seven:
            selectedSlices = [fullNine[0], fullNine[1], fullNine[3], fullNine[4], fullNine[5], fullNine[6], fullNine[8]]
        case .nine:
            selectedSlices = fullNine
        }

        return selectedSlices.enumerated().map { idx, tuple in
            SLSceneSkeletonBeat(
                beatNumber: idx + 1,
                roleLabel: tuple.0,
                title: tuple.1,
                summary: tuple.2
            )
        }
    }
}

// MARK: - 8-Step Sequence Chain Engine (Structure Builder Spec Sections 9 & 14)

public enum SLSequenceChainEngine {
    public static func buildChain(
        anchor: SLStoryElement?,
        customInput: String,
        project: SLProject,
        elements: [SLStoryElement],
        pools: [SLPoolItem]
    ) -> [SLSequenceChainStep] {
        let subject = !customInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? customInput.trimmingCharacters(in: .whitespacesAndNewlines)
            : (anchor?.name ?? project.title)
        let location = elements.first(where: { ($0.type == .location || $0.type == .setting) && $0.status != .rejected })?.name ?? "Sector Floor"
        let character = elements.first(where: { $0.type == .character && $0.status != .rejected })?.name ?? "Protagonist"
        let mechanism = elements.first(where: { $0.type == .mechanism && $0.status != .rejected })?.name
            ?? pools.first(where: { $0.category == .mechanismSystem && !$0.isExcluded })?.text
            ?? "active machinery"
        let conflict = pools.first(where: { $0.category == .obstacle && !$0.isExcluded })?.text ?? "Access route closes"

        let steps: [(String, String, String, SLElementType)] = [
            ("Input", "\(character) confronts \(subject)", "Starting premise enters live sequence in \(location).", .event),
            ("Context", "Active systems around \(location): \(mechanism)", "Surrounding architecture and baseline rules shape what is possible.", .setting),
            ("Trigger", "Automated cycle or witness activates near \(subject)", "An external shift breaks stillness and demands response.", .event),
            ("Development", "\(mechanism) reshapes lines toward \(subject)", "Conduits, operators, or doors shift positions dynamically.", .scene),
            ("Conflict", "\(conflict) obstructs safe exit", "Direct path back is blocked, raising urgency.", .conflict),
            ("Decision", "Bypass, disable, or exploit \(subject)", "\(character) picks a risky concrete maneuver rather than halting.", .goal),
            ("Consequence", "Shift ripples into connected department", "Fixing or forcing \(subject) triggers fallout downstream.", .consequence),
            ("Next Development", "Adjacent sector emits response signal", "New hook pulls the story straight into the following chapter/scene.", .event)
        ]

        return steps.enumerated().map { idx, tuple in
            SLSequenceChainStep(
                stepOrder: idx + 1,
                stageLabel: tuple.0,
                title: tuple.1,
                detail: tuple.2,
                suggestedType: tuple.3
            )
        }
    }

    public static func generateTransition(between prevTitle: String, and nextTitle: String, pools: [SLPoolItem]) -> SLSequenceChainStep {
        let corridor = pools.first(where: { $0.category == .factoryLocation && !$0.isExcluded })?.text ?? "Maintenance Tunnels"
        return SLSequenceChainStep(
            stepOrder: 1,
            stageLabel: "Transition",
            title: "Bridge via \(corridor): \(prevTitle) → \(nextTitle)",
            detail: "Establish physical route, sensory shift, and elapsed time moving cleanly from '\(prevTitle)' into '\(nextTitle)'.",
            suggestedType: .scene
        )
    }

    public static func generateEnding(for subject: String, elements: [SLStoryElement], pools: [SLPoolItem]) -> SLSequenceChainStep {
        let twist = pools.first(where: { $0.category == .twistRevelation && !$0.isExcluded })?.text ?? "revealed hidden dependency"
        let openConflicts = elements.filter { $0.type == .conflict && $0.status != .rejected }.count
        return SLSequenceChainStep(
            stepOrder: 1,
            stageLabel: "Ending Option",
            title: "Resolution hook for \(subject)",
            detail: "Settle \(openConflicts) open conflict thread(s) with one irreversible cost — echoing \(twist.lowercased()).",
            suggestedType: .consequence
        )
    }
}

// MARK: - Continuity Snapshot Helper (Structure Builder Spec Section 15)

public extension SLLogicChecker {
    static func buildContinuitySnapshot(
        elements: [SLStoryElement],
        relationships: [SLRelationship]
    ) -> SLContinuitySnapshot {
        let active = elements.filter { $0.status != .rejected }
        let byId = Dictionary(uniqueKeysWithValues: elements.map { ($0.id, $0) })

        let characterStates: [SLContinuitySnapshot.CharacterStateEntry] = active
            .filter { $0.type == .character }
            .map { ch in
                let locRel = relationships.first(where: { $0.sourceElementId == ch.id && ($0.type == .locatedIn || $0.type == .locatedNear) })
                let locName = locRel.flatMap { byId[$0.targetElementId]?.name } ?? "Unspecified"
                let goal = !ch.field("goals").isEmpty ? ch.field("goals") : (!ch.field("motivation").isEmpty ? ch.field("motivation") : "Open")
                let knowledge = !ch.field("knowledge").isEmpty ? ch.field("knowledge") : "No explicit knowledge notes"
                return SLContinuitySnapshot.CharacterStateEntry(
                    id: ch.id,
                    name: ch.name,
                    locationName: locName,
                    goalSummary: goal,
                    knownNotes: knowledge
                )
            }

        let objectStates: [SLContinuitySnapshot.ObjectStateEntry] = active
            .filter { $0.type == .object || $0.type == .mechanism }
            .map { obj in
                let locRel = relationships.first(where: { $0.sourceElementId == obj.id && ($0.type == .locatedIn || $0.type == .discoveredIn) })
                let locName = locRel.flatMap { byId[$0.targetElementId]?.name } ?? "Unspecified"
                let ownerRel = relationships.first(where: { $0.targetElementId == obj.id && ($0.type == .uses || $0.type == .controlledBy) })
                let owner = ownerRel.flatMap { byId[$0.sourceElementId]?.name } ?? "None linked"
                return SLContinuitySnapshot.ObjectStateEntry(
                    id: obj.id,
                    name: obj.name,
                    locationName: locName,
                    ownerOrUser: owner
                )
            }

        let openConflicts = active.filter { $0.type == .conflict && $0.status != .locked }
        let unresolvedBranches = active.filter { $0.parentId != nil && ($0.status == .unresolved || $0.status == .suggested) }
        let timelineElements = active.filter(\.isInOutline).sorted { $0.outlineOrder < $1.outlineOrder }

        return SLContinuitySnapshot(
            characterStates: characterStates,
            objectStates: objectStates,
            openConflicts: openConflicts,
            unresolvedBranches: unresolvedBranches,
            timelineElements: timelineElements
        )
    }
}
