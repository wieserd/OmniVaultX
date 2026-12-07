import Foundation

// MARK: - SceneLab Workspace Navigation

public enum SLTab: String, CaseIterable, Identifiable, Sendable {
    case projects
    case roulette
    case brainstorm
    case outline
    case pools
    case characters
    case settings
    case motifs
    case logic
    case appSettings

    public var id: String { rawValue }

    public static var primaryTabs: [SLTab] {
        [.projects, .roulette, .brainstorm, .outline, .pools, .characters, .settings, .motifs, .logic]
    }

    public var title: String {
        switch self {
        case .projects: return "Projects"
        case .roulette: return "Premise Roulette"
        case .brainstorm: return "Structure Builder"
        case .outline: return "Outline"
        case .pools: return "Element Pools"
        case .characters: return "Characters"
        case .settings: return "World & Rules"
        case .motifs: return "Motifs"
        case .logic: return "Story Logic"
        case .appSettings: return "Settings"
        }
    }

    public var subtitle: String {
        switch self {
        case .projects: return "Create, duplicate, archive, import, and export text-only story projects."
        case .roulette: return "Engine 01 — Generate starting story premises from local pools, locks, and partial rerolls."
        case .brainstorm: return "Engine 02 — Develop fragments into branches, scene skeletons, and causal sequences."
        case .outline: return "Consolidate accepted elements and reorder sequences for Markdown, TXT, JSON, or Story Board export."
        case .pools: return "Browse, customize, favorite, exclude, and import/export local Factory and story element pools."
        case .characters: return "Optional flexible character profiles and behavior expansion prompts."
        case .settings: return "World, location, environment rules, and project constraints."
        case .motifs: return "Track recurring motifs, objects, mechanisms, and thematic associations."
        case .logic: return "Inspect relationships, continuity state, generation history, and non-mandatory story logic notes."
        case .appSettings: return "Switch workspaces or configure OmniVaultX preferences."
        }
    }

    public var icon: OmniIcon.IconType {
        switch self {
        case .projects: return .projects
        case .roulette: return .prompts
        case .brainstorm: return .sparkle
        case .outline: return .checklist
        case .pools: return .grid
        case .characters: return .characters
        case .settings: return .loreLedger
        case .motifs: return .tag
        case .logic: return .shield
        case .appSettings: return .settings
        }
    }

    public var supportsInspector: Bool {
        ![.appSettings, .projects, .roulette, .pools].contains(self)
    }

    public var shortcutDigit: String? {
        switch self {
        case .projects: return "1"
        case .roulette: return "2"
        case .brainstorm: return "3"
        case .outline: return "4"
        case .pools: return "5"
        case .characters: return "6"
        case .settings: return "7"
        case .motifs: return "8"
        case .logic: return "9"
        case .appSettings: return nil
        }
    }
}

// MARK: - SceneLab Project

public struct SLProject: Identifiable, Equatable, Codable, Sendable {
    public let id: String
    public var title: String
    public var description: String
    public var genre: String
    public var tags: [String]
    public var initialIdeas: String
    public var projectRules: String
    public var isArchived: Bool
    public var createdAt: Double
    public var updatedAt: Double

    public init(
        id: String = UUID().uuidString,
        title: String,
        description: String = "",
        genre: String = "",
        tags: [String] = [],
        initialIdeas: String = "",
        projectRules: String = "",
        isArchived: Bool = false,
        createdAt: Double = Date().timeIntervalSince1970,
        updatedAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.genre = genre
        self.tags = tags
        self.initialIdeas = initialIdeas
        self.projectRules = projectRules
        self.isArchived = isArchived
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

// MARK: - Story Element Types, Sources & Branch States

public enum SLElementType: String, CaseIterable, Codable, Identifiable, Sendable {
    case character
    case setting
    case location
    case scene
    case event
    case object
    case mechanism
    case activity
    case goal
    case conflict
    case motif
    case relationship
    case concept
    case condition
    case consequence
    case sequence
    case constraint
    case custom

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .character: return "Character"
        case .setting: return "Setting"
        case .location: return "Location"
        case .scene: return "Scene"
        case .event: return "Event"
        case .object: return "Object"
        case .mechanism: return "Mechanism"
        case .activity: return "Activity"
        case .goal: return "Goal"
        case .conflict: return "Conflict"
        case .motif: return "Motif"
        case .relationship: return "Relationship"
        case .concept: return "Concept"
        case .condition: return "Condition"
        case .consequence: return "Consequence"
        case .sequence: return "Sequence"
        case .constraint: return "Constraint"
        case .custom: return "Custom"
        }
    }

    public var colorHex: String {
        switch self {
        case .character: return "#E11D48"
        case .setting: return "#0EA5E9"
        case .location: return "#06B6D4"
        case .scene: return "#8B5CF6"
        case .event: return "#F59E0B"
        case .object: return "#64748B"
        case .mechanism: return "#F97316"
        case .activity: return "#10B981"
        case .goal: return "#22C55E"
        case .conflict: return "#EF4444"
        case .motif: return "#EC4899"
        case .relationship: return "#6366F1"
        case .concept: return "#A855F7"
        case .condition: return "#EAB308"
        case .consequence: return "#FB7185"
        case .sequence: return "#3B82F6"
        case .constraint: return "#94A3B8"
        case .custom: return "#A52338"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .character: return "person.fill"
        case .setting: return "globe.americas.fill"
        case .location: return "mappin.and.ellipse"
        case .scene: return "text.quote"
        case .event: return "bolt.fill"
        case .object: return "cube.fill"
        case .mechanism: return "gearshape.2.fill"
        case .activity: return "figure.walk"
        case .goal: return "target"
        case .conflict: return "exclamationmark.triangle.fill"
        case .motif: return "repeat"
        case .relationship: return "arrow.left.arrow.right"
        case .concept: return "lightbulb.fill"
        case .condition: return "checkmark.shield"
        case .consequence: return "arrow.turn.down.right"
        case .sequence: return "list.number"
        case .constraint: return "nosign"
        case .custom: return "sparkles"
        }
    }
}

public enum SLElementSource: String, Codable, Sendable {
    case originalInput
    case generated
    case userCreated
    case userEdited

    public var badgeLabel: String {
        switch self {
        case .originalInput: return "Original"
        case .generated: return "Generated"
        case .userCreated: return "Manual"
        case .userEdited: return "Edited"
        }
    }

    public var colorHex: String {
        switch self {
        case .originalInput: return "#38BDF8"
        case .generated: return "#A855F7"
        case .userCreated: return "#94A3B8"
        case .userEdited: return "#F59E0B"
        }
    }
}

public enum SLBranchStatus: String, CaseIterable, Codable, Identifiable, Sendable {
    case suggested
    case accepted
    case rejected
    case modified
    case unresolved
    case locked

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .suggested: return "Suggested"
        case .accepted: return "Accepted"
        case .rejected: return "Rejected"
        case .modified: return "Modified"
        case .unresolved: return "Unresolved"
        case .locked: return "Locked"
        }
    }

    public var colorHex: String {
        switch self {
        case .suggested: return "#A855F7"
        case .accepted: return "#22C55E"
        case .rejected: return "#EF4444"
        case .modified: return "#F59E0B"
        case .unresolved: return "#94A3B8"
        case .locked: return "#38BDF8"
        }
    }
}

public struct SLStoryElement: Identifiable, Equatable, Codable, Sendable {
    public let id: String
    public let projectId: String
    public var name: String
    public var type: SLElementType
    public var description: String
    public var tags: [String]
    public var parentId: String?
    public var source: SLElementSource
    public var status: SLBranchStatus
    public var generationMode: String?
    public var isInOutline: Bool
    public var outlineOrder: Int
    public var outlineSection: String
    public var notes: String
    public var profileFields: [String: String]
    public var createdAt: Double
    public var updatedAt: Double

    public init(
        id: String = UUID().uuidString,
        projectId: String,
        name: String,
        type: SLElementType = .concept,
        description: String = "",
        tags: [String] = [],
        parentId: String? = nil,
        source: SLElementSource = .userCreated,
        status: SLBranchStatus = .unresolved,
        generationMode: String? = nil,
        isInOutline: Bool = false,
        outlineOrder: Int = 0,
        outlineSection: String = "Main Sequence",
        notes: String = "",
        profileFields: [String: String] = [:],
        createdAt: Double = Date().timeIntervalSince1970,
        updatedAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.projectId = projectId
        self.name = name
        self.type = type
        self.description = description
        self.tags = tags
        self.parentId = parentId
        self.source = source
        self.status = status
        self.generationMode = generationMode
        self.isInOutline = isInOutline
        self.outlineOrder = outlineOrder
        self.outlineSection = outlineSection
        self.notes = notes
        self.profileFields = profileFields
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public func field(_ key: String) -> String {
        profileFields[key] ?? ""
    }

    public mutating func setField(_ key: String, value: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            profileFields.removeValue(forKey: key)
        } else {
            profileFields[key] = value
        }
    }
}

// MARK: - Relationship Engine Models

public enum SLRelationshipType: String, CaseIterable, Codable, Identifiable, Sendable {
    case causes
    case follows
    case requires
    case contains
    case locatedIn
    case uses
    case produces
    case transformsInto
    case introduces
    case contrastsWith
    case connectsTo
    case influences
    case prevents
    case enables
    case motivatedBy
    case partOf
    case repeats
    case branchesInto
    case dependsOn
    case conflictsWith
    case resolves
    case foreshadows
    case discoveredIn
    case controlledBy
    case locatedNear
    case createdBy
    case assignedTo
    case custom

    public var id: String { rawValue }

    public var displayLabel: String {
        switch self {
        case .causes: return "causes"
        case .follows: return "follows"
        case .requires: return "requires"
        case .contains: return "contains"
        case .locatedIn: return "located in"
        case .uses: return "uses"
        case .produces: return "produces"
        case .transformsInto: return "transforms into"
        case .introduces: return "introduces"
        case .contrastsWith: return "contrasts with"
        case .connectsTo: return "connects to"
        case .influences: return "influences"
        case .prevents: return "prevents"
        case .enables: return "enables"
        case .motivatedBy: return "motivated by"
        case .partOf: return "part of"
        case .repeats: return "repeats"
        case .branchesInto: return "branches into"
        case .dependsOn: return "depends on"
        case .conflictsWith: return "conflicts with"
        case .resolves: return "resolves"
        case .foreshadows: return "foreshadows"
        case .discoveredIn: return "discovered in"
        case .controlledBy: return "controlled by"
        case .locatedNear: return "located near"
        case .createdBy: return "created by"
        case .assignedTo: return "assigned to"
        case .custom: return "custom"
        }
    }
}

public struct SLRelationship: Identifiable, Equatable, Codable, Sendable {
    public let id: String
    public let projectId: String
    public var sourceElementId: String
    public var targetElementId: String
    public var type: SLRelationshipType
    public var customLabel: String
    public var note: String
    public var createdAt: Double

    public init(
        id: String = UUID().uuidString,
        projectId: String,
        sourceElementId: String,
        targetElementId: String,
        type: SLRelationshipType,
        customLabel: String = "",
        note: String = "",
        createdAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.projectId = projectId
        self.sourceElementId = sourceElementId
        self.targetElementId = targetElementId
        self.type = type
        self.customLabel = customLabel
        self.note = note
        self.createdAt = createdAt
    }

    public var displayRelationName: String {
        if type == .custom {
            let trimmed = customLabel.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "relates to" : trimmed
        }
        return type.displayLabel
    }
}

// MARK: - Generation Engine Models

public enum SLGenerationMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case logicalContinuation
    case causalExpansion
    case consequences
    case alternatives
    case conflict
    case obstacle
    case characterReaction
    case dialogueSituation
    case environmentalReaction
    case motifExpansion
    case mechanismExpansion
    case discovery
    case reversal
    case transition
    case sceneExpansion
    case locationExpansion
    case worldExpansion
    case relationshipDevelopment
    case mysteryBuilder
    case complicationGenerator
    case escalation
    case randomAssociation
    case contradiction
    case whatIf

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .logicalContinuation: return "Logical Continuation"
        case .causalExpansion: return "Causal Expansion"
        case .consequences: return "Consequences"
        case .alternatives: return "Alternatives"
        case .conflict: return "Conflict"
        case .obstacle: return "Obstacle"
        case .characterReaction: return "Character Reaction"
        case .dialogueSituation: return "Dialogue Situation"
        case .environmentalReaction: return "Environmental Reaction"
        case .motifExpansion: return "Motif Expansion"
        case .mechanismExpansion: return "Mechanism Expansion"
        case .discovery: return "Discovery"
        case .reversal: return "Reversal"
        case .transition: return "Transition"
        case .sceneExpansion: return "Scene Expansion"
        case .locationExpansion: return "Location Expansion"
        case .worldExpansion: return "World Expansion"
        case .relationshipDevelopment: return "Relationship Development"
        case .mysteryBuilder: return "Mystery Builder"
        case .complicationGenerator: return "Complication Generator"
        case .escalation: return "Escalation"
        case .randomAssociation: return "Random Association"
        case .contradiction: return "Contradiction"
        case .whatIf: return "What If?"
        }
    }

    public var shortPromptHint: String {
        switch self {
        case .logicalContinuation: return "Plausible immediate next steps"
        case .causalExpansion: return "Preconditions and root causes"
        case .consequences: return "Downstream ripple effects"
        case .alternatives: return "Contrasting story directions"
        case .conflict: return "Obstacles and opposing forces"
        case .obstacle: return "Immediate physical, procedural, or access blockers"
        case .characterReaction: return "How cast reacts emotionally or practically"
        case .dialogueSituation: return "Conversational stakes, subtext, and forced exchanges"
        case .environmentalReaction: return "Setting pushes back or shifts"
        case .motifExpansion: return "Symbolic, thematic, or functional links"
        case .mechanismExpansion: return "Inputs, outputs, operators & malfunctions"
        case .discovery: return "Revealed secrets, clues, or truths"
        case .reversal: return "Sudden turn that flips control or expectations"
        case .transition: return "Connecting corridors, handoffs, and bridge scenes"
        case .sceneExpansion: return "Beat-level expansion of a dramatic situation"
        case .locationExpansion: return "Adjacent sectors, hazards, and room layout"
        case .worldExpansion: return "Broader rules, supply chains, and society"
        case .relationshipDevelopment: return "Shifts in trust, leverage, rivalry, or debt"
        case .mysteryBuilder: return "Unanswered questions, red herrings, and clues"
        case .complicationGenerator: return "Secondary snags that multiply existing trouble"
        case .escalation: return "Raise stakes, urgency, or scale"
        case .randomAssociation: return "Unexpected cross-element connections"
        case .contradiction: return "Challenge assumptions or flip expectations"
        case .whatIf: return "Alter a premise and trace fallout"
        }
    }
}

public enum SLGenerationCategory: String, CaseIterable, Codable, Sendable {
    case causal = "Causal"
    case motivational = "Motivational"
    case environmental = "Environmental"
    case conflict = "Conflict"
    case resource = "Resource"
    case information = "Information"
    case consequence = "Consequence"
    case alternative = "Alternative"
    case escalation = "Escalation"
    case transition = "Transition"
}

public enum SLOutputLength: String, CaseIterable, Codable, Identifiable, Sendable {
    case short = "Short"
    case medium = "Medium"
    case long = "Long"

    public var id: String { rawValue }
}

public enum SLGenerationPreset: String, CaseIterable, Codable, Identifiable, Sendable {
    case balanced
    case logical
    case creative
    case wild
    case chaotic
    case conflict
    case dark
    case characterDriven
    case worldDriven
    case plotDriven
    case mystery
    case romance
    case adultThemes
    case unhinged

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .balanced: return "Balanced"
        case .logical: return "Logical"
        case .creative: return "Creative"
        case .wild: return "Wild"
        case .chaotic: return "Chaotic"
        case .conflict: return "Conflict"
        case .dark: return "Dark"
        case .characterDriven: return "Character-Driven"
        case .worldDriven: return "World-Driven"
        case .plotDriven: return "Plot-Driven"
        case .mystery: return "Mystery"
        case .romance: return "Romance"
        case .adultThemes: return "Adult Themes"
        case .unhinged: return "Unhinged"
        }
    }
}

public struct SLGenerationControls: Equatable, Codable, Sendable {
    public var preset: SLGenerationPreset
    public var creativity: Double
    public var coherence: Double
    public var novelty: Double
    public var relevance: Double
    public var escalation: Double
    public var complexity: Double
    public var conflictWeight: Double
    public var randomness: Double
    public var darkness: Double
    public var romance: Double
    public var adultThemesEnabled: Bool
    public var mysteryFocus: Double
    public var outputLength: SLOutputLength
    public var selectedGenres: [String]
    public var suggestionCount: Int

    public init(
        preset: SLGenerationPreset = .balanced,
        creativity: Double = 0.55,
        coherence: Double = 0.70,
        novelty: Double = 0.50,
        relevance: Double = 0.75,
        escalation: Double = 0.50,
        complexity: Double = 0.50,
        conflictWeight: Double = 0.55,
        randomness: Double = 0.40,
        darkness: Double = 0.35,
        romance: Double = 0.20,
        adultThemesEnabled: Bool = false,
        mysteryFocus: Double = 0.40,
        outputLength: SLOutputLength = .medium,
        selectedGenres: [String] = [],
        suggestionCount: Int = 4
    ) {
        self.preset = preset
        self.creativity = creativity
        self.coherence = coherence
        self.novelty = novelty
        self.relevance = relevance
        self.escalation = escalation
        self.complexity = complexity
        self.conflictWeight = conflictWeight
        self.randomness = randomness
        self.darkness = darkness
        self.romance = romance
        self.adultThemesEnabled = adultThemesEnabled
        self.mysteryFocus = mysteryFocus
        self.outputLength = outputLength
        self.selectedGenres = selectedGenres
        self.suggestionCount = suggestionCount
    }

    public static let balanced = SLGenerationControls()

    public mutating func applyPreset(_ preset: SLGenerationPreset) {
        self.preset = preset
        switch preset {
        case .logical:
            creativity = 0.25; coherence = 0.95; novelty = 0.25; relevance = 0.90; randomness = 0.15; escalation = 0.45
        case .balanced:
            creativity = 0.55; coherence = 0.70; novelty = 0.50; relevance = 0.75; randomness = 0.40; escalation = 0.50
        case .creative:
            creativity = 0.80; coherence = 0.55; novelty = 0.80; relevance = 0.65; randomness = 0.65; escalation = 0.55
        case .wild:
            creativity = 0.95; coherence = 0.35; novelty = 0.95; relevance = 0.50; randomness = 0.90; escalation = 0.75
        case .chaotic:
            creativity = 0.90; coherence = 0.30; novelty = 0.92; relevance = 0.48; randomness = 0.92; escalation = 0.85
        case .conflict:
            creativity = 0.60; coherence = 0.72; novelty = 0.58; relevance = 0.82; conflictWeight = 0.95; escalation = 0.85
        case .dark:
            creativity = 0.65; coherence = 0.72; novelty = 0.62; relevance = 0.78; darkness = 0.90; conflictWeight = 0.80
        case .characterDriven:
            creativity = 0.60; coherence = 0.75; novelty = 0.55; relevance = 0.85; romance = 0.45
        case .worldDriven:
            creativity = 0.60; coherence = 0.75; novelty = 0.60; relevance = 0.80; complexity = 0.80
        case .plotDriven:
            creativity = 0.55; coherence = 0.80; novelty = 0.55; relevance = 0.85; escalation = 0.75
        case .mystery:
            creativity = 0.62; coherence = 0.82; novelty = 0.65; relevance = 0.84; mysteryFocus = 0.95
        case .romance:
            creativity = 0.60; coherence = 0.75; novelty = 0.55; relevance = 0.80; romance = 0.92
        case .adultThemes:
            creativity = 0.68; coherence = 0.70; novelty = 0.65; relevance = 0.78; romance = 0.75; darkness = 0.55; adultThemesEnabled = true
        case .unhinged:
            creativity = 0.98; coherence = 0.25; novelty = 0.98; relevance = 0.45; randomness = 0.98; escalation = 0.90
        }
    }
}

public struct SLSuggestionCandidate: Identifiable, Equatable, Sendable {
    public let id: String
    public var title: String
    public var detail: String
    public var suggestedType: SLElementType
    public var suggestedRelation: SLRelationshipType
    public var category: SLGenerationCategory
    public var mode: SLGenerationMode
    public var engineTag: String
    public var relevanceScore: Double
    public var coherenceScore: Double
    public var noveltyScore: Double
    public var totalScore: Double
    public var rationale: String

    public init(
        id: String = UUID().uuidString,
        title: String,
        detail: String,
        suggestedType: SLElementType,
        suggestedRelation: SLRelationshipType,
        category: SLGenerationCategory,
        mode: SLGenerationMode,
        engineTag: String,
        relevanceScore: Double,
        coherenceScore: Double,
        noveltyScore: Double,
        totalScore: Double,
        rationale: String
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.suggestedType = suggestedType
        self.suggestedRelation = suggestedRelation
        self.category = category
        self.mode = mode
        self.engineTag = engineTag
        self.relevanceScore = relevanceScore
        self.coherenceScore = coherenceScore
        self.noveltyScore = noveltyScore
        self.totalScore = totalScore
        self.rationale = rationale
    }
}

public struct SLGenerationRequest: Sendable {
    public let project: SLProject
    public let targetElement: SLStoryElement?
    public let allElements: [SLStoryElement]
    public let relationships: [SLRelationship]
    public let mode: SLGenerationMode
    public let controls: SLGenerationControls
    public let pools: [SLPoolItem]
    public let recentTitles: Set<String>

    public init(
        project: SLProject,
        targetElement: SLStoryElement?,
        allElements: [SLStoryElement],
        relationships: [SLRelationship],
        mode: SLGenerationMode,
        controls: SLGenerationControls,
        pools: [SLPoolItem] = SLBuiltInPools.all,
        recentTitles: Set<String> = []
    ) {
        self.project = project
        self.targetElement = targetElement
        self.allElements = allElements
        self.relationships = relationships
        self.mode = mode
        self.controls = controls
        self.pools = pools
        self.recentTitles = recentTitles
    }
}

public struct SLGenerationResult: Sendable {
    public let engineName: String
    public let candidates: [SLSuggestionCandidate]

    public init(engineName: String, candidates: [SLSuggestionCandidate]) {
        self.engineName = engineName
        self.candidates = candidates
    }
}

// MARK: - Logic Checker & Input Analysis Models

public enum SLLogicIssueType: String, CaseIterable, Codable, Sendable {
    case missingTransition = "Missing Transition"
    case missingMotivation = "Missing Motivation"
    case missingPrerequisite = "Missing Prerequisite"
    case contradiction = "Contradiction"
    case locationInconsistency = "Location Gap"
    case unresolvedBranch = "Unresolved Branch"
    case unusedIdea = "Unused Accepted Idea"
    case repetition = "Potential Repetition"
    case missingConsequence = "Missing Consequence"
    case brokenDependency = "Broken Dependency"
    case characterInconsistency = "Character Consistency"
    case settingInconsistency = "Setting Rule Observation"
    case motifInconsistency = "Unconnected Motif"
}

public struct SLLogicIssue: Identifiable, Equatable, Sendable {
    public let id: String
    public let type: SLLogicIssueType
    public let title: String
    public let detail: String
    public let suggestedSteps: [String]
    public let relatedElementIds: [String]
    public let isElevated: Bool

    public init(
        id: String,
        type: SLLogicIssueType,
        title: String,
        detail: String,
        suggestedSteps: [String],
        relatedElementIds: [String],
        isElevated: Bool = false
    ) {
        self.id = id
        self.type = type
        self.title = title
        self.detail = detail
        self.suggestedSteps = suggestedSteps
        self.relatedElementIds = relatedElementIds
        self.isElevated = isElevated
    }
}

public struct SLInputAnalysisResult: Sendable {
    public let extractedElements: [SLStoryElement]
    public let inferredRelationships: [SLRelationship]
    public let ambiguities: [String]
    public let missingInfoNotes: [String]

    public init(
        extractedElements: [SLStoryElement],
        inferredRelationships: [SLRelationship],
        ambiguities: [String],
        missingInfoNotes: [String]
    ) {
        self.extractedElements = extractedElements
        self.inferredRelationships = inferredRelationships
        self.ambiguities = ambiguities
        self.missingInfoNotes = missingInfoNotes
    }
}

// MARK: - Outline Organization, Templates & Export Bundle

public enum SLOutlineOrganization: String, CaseIterable, Codable, Identifiable, Sendable {
    case chronological = "Chronological"
    case conflictBased = "Conflict-Based"
    case goalOriented = "Goal-Oriented"
    case threeAct = "Three-Act"
    case episodic = "Episodic"
    case custom = "Custom Sections"

    public var id: String { rawValue }

    public var defaultSections: [String] {
        switch self {
        case .chronological:
            return ["Introduction", "Inciting Discovery", "Complication", "Escalation", "Resolution", "Epilogue"]
        case .conflictBased:
            return ["Status Quo", "Obstacle Emerges", "Competing Forces", "Crisis", "Climax & Aftermath"]
        case .goalOriented:
            return ["Objective", "Preparation", "Attempt & Setback", "Breakthrough", "Outcome"]
        case .threeAct:
            return ["Act I — Setup", "Act II — Confrontation", "Act III — Resolution"]
        case .episodic:
            return ["Episode 1", "Episode 2", "Episode 3", "Episode 4"]
        case .custom:
            return ["Main Sequence"]
        }
    }
}

public struct SLStarterTemplate: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let genreHint: String
    public let starterPrompt: String
    public let starterRules: String

    public static let catalog: [SLStarterTemplate] = [
        SLStarterTemplate(
            id: "blank",
            title: "Blank Project",
            subtitle: "Start completely free-form with zero predefined structure.",
            genreHint: "",
            starterPrompt: "",
            starterRules: ""
        ),
        SLStarterTemplate(
            id: "character",
            title: "Character-Centered",
            subtitle: "Begin with a character's desire, flaw, or contradiction.",
            genreHint: "Character Study",
            starterPrompt: "Protagonist with an unusual habit or secret goal. A person who challenges them. A setting that forces them to act.",
            starterRules: ""
        ),
        SLStarterTemplate(
            id: "location",
            title: "Location-Centered",
            subtitle: "Build outward from a strange place, room, or ecosystem.",
            genreHint: "Atmospheric",
            starterPrompt: "Isolated landmark or closed facility. Connected rooms with distinct functions. Someone enters for the first time.",
            starterRules: ""
        ),
        SLStarterTemplate(
            id: "event",
            title: "Event-Centered",
            subtitle: "Start with a sudden incident and branch its causes and fallout.",
            genreHint: "Incident",
            starterPrompt: "An unexpected malfunction or arrival disrupts the routine. Two witnesses react differently.",
            starterRules: ""
        ),
        SLStarterTemplate(
            id: "conflict",
            title: "Conflict-Centered",
            subtitle: "Begin with scarcity, rivalry, or an active obstacle.",
            genreHint: "Conflict",
            starterPrompt: "Two parties need the same scarce resource. Neither wants open confrontation yet.",
            starterRules: ""
        ),
        SLStarterTemplate(
            id: "mechanism",
            title: "Mechanism-Centered",
            subtitle: "Explore a system, device, or machine and who depends on it.",
            genreHint: "Sci-Fi / Industrial",
            starterPrompt: "Futuristic factory. Anthro swine characters. Large industrial breeding machine. Tubes connected to different machinery. Cable motifs resembling tentacles. Feeding room. Egg production room. The protagonist gets pulled deeper into the factory.",
            starterRules: "Preserve industrial realism and physical connections between rooms."
        ),
        SLStarterTemplate(
            id: "motif",
            title: "Motif-Centered",
            subtitle: "Grow a story out of recurring objects, imagery, or patterns.",
            genreHint: "Thematic",
            starterPrompt: "Recurring motif that starts harmless, shifts function in every room, and reveals control.",
            starterRules: ""
        ),
        SLStarterTemplate(
            id: "mystery",
            title: "Mystery",
            subtitle: "Start with an unanswered question and concealed motive.",
            genreHint: "Mystery",
            starterPrompt: "A routine delivery or inspection fails. A crucial record is missing. Someone knows why.",
            starterRules: ""
        )
    ]
}

public struct SLProjectExportBundle: Codable, Sendable {
    public var schemaVersion: String
    public var exportedAt: Double
    public var project: SLProject
    public var elements: [SLStoryElement]
    public var relationships: [SLRelationship]

    public init(
        schemaVersion: String = "scenelab.v1",
        exportedAt: Double = Date().timeIntervalSince1970,
        project: SLProject,
        elements: [SLStoryElement],
        relationships: [SLRelationship]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.project = project
        self.elements = elements
        self.relationships = relationships
    }
}

// MARK: - Engine 01 (Premise Roulette) Models

public enum SLPremiseMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case randomEverything
    case characterFirst
    case situationFirst
    case conflictFirst
    case genreCollision
    case worldFirst
    case objectMechanismFirst
    case relationshipFirst
    case goalFirst
    case absurdity
    case dark
    case romance
    case adultThemes
    case custom

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .randomEverything: return "Random Everything"
        case .characterFirst: return "Character First"
        case .situationFirst: return "Situation First"
        case .conflictFirst: return "Conflict First"
        case .genreCollision: return "Genre Collision"
        case .worldFirst: return "World / Setting First"
        case .objectMechanismFirst: return "Object / Mechanism First"
        case .relationshipFirst: return "Relationship First"
        case .goalFirst: return "Goal First"
        case .absurdity: return "Absurdity"
        case .dark: return "Dark"
        case .romance: return "Romance"
        case .adultThemes: return "Adult Themes"
        case .custom: return "Custom Focus"
        }
    }
}

public enum SLPremiseOutputType: String, CaseIterable, Codable, Identifiable, Sendable {
    case oneLine
    case shortParagraph
    case characterConcept
    case situationFragment
    case conflictFragment
    case discovery
    case worldConcept
    case objectMechanismConcept
    case relationshipPremise
    case contradictionPremise
    case genreCollision
    case goalObstacleSetup

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .oneLine: return "One-Line Premise"
        case .shortParagraph: return "Short Paragraph"
        case .characterConcept: return "Character Concept"
        case .situationFragment: return "Situation Fragment"
        case .conflictFragment: return "Conflict Fragment"
        case .discovery: return "Discovery"
        case .worldConcept: return "World / Setting Concept"
        case .objectMechanismConcept: return "Object / Mechanism Concept"
        case .relationshipPremise: return "Relationship Premise"
        case .contradictionPremise: return "Contradiction Premise"
        case .genreCollision: return "Genre Collision"
        case .goalObstacleSetup: return "Goal / Obstacle Setup"
        }
    }
}

public enum SLPremisePreset: String, CaseIterable, Codable, Identifiable, Sendable {
    case normal
    case absurd
    case unhinged
    case dark
    case romance
    case adultThemes
    case genreCollision
    case anything
    case characterFocus
    case conflictFocus
    case worldbuilding

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .normal: return "Normal"
        case .absurd: return "Absurd"
        case .unhinged: return "Unhinged"
        case .dark: return "Dark"
        case .romance: return "Romance"
        case .adultThemes: return "Adult Themes"
        case .genreCollision: return "Genre Collision"
        case .anything: return "Anything"
        case .characterFocus: return "Character Focus"
        case .conflictFocus: return "Conflict Focus"
        case .worldbuilding: return "Worldbuilding"
        }
    }
}

public enum SLPremiseSlot: String, CaseIterable, Codable, Identifiable, Sendable {
    case character
    case location
    case goal
    case conflict
    case mechanism
    case twist
    case genre
    case tone

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .character: return "Character"
        case .location: return "Location"
        case .goal: return "Goal"
        case .conflict: return "Conflict"
        case .mechanism: return "Mechanism"
        case .twist: return "Twist"
        case .genre: return "Genre"
        case .tone: return "Tone"
        }
    }
}

public struct SLPremiseControls: Equatable, Codable, Sendable {
    public var preset: SLPremisePreset
    public var absurdity: Double
    public var coherence: Double
    public var novelty: Double
    public var complexity: Double
    public var conflict: Double
    public var darkness: Double
    public var romance: Double
    public var adultThemesEnabled: Bool
    public var selectedGenres: [String]
    public var characterTypeFilter: String
    public var length: SLOutputLength
    public var randomness: Double
    public var resultsCount: Int
    public var includeFactoryPack: Bool

    public init(
        preset: SLPremisePreset = .normal,
        absurdity: Double = 0.35,
        coherence: Double = 0.75,
        novelty: Double = 0.55,
        complexity: Double = 0.55,
        conflict: Double = 0.65,
        darkness: Double = 0.40,
        romance: Double = 0.20,
        adultThemesEnabled: Bool = false,
        selectedGenres: [String] = [],
        characterTypeFilter: String = "",
        length: SLOutputLength = .medium,
        randomness: Double = 0.50,
        resultsCount: Int = 4,
        includeFactoryPack: Bool = true
    ) {
        self.preset = preset
        self.absurdity = absurdity
        self.coherence = coherence
        self.novelty = novelty
        self.complexity = complexity
        self.conflict = conflict
        self.darkness = darkness
        self.romance = romance
        self.adultThemesEnabled = adultThemesEnabled
        self.selectedGenres = selectedGenres
        self.characterTypeFilter = characterTypeFilter
        self.length = length
        self.randomness = randomness
        self.resultsCount = resultsCount
        self.includeFactoryPack = includeFactoryPack
    }

    public static let normal = SLPremiseControls()

    public mutating func applyPreset(_ preset: SLPremisePreset) {
        self.preset = preset
        switch preset {
        case .normal:
            absurdity = 0.35; coherence = 0.75; novelty = 0.55; complexity = 0.55; conflict = 0.65; darkness = 0.40; romance = 0.20; randomness = 0.50
        case .absurd:
            absurdity = 0.85; coherence = 0.45; novelty = 0.88; complexity = 0.65; darkness = 0.35; randomness = 0.85
        case .unhinged:
            absurdity = 0.98; coherence = 0.25; novelty = 0.98; complexity = 0.85; conflict = 0.80; randomness = 0.98
        case .dark:
            absurdity = 0.40; coherence = 0.75; darkness = 0.95; conflict = 0.85; romance = 0.15
        case .romance:
            absurdity = 0.25; coherence = 0.80; romance = 0.95; conflict = 0.55; darkness = 0.25
        case .adultThemes:
            absurdity = 0.40; coherence = 0.72; romance = 0.75; darkness = 0.60; adultThemesEnabled = true
        case .genreCollision:
            absurdity = 0.65; coherence = 0.55; novelty = 0.90; complexity = 0.75; randomness = 0.75
        case .anything:
            absurdity = 0.60; coherence = 0.55; novelty = 0.75; randomness = 0.85
        case .characterFocus:
            coherence = 0.80; complexity = 0.60; conflict = 0.65; randomness = 0.45
        case .conflictFocus:
            coherence = 0.75; conflict = 0.95; complexity = 0.70; darkness = 0.60
        case .worldbuilding:
            coherence = 0.82; complexity = 0.85; novelty = 0.70; absurdity = 0.45
        }
    }
}

public struct SLPremiseRecord: Identifiable, Equatable, Codable, Sendable {
    public let id: String
    public var projectId: String?
    public var mode: SLPremiseMode
    public var outputType: SLPremiseOutputType
    public var seed: UInt64
    public var premiseText: String
    public var characterSlot: String
    public var locationSlot: String
    public var goalSlot: String
    public var conflictSlot: String
    public var mechanismSlot: String
    public var twistSlot: String
    public var genreSlot: String
    public var toneSlot: String
    public var lockedSlots: [SLPremiseSlot]
    public var componentPoolIds: [String]
    public var templateId: String
    public var tags: [String]
    public var isFavorite: Bool
    public var isSaved: Bool
    public var isRejected: Bool
    public var createdAt: Double

    public init(
        id: String = UUID().uuidString,
        projectId: String? = nil,
        mode: SLPremiseMode = .randomEverything,
        outputType: SLPremiseOutputType = .shortParagraph,
        seed: UInt64 = 0,
        premiseText: String = "",
        characterSlot: String = "",
        locationSlot: String = "",
        goalSlot: String = "",
        conflictSlot: String = "",
        mechanismSlot: String = "",
        twistSlot: String = "",
        genreSlot: String = "",
        toneSlot: String = "",
        lockedSlots: [SLPremiseSlot] = [],
        componentPoolIds: [String] = [],
        templateId: String = "default",
        tags: [String] = [],
        isFavorite: Bool = false,
        isSaved: Bool = false,
        isRejected: Bool = false,
        createdAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.projectId = projectId
        self.mode = mode
        self.outputType = outputType
        self.seed = seed
        self.premiseText = premiseText
        self.characterSlot = characterSlot
        self.locationSlot = locationSlot
        self.goalSlot = goalSlot
        self.conflictSlot = conflictSlot
        self.mechanismSlot = mechanismSlot
        self.twistSlot = twistSlot
        self.genreSlot = genreSlot
        self.toneSlot = toneSlot
        self.lockedSlots = lockedSlots
        self.componentPoolIds = componentPoolIds
        self.templateId = templateId
        self.tags = tags
        self.isFavorite = isFavorite
        self.isSaved = isSaved
        self.isRejected = isRejected
        self.createdAt = createdAt
    }

    public func value(for slot: SLPremiseSlot) -> String {
        switch slot {
        case .character: return characterSlot
        case .location: return locationSlot
        case .goal: return goalSlot
        case .conflict: return conflictSlot
        case .mechanism: return mechanismSlot
        case .twist: return twistSlot
        case .genre: return genreSlot
        case .tone: return toneSlot
        }
    }

    public mutating func setValue(_ value: String, for slot: SLPremiseSlot) {
        switch slot {
        case .character: characterSlot = value
        case .location: locationSlot = value
        case .goal: goalSlot = value
        case .conflict: conflictSlot = value
        case .mechanism: mechanismSlot = value
        case .twist: twistSlot = value
        case .genre: genreSlot = value
        case .tone: toneSlot = value
        }
    }

    public func isLocked(_ slot: SLPremiseSlot) -> Bool {
        lockedSlots.contains(slot)
    }
}

// MARK: - Engine 02 Advanced Models (Scene Skeleton, Sequence Chain, History & Continuity)

public enum SLSceneBeatPreset: Int, CaseIterable, Identifiable, Sendable {
    case three = 3
    case five = 5
    case seven = 7
    case nine = 9

    public var id: Int { rawValue }

    public var displayName: String { "\(rawValue) Beats" }
}

public struct SLSceneSkeletonBeat: Identifiable, Equatable, Codable, Sendable {
    public let id: String
    public var beatNumber: Int
    public var roleLabel: String
    public var title: String
    public var summary: String

    public init(
        id: String = UUID().uuidString,
        beatNumber: Int,
        roleLabel: String,
        title: String,
        summary: String
    ) {
        self.id = id
        self.beatNumber = beatNumber
        self.roleLabel = roleLabel
        self.title = title
        self.summary = summary
    }
}

public struct SLSequenceChainStep: Identifiable, Equatable, Codable, Sendable {
    public let id: String
    public var stepOrder: Int
    public var stageLabel: String
    public var title: String
    public var detail: String
    public var suggestedType: SLElementType

    public init(
        id: String = UUID().uuidString,
        stepOrder: Int,
        stageLabel: String,
        title: String,
        detail: String,
        suggestedType: SLElementType
    ) {
        self.id = id
        self.stepOrder = stepOrder
        self.stageLabel = stageLabel
        self.title = title
        self.detail = detail
        self.suggestedType = suggestedType
    }
}

public struct SLGenerationRecord: Identifiable, Equatable, Codable, Sendable {
    public let id: String
    public var projectId: String?
    public var engineSource: String
    public var modeName: String
    public var inputSummary: String
    public var outputTitle: String
    public var outputDetail: String
    public var seed: UInt64?
    public var isFavorite: Bool
    public var status: SLBranchStatus
    public var createdAt: Double

    public init(
        id: String = UUID().uuidString,
        projectId: String? = nil,
        engineSource: String,
        modeName: String,
        inputSummary: String,
        outputTitle: String,
        outputDetail: String,
        seed: UInt64? = nil,
        isFavorite: Bool = false,
        status: SLBranchStatus = .suggested,
        createdAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.projectId = projectId
        self.engineSource = engineSource
        self.modeName = modeName
        self.inputSummary = inputSummary
        self.outputTitle = outputTitle
        self.outputDetail = outputDetail
        self.seed = seed
        self.isFavorite = isFavorite
        self.status = status
        self.createdAt = createdAt
    }
}

public struct SLContinuitySnapshot: Equatable, Sendable {
    public struct CharacterStateEntry: Identifiable, Equatable, Sendable {
        public let id: String
        public let name: String
        public let locationName: String
        public let goalSummary: String
        public let knownNotes: String
    }

    public struct ObjectStateEntry: Identifiable, Equatable, Sendable {
        public let id: String
        public let name: String
        public let locationName: String
        public let ownerOrUser: String
    }

    public let characterStates: [CharacterStateEntry]
    public let objectStates: [ObjectStateEntry]
    public let openConflicts: [SLStoryElement]
    public let unresolvedBranches: [SLStoryElement]
    public let timelineElements: [SLStoryElement]
}
