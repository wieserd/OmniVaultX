import Foundation

public struct TagCategoryDefinition: Identifiable, Sendable {
    public let id: String
    public let displayName: String
    public let iconName: String
    public let isSingleSelect: Bool
    public let tags: [String]

    public init(id: String, displayName: String, iconName: String, isSingleSelect: Bool, tags: [String]) {
        self.id = id
        self.displayName = displayName
        self.iconName = iconName
        self.isSingleSelect = isSingleSelect
        self.tags = tags
    }
}

public enum WorkflowStage: String, CaseIterable, Identifiable, Codable, Sendable {
    case rework = "rework"
    case upscaling = "upscaling"
    case ready = "ready"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .rework: return "Rework"
        case .upscaling: return "Upscaling"
        case .ready: return "Ready"
        }
    }

    public var tag: String { rawValue }

    public var iconName: String {
        switch self {
        case .rework: return "exclamationmark.triangle.fill"
        case .upscaling: return "arrow.up.left.and.arrow.down.right"
        case .ready: return "checkmark.seal.fill"
        }
    }

    public var shortcutNumber: String {
        switch self {
        case .rework: return "1"
        case .upscaling: return "2"
        case .ready: return "3"
        }
    }

    public var toastTitle: String {
        switch self {
        case .rework: return "⚠️ Rework"
        case .upscaling: return "🌀 Upscaling"
        case .ready: return "✅ Ready"
        }
    }

    public static func stage(forTagName name: String) -> WorkflowStage? {
        let lower = name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if lower.contains("rework") { return .rework }
        if lower.contains("upscal") { return .upscaling }
        if lower.contains("ready") { return .ready }
        return nil
    }
}

public struct TagTaxonomy {
    public static let categories: [TagCategoryDefinition] = [
        TagCategoryDefinition(
            id: "pose",
            displayName: "Pose & Posture",
            iconName: "figure.stand",
            isSingleSelect: true,
            tags: [
                // Standing & Upright Postures
                "standing",
                "contrapposto",
                "hands on hips",
                "arms crossed",
                "back to camera",
                "looking over shoulder",
                "walking stance",
                "leaning against wall",
                "slouching",
                "erect posture",
                "heroic stance",
                "legs spread",

                // Sitting & Lounging
                "sitting",
                "cross-legged",
                "sitting on throne",
                "sitting on floor",
                "sitting on edge",
                "perched",
                "lounging",
                "legs dangling",
                "seiza",
                "side-saddle",
                "squatting",
                "asian squat",

                // Kneeling, Crouching & Ground
                "kneeling",
                "one knee kneeling",
                "on all fours",
                "crawling",
                "prostrate",
                "curled up",
                "fetal position",
                "crouching",
                "crouched ready",

                // Reclining & Lying
                "lying",
                "lying on back",
                "lying on stomach",
                "lying on side",
                "reclining",
                "sprawled",
                "sleeping pose",

                // Aerial & Inverted
                "floating",
                "levitating",
                "falling pose",
                "mid-air spin",
                "balancing",
                "diving",
                "inverted",
                "handstand"
            ]
        ),
        TagCategoryDefinition(
            id: "action",
            displayName: "Action & Movement",
            iconName: "figure.walk",
            isSingleSelect: true,
            tags: [
                // Locomotion & Agility
                "idle",
                "walking",
                "running",
                "sprinting",
                "striding",
                "sneaking",
                "creeping",
                "jumping",
                "leaping",
                "climbing",
                "vaulting",
                "falling",
                "stumbling",
                "landing",
                "flying",
                "swimming",

                // Combat & Martial Arts
                "combat",
                "fighting",
                "action shot",
                "punching",
                "kicking",
                "blocking",
                "parrying",
                "dodging",
                "grappling",
                "sword swing",
                "aiming weapon",
                "firing gun",
                "reloading",
                "drawing weapon",
                "sheathing weapon",
                "throwing",
                "striking",
                "defensive stance",

                // Magic & Powers
                "casting",
                "summoning",
                "channeling energy",
                "powering up",
                "aura flare",
                "conjuring",
                "teleporting",

                // Interaction & Gestures
                "talking",
                "dialogue",
                "speaking",
                "whispering",
                "shouting",
                "yelling",
                "eating",
                "drinking",
                "reading",
                "writing",
                "typing",
                "holding object",
                "reaching out",
                "pointing",
                "beckoning",
                "waving",
                "hugging",
                "embracing",
                "carrying",
                "pushing",
                "pulling"
            ]
        ),
        TagCategoryDefinition(
            id: "emotion",
            displayName: "Emotion & Expression",
            iconName: "face.smiling",
            isSingleSelect: true,
            tags: [
                // Positive & Playful
                "happy",
                "cheerful",
                "smiling",
                "grinning",
                "beaming",
                "smirking",
                "laughing",
                "chuckling",
                "giggling",
                "playful",
                "winking",
                "excited",
                "ecstatic",
                "flirty",
                "teasing",
                "loving",
                "affectionate",
                "relieved",

                // Anger & Hostility
                "angry",
                "furious",
                "enraged",
                "glaring",
                "scowling",
                "pouting",
                "disgusted",
                "repulsed",
                "sneering",
                "annoyed",
                "irritated",
                "jealous",
                "hateful",
                "vindictive",

                // Sorrow & Vulnerability
                "sad",
                "depressed",
                "crying",
                "tears streaming",
                "sobbing",
                "grieving",
                "heartbroken",
                "hopeless",
                "despair",
                "pained",
                "exhausted",
                "defeated",

                // Fear & Shock
                "fearful",
                "terrified",
                "panicked",
                "horrified",
                "shocked",
                "stunned",
                "nervous",
                "anxious",
                "apprehensive",
                "paranoid",
                "shaking",

                // Stoic & Introspective
                "neutral",
                "serious",
                "stoic",
                "expressionless",
                "pensive",
                "thoughtful",
                "confused",
                "skeptical",
                "bored",
                "tired",
                "sleepy",
                "blushing",
                "embarrassed",
                "flustered",
                "hypnotized",
                "dazed",
                "smug"
            ]
        ),
        TagCategoryDefinition(
            id: "camera",
            displayName: "Camera & Framing",
            iconName: "camera.viewfinder",
            isSingleSelect: true,
            tags: [
                // Shot Distance & Framing
                "extreme close-up",
                "close-up",
                "portrait",
                "bust shot",
                "upper body",
                "medium shot",
                "cowboy shot",
                "full body",
                "wide shot",
                "extreme wide shot",
                "panoramic",
                "establishing shot",
                "macro",

                // Composition & Lens
                "depth of field",
                "bokeh",
                "fisheye lens",
                "wide-angle lens",
                "telephoto",
                "cinematic framing",
                "split screen",
                "silhouette shot",
                "rule of thirds",
                "dynamic foreshortening"
            ]
        ),
        TagCategoryDefinition(
            id: "camera_angle",
            displayName: "Camera Angle",
            iconName: "angle",
            isSingleSelect: true,
            tags: [
                "eye level",
                "low angle",
                "worm's-eye view",
                "high angle",
                "bird's-eye view",
                "top-down",
                "dutch angle",
                "tilted view",
                "over-the-shoulder",
                "point of view",
                "first-person pov",
                "front view",
                "three-quarter view",
                "profile",
                "side view",
                "back view",
                "rear view",
                "isometric"
            ]
        ),
        TagCategoryDefinition(
            id: "format",
            displayName: "Page Format",
            iconName: "rectangle.portrait.on.rectangle.portrait",
            isSingleSelect: true,
            tags: [
                "full page",
                "splash page",
                "double-page spread",
                "half page",
                "quarter page",
                "comic panel",
                "multi-panel",
                "inset panel",
                "title page",
                "chapter cover",
                "cover illustration",
                "back cover",
                "pin-up",
                "end page"
            ]
        ),
        TagCategoryDefinition(
            id: "clothing",
            displayName: "Clothing & Gear",
            iconName: "tshirt",
            isSingleSelect: false,
            tags: [
                // Modern & Casual
                "casual",
                "t-shirt",
                "hoodie",
                "jeans",
                "jacket",
                "leather jacket",
                "trench coat",
                "suit",
                "blazer",
                "dress shirt",
                "skirt",
                "mini skirt",
                "dress",
                "sundress",
                "evening gown",
                "cocktail dress",
                "swimwear",
                "bikini",
                "one-piece swimsuit",
                "sleepwear",
                "pajamas",
                "robe",
                "bathrobe",

                // Armor & Combat Attire
                "armor",
                "plate armor",
                "chainmail",
                "leather armor",
                "gauntlets",
                "greaves",
                "pauldrons",
                "breastplate",
                "helmet",
                "visor",
                "cape",
                "cloak",
                "hood",
                "combat vest",
                "tactical gear",
                "camo uniform",
                "military uniform",
                "ninja gear",
                "kimono",
                "yukata",
                "hanfu",
                "wizard robes",
                "monk robes",

                // Footwear, Fetish & Accessories
                "leather harness",
                "fishnets",
                "choker",
                "collar",
                "corset",
                "thigh-highs",
                "stockings",
                "gloves",
                "fingerless gloves",
                "long gloves",
                "boots",
                "combat boots",
                "high heels",
                "sneakers",
                "sandals",
                "goggles",
                "belt pouch",
                "bandolier",
                "holster",
                "scabbard"
            ]
        ),
        TagCategoryDefinition(
            id: "character",
            displayName: "Character Traits",
            iconName: "person.crop.circle",
            isSingleSelect: false,
            tags: [
                // Mythological & Beast Anatomy
                "demon",
                "horns",
                "curled horns",
                "demon horns",
                "dragon horns",
                "halo",
                "angel halo",
                "corrupted halo",
                "wings",
                "feathered wings",
                "bat wings",
                "dragon wings",
                "fairy wings",
                "tail",
                "demon tail",
                "cat tail",
                "fox tail",
                "dragon tail",
                "wolf tail",
                "pig tail",
                "curled tail",
                "pointed ears",
                "elf ears",
                "animal ears",
                "pig ears",
                "fangs",
                "sharp teeth",
                "tusks",
                "boar tusks",
                "pig snout",
                "claws",
                "talons",
                "scales",
                "fur",
                "feathers",

                // Facial & Body Markers
                "scars",
                "facial scar",
                "battle scars",
                "tattoos",
                "tribal tattoos",
                "runic marks",
                "magical markings",
                "freckles",
                "beauty mark",
                "piercings",
                "ear piercings",
                "lip piercing",
                "nose ring",
                "tongue piercing",
                "navel piercing",
                "eyepatch",
                "mask",
                "gas mask",
                "kitsune mask",
                "half mask",
                "veil",

                // Physique & Cybernetics
                "muscular build",
                "athletic build",
                "slender build",
                "curvy build",
                "petite",
                "tall stature",
                "cybernetic arm",
                "cybernetic eye",
                "bionic leg",
                "prosthetic",
                "glowing eyes",
                "heterochromia"
            ]
        ),
        TagCategoryDefinition(
            id: "context",
            displayName: "Context & Setting",
            iconName: "building.2",
            isSingleSelect: false,
            tags: [
                // Genre & World
                "cyberpunk",
                "steampunk",
                "sci-fi",
                "space station",
                "spaceship interior",
                "high fantasy",
                "dark fantasy",
                "post-apocalyptic",
                "modern urban",
                "victorian",
                "gothic",
                "feudal japan",
                "ancient temple",

                // Architecture & Specific Locations
                "dungeon",
                "castle",
                "throne room",
                "dark industrial",
                "factory",
                "laboratory",
                "chains",
                "neon city street",
                "alleyway",
                "rooftop",
                "bar",
                "tavern",
                "bedroom",
                "living room",
                "office",
                "classroom",
                "ruins",
                "cathedral",
                "arena",
                "battlefield",

                // Nature & Environments
                "forest",
                "enchanted woods",
                "mountains",
                "cliff edge",
                "canyon",
                "desert",
                "ocean",
                "beach",
                "cave",
                "underground cavern",
                "waterfall",
                "garden",
                "snowy landscape",

                // Time, Weather & Lighting Atmosphere
                "day",
                "morning",
                "golden hour",
                "sunset",
                "dusk",
                "night",
                "midnight",
                "moonlight",
                "cloudy",
                "foggy",
                "mist",
                "rain",
                "heavy rain",
                "thunderstorm",
                "lightning",
                "snow",
                "blizzard",
                "sandstorm",
                "fire",
                "smoke",
                "embers",
                "neon",
                "neon lighting",
                "dramatic shadows",
                "candlelight",
                "god rays",
                "interior",
                "exterior"
            ]
        ),
        TagCategoryDefinition(
            id: "objects",
            displayName: "Objects & Props",
            iconName: "cube.fill",
            isSingleSelect: false,
            tags: [
                // Food & Drinks
                "burger",
                "fries",
                "pizza",
                "sandwich",
                "steak",
                "cake",
                "donut",
                "ice cream",
                "coffee cup",
                "mug",
                "bottle",
                "wine glass",
                "beer glass",
                "milkshake",
                "plate",
                "food tray",

                // Industrial, Machinery & Tech
                "machine",
                "machinery",
                "tubes",
                "hoses",
                "pipes",
                "cables",
                "wires",
                "gears",
                "conveyor belt",
                "control panel",
                "console",
                "monitor",
                "computer screen",
                "keyboard",
                "tank",
                "vat",
                "pressure gauge",
                "lever",
                "valve",
                "piston",
                "robotic arm",
                "crate",
                "barrel",
                "industrial fan",

                // Furniture & Fixtures
                "bench",
                "chair",
                "office chair",
                "stool",
                "table",
                "desk",
                "couch",
                "bed",
                "throne",
                "cage",
                "locker",
                "bookshelf",
                "shelf",
                "cabinet",
                "mirror",
                "door",
                "window",
                "lamp",

                // Office, Everyday & Story Props
                "clipboard",
                "stamp",
                "paperwork",
                "folder",
                "notebook",
                "book",
                "newspaper",
                "pen",
                "smartphone",
                "phone",
                "camera",
                "keys",
                "bag",
                "backpack",
                "briefcase",
                "suitcase",
                "syringe",
                "medical kit",
                "lantern",
                "torch",
                "sword",
                "gun"
            ]
        ),
        TagCategoryDefinition(
            id: "adult",
            displayName: "Adult (18+)",
            iconName: "flame.fill",
            isSingleSelect: false,
            tags: [
                // Sexual Acts & Oral
                "blowjob",
                "anal",
                "vaginal",
                "cunnilingus",
                "fellatio",
                "deepthroat",
                "handjob",
                "fingering",
                "titfuck",
                "paizuri",
                "oral",
                "rimming",
                "pegging",
                "masturbation",

                // Positions
                "missionary",
                "doggystyle",
                "cowgirl",
                "reverse cowgirl",
                "mating press",
                "legs spread",
                "standing sex",
                "spoons sex",
                "against wall",
                "bent over",
                "lifted",

                // Climax & Fluids
                "creampie",
                "cumshot",
                "facial",
                "cum on body",
                "cum in mouth",
                "swallowing",
                "squirt",
                "dripping",
                "messy",

                // Group & Multi-partner
                "threesome",
                "gangbang",
                "orgy",
                "double penetration",
                "group sex",
                "gloryhole",

                // Kink, Fetish & BDSM
                "bondage",
                "shibari",
                "bdsm",
                "spanking",
                "collared",
                "leash",
                "blindfolded",
                "gagged",
                "handcuffed",
                "choking",
                "domination",
                "submission",
                "femdom",
                "maledom",
                "latex",
                "leather gear",
                "petplay",
                "humiliation",
                "teasing",
                "denial",

                // Nudity & Exposure
                "nude",
                "topless",
                "bottomless",
                "lingerie",
                "erotic",
                "stripping",
                "undressing",
                "see-through",
                "ahegao",
                "sensual",
                "aftercare"
            ]
        ),
        TagCategoryDefinition(
            id: "workflow",
            displayName: "Production Workflow",
            iconName: "gearshape.arrow.triangle.2.circlepath",
            isSingleSelect: true,
            tags: [
                "rework",
                "rework required",
                "needs rework",
                "upscaling",
                "upscaling required",
                "needs upscaling",
                "ready",
                "ready for use",
                "production ready"
            ]
        ),
        TagCategoryDefinition(
            id: "custom",
            displayName: "Custom & Production",
            iconName: "tag",
            isSingleSelect: false,
            tags: [
                "reference",
                "reference sheet",
                "character turnaround",
                "expression sheet",
                "costume sheet",
                "hero",
                "hero shot",
                "villain",
                "villain shot",
                "concept sketch",
                "chibi"
            ]
        ),
        TagCategoryDefinition(
            id: "combination",
            displayName: "Compound & Matrix Combinations",
            iconName: "point.3.connected.trianglepath.dotted",
            isSingleSelect: false,
            tags: []
        )
    ]

    public static func category(forCategoryId id: String) -> TagCategoryDefinition? {
        categories.first(where: { $0.id.lowercased() == id.lowercased() })
    }

    public static func category(forTagName name: String) -> TagCategoryDefinition? {
        let lower = name.lowercased()
        return categories.first(where: { cat in
            cat.tags.contains(where: { $0.lowercased() == lower })
        })
    }

    public static func isSingleSelect(categoryId: String) -> Bool {
        category(forCategoryId: categoryId)?.isSingleSelect ?? false
    }

    public static var allCanonicalTags: [(name: String, categoryId: String)] {
        var result: [(name: String, categoryId: String)] = []
        for cat in categories {
            for tag in cat.tags {
                result.append((name: tag, categoryId: cat.id))
            }
        }
        return result
    }
}
