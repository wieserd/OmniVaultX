import Foundation

// MARK: - SceneLab Element Pools (Shared across Engine 01 & Engine 02)

public enum SLPoolCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    // Premise & General Pools
    case characterArchetype
    case speciesDescriptor
    case occupationRole
    case locationEnvironment
    case genreConvention
    case themeMotif
    case goalMotivation
    case conflictAntagonist
    case objectTool
    case mechanismSystem
    case eventIncident
    case conditionConstraint
    case relationship
    case twistRevelation
    case activity
    case toneDescriptor
    case obstacle
    case discovery
    // Factory Setting Pack
    case factoryLocation
    case cableTentacleMechanism
    case tubePumpSystem
    case breedingIncubation
    // User Extensible
    case custom

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .characterArchetype: return "Characters & Archetypes"
        case .speciesDescriptor: return "Species & Form"
        case .occupationRole: return "Occupations & Roles"
        case .locationEnvironment: return "General Locations"
        case .genreConvention: return "Genres & Conventions"
        case .themeMotif: return "Themes & Motifs"
        case .goalMotivation: return "Goals & Motivations"
        case .conflictAntagonist: return "Conflicts & Opposition"
        case .objectTool: return "Objects & Tools"
        case .mechanismSystem: return "Machinery & Systems"
        case .eventIncident: return "Events & Incidents"
        case .conditionConstraint: return "Conditions & Constraints"
        case .relationship: return "Relationships"
        case .twistRevelation: return "Twists & Revelations"
        case .activity: return "Activities"
        case .toneDescriptor: return "Tone Descriptors"
        case .obstacle: return "Obstacles"
        case .discovery: return "Discoveries"
        case .factoryLocation: return "Factory: Locations (37)"
        case .cableTentacleMechanism: return "Factory: Cables & Tentacles"
        case .tubePumpSystem: return "Factory: Tubes & Pumps"
        case .breedingIncubation: return "Factory: Breeding & Incubation"
        case .custom: return "Custom Category"
        }
    }

    public var groupName: String {
        switch self {
        case .factoryLocation, .cableTentacleMechanism, .tubePumpSystem, .breedingIncubation:
            return "Factory Setting Pack"
        case .obstacle, .discovery, .eventIncident, .goalMotivation, .conflictAntagonist, .objectTool, .mechanismSystem, .occupationRole:
            return "Structure & Plot"
        default:
            return "Premise & General"
        }
    }

    public var suggestedElementType: SLElementType {
        switch self {
        case .characterArchetype, .speciesDescriptor, .occupationRole: return .character
        case .locationEnvironment, .factoryLocation: return .location
        case .genreConvention, .toneDescriptor, .custom: return .concept
        case .themeMotif: return .motif
        case .goalMotivation: return .goal
        case .conflictAntagonist, .obstacle: return .conflict
        case .objectTool: return .object
        case .mechanismSystem, .cableTentacleMechanism, .tubePumpSystem, .breedingIncubation: return .mechanism
        case .eventIncident, .discovery, .twistRevelation: return .event
        case .conditionConstraint: return .constraint
        case .relationship: return .relationship
        case .activity: return .activity
        }
    }
}

public struct SLPoolItem: Identifiable, Equatable, Codable, Sendable {
    public let id: String
    public var category: SLPoolCategory
    public var text: String
    public var tags: [String]
    public var weight: Double
    public var compatibilityTags: [String]
    public var exclusions: [String]
    public var isBuiltIn: Bool
    public var isExcluded: Bool
    public var isFavorite: Bool
    public var isAdultThemed: Bool
    public var createdAt: Double

    public init(
        id: String,
        category: SLPoolCategory,
        text: String,
        tags: [String] = [],
        weight: Double = 1.0,
        compatibilityTags: [String] = [],
        exclusions: [String] = [],
        isBuiltIn: Bool = true,
        isExcluded: Bool = false,
        isFavorite: Bool = false,
        isAdultThemed: Bool = false,
        createdAt: Double = 0
    ) {
        self.id = id
        self.category = category
        self.text = text
        self.tags = tags
        self.weight = weight
        self.compatibilityTags = compatibilityTags
        self.exclusions = exclusions
        self.isBuiltIn = isBuiltIn
        self.isExcluded = isExcluded
        self.isFavorite = isFavorite
        self.isAdultThemed = isAdultThemed
        self.createdAt = createdAt
    }
}

public struct SLPoolExportBundle: Codable, Sendable {
    public var schemaVersion: String
    public var exportedAt: Double
    public var items: [SLPoolItem]

    public init(
        schemaVersion: String = "scenelab.pools.v1",
        exportedAt: Double = Date().timeIntervalSince1970,
        items: [SLPoolItem]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.items = items
    }
}

// MARK: - Curated Built-In Catalog

public enum SLBuiltInPools {

    public static let all: [SLPoolItem] = buildAll()

    public static func mergedCatalog(customAndOverrides: [SLPoolItem]) -> [SLPoolItem] {
        var byId = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
        var orderedIds = all.map(\.id)
        for item in customAndOverrides {
            if byId[item.id] == nil {
                orderedIds.append(item.id)
            }
            byId[item.id] = item
        }
        return orderedIds.compactMap { byId[$0] }
    }

    private static func makeItems(
        category: SLPoolCategory,
        prefix: String,
        entries: [String],
        tags: [String] = [],
        compat: [String] = [],
        adult: Bool = false
    ) -> [SLPoolItem] {
        entries.enumerated().map { idx, text in
            SLPoolItem(
                id: "builtin::\(prefix)::\(idx)",
                category: category,
                text: text,
                tags: tags,
                weight: 1.0,
                compatibilityTags: compat,
                exclusions: [],
                isBuiltIn: true,
                isExcluded: false,
                isFavorite: false,
                isAdultThemed: adult,
                createdAt: 0
            )
        }
    }

    private static func buildAll() -> [SLPoolItem] {
        var result: [SLPoolItem] = []

        // 1. Factory Locations (all 37 from Structure Builder Spec Section 6)
        result += makeItems(
            category: .factoryLocation,
            prefix: "facloc",
            entries: [
                "Engineering", "Machine Room", "Cable Room", "Tube Facility",
                "Breeding Facility", "Egg Room", "Laboratory", "Genetics Lab",
                "Production Floor", "Quality Control", "Storage", "Cold Storage",
                "Waste Processing", "Power Station", "Control Center", "Security Center",
                "Medical Station", "Decontamination", "Employee Facilities", "Office Sector",
                "Loading Dock", "Transport Sector", "Observation Room", "Prototype Chamber",
                "Restricted Sector", "Underground Sector", "Maintenance Tunnels", "Ventilation System",
                "Wastewater Facility", "Server Room", "Archive", "Security Checkpoint",
                "Reception", "Testing Arena", "Emergency Shelter", "Rooftop", "Basement"
            ],
            tags: ["factory", "industrial", "room"],
            compat: ["industrial", "sci-fi", "horror"]
        )

        // 2. Machinery Categories (all 14 from Spec Section 7)
        result += makeItems(
            category: .mechanismSystem,
            prefix: "mach",
            entries: [
                "Mechanical gear and piston press",
                "Hydraulic pump and pressure arm assembly",
                "Pneumatic valve and compressed-air manifold",
                "Electrical circuit-breaker and high-voltage grid",
                "Robotic manipulator arm station",
                "Conveyor belt and automated cargo lift",
                "Sensor array and motion-tracking scanner bay",
                "Central control panel and automated override unit",
                "Experimental biological containment system",
                "Semi-autonomous adaptive processing rig",
                "Overloaded fail-safe and faulty relay housing",
                "Containment lock and biometric security gate",
                "Adaptive feedback machinery that alters output dynamically",
                "Unlisted experimental prototype apparatus"
            ],
            tags: ["machinery", "system", "factory"],
            compat: ["industrial", "sci-fi"]
        )

        // 3. Cable / Tentacle-like Mechanisms (all 15)
        result += makeItems(
            category: .cableTentacleMechanism,
            prefix: "cable",
            entries: [
                "Flexible overhead cables", "Autonomous routing cables", "Sensor-tipped cables",
                "Articulated manipulator cables", "Organic-looking conduit bundles",
                "Multi-jointed overhead manipulators", "Tangled cable nests",
                "Bundled power-and-signal harnesses", "Retractable ceiling cables",
                "Frayed sparking cables", "Motion-reactive cables", "Telemetry control cables",
                "Restraining containment cables", "Experimental prototype cables",
                "Rhythmic living-like conduit systems"
            ],
            tags: ["factory", "motif", "cables"],
            compat: ["industrial", "body-horror", "sci-fi"]
        )

        // 4. Tube & Pump Systems (all 15)
        result += makeItems(
            category: .tubePumpSystem,
            prefix: "tube",
            entries: [
                "Pressurized fluid transport tubes", "Pneumatic vacuum dispatch tubes",
                "High-pressure feeder pipes", "Glass collection and holding tanks",
                "Synchronized peristaltic pump networks", "Warm flexible delivery tubing",
                "Crystal-clear transparent conduits", "Heavy opaque insulated pipes",
                "Four-way rotary tube junctions", "Leaking hairline valve fractures",
                "Self-sealing automated hose couplings", "Steam-flush cleaning lines",
                "Thermal-regulated nutrient tubes", "Prototype siphoning lines",
                "Inline flow-rate monitoring manifolds"
            ],
            tags: ["factory", "motif", "tubes"],
            compat: ["industrial", "sci-fi"]
        )

        // 5. Breeding & Incubation Sector (all 15)
        result += makeItems(
            category: .breedingIncubation,
            prefix: "breed",
            entries: [
                "Tiered climate-controlled incubation racks", "Automated egg grading and storage bays",
                "Precision thermal and humidity regulators", "Vitals and heartbeat telemetry monitors",
                "Robotic timed feeding and care dispensers", "Quarantined failed-incubation chamber",
                "Anomalous rapid-growth specimen pod", "Sealed restricted lineage ledger",
                "Night-shift biological research crew", "Automated waste-flush maintenance lines",
                "Insulated specimen transport canisters", "Unmarked experimental gestation rigs",
                "Rigid 24-hour quota production schedules", "Random batch quality-control audits",
                "Pressurized quarantine airlock controls"
            ],
            tags: ["factory", "biological", "incubation"],
            compat: ["industrial", "speculative"]
        )

        // 6. Character Roles (all 21)
        result += makeItems(
            category: .occupationRole,
            prefix: "role",
            entries: [
                "Engineer", "Technician", "Scientist", "Shift Supervisor", "Security Officer",
                "Floor Worker", "Maintenance Cleaner", "Administrator", "Medical Officer",
                "Researcher", "Cargo Courier", "Safety Inspector", "Internal Saboteur",
                "Secret Whistleblower", "Rival Operator", "First-Day Recruit", "Exhausted Veteran",
                "System Monitor AI", "Unlisted Intruder", "Escaped Test Subject", "Freelance Fixer"
            ],
            tags: ["role", "cast"]
        )

        // 7. Characters & Archetypes
        result += makeItems(
            category: .characterArchetype,
            prefix: "char",
            entries: [
                "Disillusioned Inspector", "Pragmatic Night-Shift Mechanic", "Fiercely Loyal Bodyguard",
                "Curious Archivist", "Ambitious Junior Researcher", "Secretive Caretaker",
                "Reluctant Outsider", "Burnt-Out Courier", "Rule-Bound Gatekeeper",
                "Charming Black-Market Supplier", "Overworked Diner Owner", "Runaway Heir"
            ],
            tags: ["character"]
        )

        // 8. Species / Character Form Descriptors
        result += makeItems(
            category: .speciesDescriptor,
            prefix: "spec",
            entries: [
                "Human", "Anthro Swine", "Ancient Dragon", "Bio-Engineered Hybrid",
                "Synthetic Android", "Avian Courier", "Feline Investigator", "Reptilian Engineer",
                "Masked Automaton", "Half-Organic Cyborg", "Nocturnal Chimera"
            ],
            tags: ["species", "form"]
        )

        // 9. General Locations
        result += makeItems(
            category: .locationEnvironment,
            prefix: "loc",
            entries: [
                "Lakeside Burger Stand at Dusk", "Rain-Slicked Cargo Alley", "Underground Archive Vault",
                "Fog-Bound Harbor Pier", "24-Hour Highway Diner", "Overgrown Greenhouse Dome",
                "High-Altitude Observatory", "Flooded Subway Concourse", "Quiet Border Customs Post",
                "Glass Atrium Above the City", "Remote Lighthouse Relay", "Derelict Foundry Floor"
            ],
            tags: ["location"]
        )

        // 10. Genres
        result += makeItems(
            category: .genreConvention,
            prefix: "genre",
            entries: [
                "Industrial Sci-Fi", "Noir Mystery", "Urban Fantasy", "Psychological Thriller",
                "Speculative Horror", "Character-Driven Romance", "Surreal Absurdism",
                "Corporate Espionage", "Cozy Magical Realism", "Survival Drama"
            ],
            tags: ["genre"]
        )

        // 11. Themes & Motifs
        result += makeItems(
            category: .themeMotif,
            prefix: "motif",
            entries: [
                "Tubes & Conduits (flow, dependency, control)",
                "Locked Doors & Spare Keys",
                "Flickering Warning Gauges",
                "Missing Signatures on Paperwork",
                "Borrowed Uniforms & Stolen Badges",
                "Warm Condensation on Cold Metal",
                "A Melted Clock Still Ticking",
                "Reflected Silhouettes in Glass",
                "Rhythmic Distant Thumping",
                "Color-Coded Wires Following Characters"
            ],
            tags: ["motif", "theme"]
        )

        // 12. Goals (all 20 from Structure Builder Section 8)
        result += makeItems(
            category: .goalMotivation,
            prefix: "goal",
            entries: [
                "Repair a failing critical machine", "Find a missing colleague before lockdown",
                "Escape a sealed lower sector", "Obtain restricted security clearance",
                "Discover the machine's true purpose", "Complete a volatile experiment",
                "Shut down hazardous production", "Restart stalled life-support lines",
                "Retrieve a hidden physical ledger", "Protect a vulnerable witness",
                "Conceal damaging evidence", "Investigate an anomalous shift incident",
                "Reverse-engineer an undocumented system", "Prevent a structural meltdown",
                "Reach the upper command deck", "Extract buried personal records",
                "Settle an escalating rivalry", "Survive until dawn relief arrives",
                "Fulfill an impossible quota", "Cross the sector undetected"
            ],
            tags: ["goal"]
        )

        // 13. Conflict Types & Oppositions (10+ from Section 8)
        result += makeItems(
            category: .conflictAntagonist,
            prefix: "conf",
            entries: [
                "Character vs Machine: automated cycle overrides manual safety",
                "Character vs Character: two insiders fight over the same key",
                "Character vs Institution: strict quota penalizes stopping production",
                "Character vs Environment: rising heat and toxic vapor seal the room",
                "Character vs Time: decontamination purge triggers in four minutes",
                "Character vs Information: critical blueprints were deliberately altered",
                "Character vs Goal: completing the mission harms an innocent bystander",
                "Character vs System: facility architecture seals behind every threshold",
                "Character vs Self: loyalty clashes with self-preservation",
                "Character vs Consequence: fixing one sector destabilizes another"
            ],
            tags: ["conflict"]
        )

        // 14. Obstacles (all 23 from Spec Section 8)
        result += makeItems(
            category: .obstacle,
            prefix: "obst",
            entries: [
                "Locked bulkhead door", "Missing physical override key", "Revoked access credentials",
                "Damaged relay hardware", "Contradictory maintenance instructions", "Unpredictable machine cycle",
                "Unexpected night-shift witness", "Redacted technical file", "Depleted coolant reserve",
                "Countdown timer pressure", "Collapsed service walkway", "Incompatible hose coupling",
                "Thick chemical steam leak", "Sudden shift-change alarm", "Conflicting orders from command",
                "Hidden biometric requirement", "Cut intercom line", "Misread pressure gauge",
                "Critical spare part shortage", "Unscheduled lockdown sweep", "Tight biometric checkpoint",
                "Mislabeled valve junction", "Grid brownout flickering power"
            ],
            tags: ["obstacle"]
        )

        // 15. Discoveries (all 17 from Spec Section 8)
        result += makeItems(
            category: .discovery,
            prefix: "disc",
            entries: [
                "Hidden observation room behind shelving", "Unlisted secondary machine in sub-basement",
                "Secret off-books production line", "Altered schematic blueprint",
                "Torn pages removed from shift logbook", "Contradictory inspection records",
                "Unexpected living prototype", "Unidentified organic specimen",
                "Mystery off-world supplier manifest", "Previously sealed accident archive",
                "Reprogrammed control sequence", "Silent conspiracy among floor leads",
                "Anomalous warm output canister", "Buried ten-year-old incident report",
                "Forged safety clearance certificate", "Handwritten emergency override note",
                "Hidden shared conduit linking rival wings"
            ],
            tags: ["discovery"]
        )

        // 16. Events (all 25 from Spec Section 8)
        result += makeItems(
            category: .eventIncident,
            prefix: "evt",
            entries: [
                "Sudden mechanical malfunction", "Thermal pressure overload", "Sector-wide blackout",
                "Emergency bulkhead lockdown", "High-decibel containment alarm", "Surprise corporate inspection",
                "Industrial spill accident", "Unexpected room discovery", "Late-night equipment theft",
                "Deliberate line sabotage", "Desperate sector escape", "Stranger's unannounced arrival",
                "Forced sector evacuation", "Sudden emergency shutdown", "Uncommanded system restart",
                "Critical radio miscommunication", "Bio-seal contamination breach", "Sensor failure cascade",
                "Unexplained anomalous output", "Vanishing shift records", "Unauthorized door override",
                "Collapsed test run", "Manual command override", "Flickering power restoration",
                "Automated purge protocol"
            ],
            tags: ["event"]
        )

        // 17. Objects (all 19 from Spec Section 8)
        result += makeItems(
            category: .objectTool,
            prefix: "obj",
            entries: [
                "Scratched security keycard", "Folded schematic blueprint", "Heavy torque wrench",
                "Unlabeled valve component", "Sealed glass sample vial", "Reinforced specimen canister",
                "Stained shift logbook", "Portable motion sensor", "Master breaker switch",
                "Warm humming prototype", "Broken handheld scanner", "Stamped confidential dossier",
                "Borrowed maintenance jumpsuit", "Short-range encrypted radio", "Peeling hazard label",
                "Grease-stained spare fuse", "Unidentified brass artifact", "Locked wall control terminal",
                "Freshly printed lab test strip"
            ],
            tags: ["object"]
        )

        // 18. Conditions & Constraints
        result += makeItems(
            category: .conditionConstraint,
            prefix: "cond",
            entries: [
                "Must remain quiet near acoustic sensors",
                "Two operators required simultaneously",
                "Exit seals permanently once cycle begins",
                "Power drops every odd hour for thirty seconds",
                "No firearms or open flames permitted",
                "Masks mandatory past the yellow airlock"
            ],
            tags: ["condition"]
        )

        // 19. Relationships
        result += makeItems(
            category: .relationship,
            prefix: "rel",
            entries: [
                "Estranged former partners forced onto the same shift",
                "Protector and reluctant dependent",
                "Inspector and guarded facility veteran",
                "Competitors quietly sabotaging each other's metrics",
                "Conspirators bound by a shared past mistake",
                "Mentor hiding a secret from an eager apprentice"
            ],
            tags: ["relationship"]
        )

        // 20. Twists & Revelations
        result += makeItems(
            category: .twistRevelation,
            prefix: "twist",
            entries: [
                "The threatening machine was actually keeping the protagonist alive",
                "The missing insider designed the trap voluntarily",
                "Both rival wings report to the exact same hidden client",
                "The protagonist was sent as a replacement component, not a savior",
                "The malfunction happens on purpose once a month to hide something bigger",
                "The harmless bystander holds the master override code"
            ],
            tags: ["twist"]
        )

        // 21. Activities
        result += makeItems(
            category: .activity,
            prefix: "act",
            entries: [
                "Calibrating pressure gauges", "Smuggling supplies past security",
                "Tracing warm pipes through crawlspaces", "Decoding altered shift rosters",
                "Negotiating quiet favors in the breakroom", "Patching a ruptured conduit under time pressure"
            ],
            tags: ["activity"]
        )

        // 22. Tone Descriptors
        result += makeItems(
            category: .toneDescriptor,
            prefix: "tone",
            entries: [
                "Claustrophobic & Tense", "Wry & Deadpan", "Eerie & Hushed",
                "Frenetic & Chaotic", "Melancholic & Intimate", "Absurd & Off-Kilter",
                "Clinical yet Unsettling"
            ],
            tags: ["tone"]
        )

        // 23. Adult-Themed Tension / Mature Story Elements (non-graphic, gated behind adultThemesEnabled toggle)
        result += makeItems(
            category: .relationship,
            prefix: "adult_rel",
            entries: [
                "Charged illicit affair crossing strict facility hierarchy",
                "Mutual physical obsession hidden beneath professional hostility",
                "Compromising blackmail involving a private encounter in restricted quarters",
                "Vulnerable late-night confession fueled by captivity and mutual need"
            ],
            tags: ["adult", "tension", "intimacy"],
            compat: ["romance", "adult", "dark"],
            adult: true
        )
        result += makeItems(
            category: .conditionConstraint,
            prefix: "adult_cond",
            entries: [
                "Strict fraternization ban enforced by biometric proximity logs",
                "High-stakes sensory deprivation and physical restraint test protocol",
                "Secret nocturnal rendezvous inside the off-duty thermal sector"
            ],
            tags: ["adult", "constraint"],
            compat: ["adult", "romance", "dark"],
            adult: true
        )

        return result
    }
}
