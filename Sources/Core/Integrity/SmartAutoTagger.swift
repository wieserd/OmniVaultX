import Foundation

public struct AutoTagMatch: Sendable {
    public let matchedTags: [String]
    public let matchedCharacterId: String?
    public let matchedCharacterName: String?
    public let reasons: [String: String]

    public var isEmpty: Bool {
        matchedTags.isEmpty && matchedCharacterId == nil
    }
}

public struct AutoTagBatchProposal: Identifiable, Sendable {
    public let id: String
    public let asset: VaultAsset
    public let newTags: [String]
    public let proposedCharacterId: String?
    public let proposedCharacterName: String?
    public let reasons: [String: String]

    public var hasChanges: Bool {
        !newTags.isEmpty || proposedCharacterId != nil
    }
}

public struct SmartAutoTagger: Sendable {

    private static let synonymsByCanonicalLower: [String: [String]] = [
        // Camera & Framing
        "extreme close-up": ["extreme closeup", "ecu", "macro face"],
        "close-up": ["close up", "closeup", "nahaufnahme"],
        "medium shot": ["mid shot", "waist up", "halbnahe"],
        "cowboy shot": ["knees up", "three quarter body"],
        "full body": ["full-body", "whole body", "full length", "ganzkoerper", "ganzkörper"],
        "wide shot": ["long shot", "full scene", "weitwinkel"],
        "extreme wide shot": ["establishing panorama", "very wide shot"],
        "upper body": ["torso shot", "chest up"],
        "low angle": ["from below", "worms eye", "froschperspektive"],
        "high angle": ["from above", "looking down at subject", "vogelperspektive"],
        "dutch angle": ["tilted camera", "dutch tilt"],
        "over-the-shoulder": ["over the shoulder", "ots"],
        "point of view": ["pov", "first person view"],
        "back view": ["from behind", "seen from behind"],
        "side view": ["side profile"],
        "bokeh": ["blurred background", "shallow depth of field"],
        "depth of field": ["dof"],

        // Pose & Posture
        "standing": ["stand", "stehend"],
        "sitting": ["seated", "sat down", "sitzend"],
        "kneeling": ["on knees", "kniend"],
        "crouching": ["squatting", "hockend"],
        "lying down": ["lying on bed", "lying on floor", "liegend"],
        "looking over shoulder": ["looking back", "glancing back"],
        "arms crossed": ["crossed arms", "folded arms"],
        "hands on hips": ["akimbo"],

        // Action & Movement
        "walking": ["strolling", "gehend", "marschierend"],
        "running": ["sprinting", "dashing", "rennend"],
        "fighting": ["brawling", "dueling", "kaempfend", "kämpfend"],
        "talking": ["speaking", "conversing", "redend"],
        "reading": ["reading book", "lesen"],
        "writing": ["writing notes", "schreibend"],
        "drinking": ["sipping", "trinkend"],
        "eating": ["having meal", "essend"],

        // Emotion & Expression
        "smiling": ["smile", "gentle smile", "warm smile", "laechelnd", "lächelnd"],
        "grinning": ["grin", "big grin", "grinsend"],
        "laughing": ["laughter", "lachend"],
        "angry": ["mad", "wrathful", "wuetend", "wütend"],
        "furious": ["rage", "enraged", "rasend"],
        "sad": ["sorrowful", "tearful", "traurig"],
        "crying": ["tears", "sobbing", "weinend"],
        "surprised": ["astonished", "wide eyed", "ueberrascht", "überrascht"],
        "shocked": ["gasping", "stunned", "schockiert"],
        "blushing": ["blush", "flushed cheeks", "erroetend", "errötend"],
        "smirking": ["smirk", "wry smile"],
        "serious": ["stern expression", "stoic", "ernst"],

        // Clothing & Gear
        "armor": ["armour", "plate armor", "plated armor", "ruestung", "rüstung"],
        "uniform": ["military uniform", "officer uniform", "uniformed"],
        "suit": ["business suit", "formal suit", "anzug"],
        "hoodie": ["hooded sweatshirt"],
        "lingerie": ["lace underwear", "corset lingerie"],
        "swimsuit": ["bikini", "swimwear"],

        // Context & Setting
        "castle": ["fortress", "citadel", "schloss", "burg"],
        "office": ["workplace", "bureau", "buero", "büro"],
        "dungeon": ["prison cell", "kerker", "verlies"],
        "forest": ["woods", "woodland", "wald"],
        "interior": ["indoor", "indoors", "inside room", "innenbereich"],
        "exterior": ["outdoor", "outdoors", "outside", "aussenbereich"],
        "night": ["nighttime", "dark night", "midnight sky", "nacht"],
        "sunset": ["sundown", "sonnenuntergang"],
        "rain": ["raining", "rainy", "regen"],
        "neon lighting": ["neon light", "neon glow", "neon lights"],
        "dramatic shadows": ["chiaroscuro", "heavy shadows"],
        "cyberpunk": ["cyber-punk", "futuristic neon city"],
        "steampunk": ["brass gears", "steam-powered"],

        // Objects & Props
        "burger": ["hamburger", "cheeseburger"],
        "machine": ["device", "apparatus", "maschine"],
        "tubes": ["tube", "tubing", "rubber tubes", "schlaeuche", "schläuche", "röhren", "roehren"],
        "hoses": ["hose", "flexible hose", "schlauch"],
        "pipes": ["pipe", "piping", "metal pipes", "rohre"],
        "cables": ["cable", "power cables", "wiring", "kabel"],
        "wires": ["wire", "electrical wires", "draht"],
        "bench": ["park bench", "wooden bench", "metal bench", "sitzbank"],
        "conveyor belt": ["conveyor", "assembly line", "foerderband", "förderband"],
        "control panel": ["dashboard", "switchboard", "bedienfeld"],
        "paperwork": ["documents", "forms", "files", "akten"],
        "clipboard": ["klemmbrett"],
        "stamp": ["rubber stamp", "ink stamp", "stempel"],
        "chair": ["armchair", "stuhl"],
        "table": ["dining table", "worktable", "tisch"],
        "desk": ["office desk", "schreibtisch"],
        "coffee cup": ["espresso cup", "kaffeetasse"],
        "food tray": ["cafeteria tray", "serving tray", "tablett"],

        // Page Format
        "full page": ["full-page", "ganzseite"],
        "splash page": ["splash", "full splash"],
        "double-page spread": ["double spread", "two-page spread", "doppelseite"],
        "chapter cover": ["chapter title page", "kapitelcover"],
        "comic panel": ["panel layout", "single panel"]
    ]

    private struct NormalizedText {
        let plain: String
        let folded: String
    }

    private struct CandidateScore {
        let sourceRank: Int // 0 = positive prompt, 1 = filename
        let phraseLength: Int
        let position: Int

        var reasonLabel: String {
            sourceRank == 0 ? "prompt" : "filename"
        }

        func isBetter(than other: CandidateScore) -> Bool {
            if sourceRank != other.sourceRank { return sourceRank < other.sourceRank }
            if phraseLength != other.phraseLength { return phraseLength > other.phraseLength }
            return position < other.position
        }
    }

    public static func analyze(
        prompt: String?,
        filename: String,
        existingTags: [String],
        existingCharacterId: String?,
        availableTags: [VaultTag],
        characters: [VaultCharacter],
        maxMultiSelectTags: Int = 12
    ) -> AutoTagMatch {
        let baseName = (filename as NSString).deletingPathExtension
        let promptNorm = normalizeForMatching(prompt ?? "", stripLoRA: true)
        let fileNorm = normalizeForMatching(baseName, stripLoRA: false)

        let existingLower = Set(existingTags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
        let catMap = Dictionary(
            availableTags.map { ($0.name.lowercased(), $0.category) },
            uniquingKeysWith: { first, _ in first }
        )

        var occupiedSingleCategories: Set<String> = []
        for existing in existingTags {
            let lower = existing.lowercased()
            let catId = catMap[lower] ?? TagTaxonomy.category(forTagName: existing)?.id
            if let catId, TagTaxonomy.category(forCategoryId: catId)?.isSingleSelect == true {
                occupiedSingleCategories.insert(catId)
            }
        }

        var singleCandidates: [String: (tagName: String, score: CandidateScore)] = [:]
        var multiCandidates: [(tagName: String, score: CandidateScore)] = []

        for tag in availableTags {
            let trimmedName = tag.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let lowerName = trimmedName.lowercased()
            guard !trimmedName.isEmpty,
                  tag.category != "workflow",
                  !existingLower.contains(lowerName) else {
                continue
            }
            if trimmedName.count < 3 && tag.category != "custom" {
                continue
            }

            let effectiveCatId = TagTaxonomy.category(forTagName: trimmedName)?.id ?? tag.category
            let isSingleSelect = TagTaxonomy.category(forCategoryId: effectiveCatId)?.isSingleSelect ?? false
            if isSingleSelect && occupiedSingleCategories.contains(effectiveCatId) {
                continue
            }

            var phrases = [trimmedName]
            if let aliases = synonymsByCanonicalLower[lowerName] {
                phrases.append(contentsOf: aliases)
            }

            guard let score = bestMatch(forPhrases: phrases, promptNorm: promptNorm, fileNorm: fileNorm) else {
                continue
            }

            if isSingleSelect {
                if let current = singleCandidates[effectiveCatId] {
                    if score.isBetter(than: current.score) {
                        singleCandidates[effectiveCatId] = (trimmedName, score)
                    }
                } else {
                    singleCandidates[effectiveCatId] = (trimmedName, score)
                }
            } else {
                multiCandidates.append((trimmedName, score))
            }
        }

        var reasons: [String: String] = [:]
        var chosenTags: [String] = []
        var chosenLower: Set<String> = []

        for catId in singleCandidates.keys.sorted() {
            if let picked = singleCandidates[catId], !chosenLower.contains(picked.tagName.lowercased()) {
                chosenTags.append(picked.tagName)
                chosenLower.insert(picked.tagName.lowercased())
                reasons[picked.tagName] = picked.score.reasonLabel
            }
        }

        let sortedMulti = multiCandidates.sorted { lhs, rhs in
            if lhs.score.isBetter(than: rhs.score) { return true }
            if rhs.score.isBetter(than: lhs.score) { return false }
            return lhs.tagName.localizedCaseInsensitiveCompare(rhs.tagName) == .orderedAscending
        }

        var multiAdded = 0
        for item in sortedMulti {
            guard multiAdded < maxMultiSelectTags else { break }
            let lower = item.tagName.lowercased()
            guard !chosenLower.contains(lower) else { continue }
            chosenTags.append(item.tagName)
            chosenLower.insert(lower)
            reasons[item.tagName] = item.score.reasonLabel
            multiAdded += 1
        }

        chosenTags.sort { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }

        // Character auto-match only when unset
        var matchedChar: VaultCharacter? = nil
        var bestCharScore: CandidateScore? = nil
        if existingCharacterId == nil {
            for char in characters {
                let charName = char.name.trimmingCharacters(in: .whitespacesAndNewlines)
                guard charName.count >= 2 else { continue }
                guard let score = bestMatch(forPhrases: [charName], promptNorm: promptNorm, fileNorm: fileNorm) else {
                    continue
                }
                if let existingBest = bestCharScore {
                    if score.isBetter(than: existingBest) {
                        bestCharScore = score
                        matchedChar = char
                    }
                } else {
                    bestCharScore = score
                    matchedChar = char
                }
            }
        }

        return AutoTagMatch(
            matchedTags: chosenTags,
            matchedCharacterId: matchedChar?.id,
            matchedCharacterName: matchedChar?.name,
            reasons: reasons
        )
    }

    public static func buildProposals(
        for assets: [VaultAsset],
        availableTags: [VaultTag],
        characters: [VaultCharacter]
    ) -> [AutoTagBatchProposal] {
        assets.map { asset in
            let match = analyze(
                prompt: asset.prompt,
                filename: asset.originalFilename.isEmpty ? asset.filename : asset.originalFilename,
                existingTags: asset.tags,
                existingCharacterId: asset.characterId,
                availableTags: availableTags,
                characters: characters
            )
            return AutoTagBatchProposal(
                id: asset.id,
                asset: asset,
                newTags: match.matchedTags,
                proposedCharacterId: match.matchedCharacterId,
                proposedCharacterName: match.matchedCharacterName,
                reasons: match.reasons
            )
        }
    }

    // MARK: - Text Normalization & Whole-Phrase Matching

    private static func normalizeForMatching(_ raw: String, stripLoRA: Bool) -> NormalizedText {
        var text = raw.lowercased()
        if stripLoRA {
            text = text.replacingOccurrences(
                of: #"<lora:[^>]+>"#,
                with: " ",
                options: .regularExpression
            )
        }
        text = text.replacingOccurrences(
            of: #":[0-9]+(\.[0-9]+)?"#,
            with: " ",
            options: .regularExpression
        )

        var cleanScalars = String.UnicodeScalarView()
        var prevSpace = true
        for scalar in text.unicodeScalars {
            let isAsciiLetter = (scalar.value >= 97 && scalar.value <= 122)
            let isDigit = (scalar.value >= 48 && scalar.value <= 57)
            let isGerman = (scalar.value == 0x00E4 || scalar.value == 0x00F6 || scalar.value == 0x00FC || scalar.value == 0x00DF)
            if isAsciiLetter || isDigit || isGerman {
                cleanScalars.append(scalar)
                prevSpace = false
            } else if !prevSpace {
                cleanScalars.append(UnicodeScalar(32))
                prevSpace = true
            }
        }

        let trimmed = String(cleanScalars).trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            return NormalizedText(plain: " ", folded: " ")
        }
        let plainPadded = " \(trimmed) "
        let folded = plainPadded
            .replacingOccurrences(of: "ä", with: "ae")
            .replacingOccurrences(of: "ö", with: "oe")
            .replacingOccurrences(of: "ü", with: "ue")
            .replacingOccurrences(of: "ß", with: "ss")
        return NormalizedText(plain: plainPadded, folded: folded)
    }

    private static func bestMatch(
        forPhrases phrases: [String],
        promptNorm: NormalizedText,
        fileNorm: NormalizedText
    ) -> CandidateScore? {
        var best: CandidateScore? = nil

        for phrase in phrases {
            let needle = normalizeForMatching(phrase, stripLoRA: false)
            let plainTrimmed = needle.plain.trimmingCharacters(in: .whitespaces)
            guard !plainTrimmed.isEmpty else { continue }

            if let pos = findPhrasePosition(needle: needle, in: promptNorm) {
                let candidate = CandidateScore(sourceRank: 0, phraseLength: plainTrimmed.count, position: pos)
                if let current = best {
                    if candidate.isBetter(than: current) { best = candidate }
                } else {
                    best = candidate
                }
            } else if let pos = findPhrasePosition(needle: needle, in: fileNorm) {
                let candidate = CandidateScore(sourceRank: 1, phraseLength: plainTrimmed.count, position: pos)
                if let current = best {
                    if candidate.isBetter(than: current) { best = candidate }
                } else {
                    best = candidate
                }
            }
        }

        return best
    }

    private static func findPhrasePosition(needle: NormalizedText, in haystack: NormalizedText) -> Int? {
        if needle.plain.count > 2, let range = haystack.plain.range(of: needle.plain) {
            return haystack.plain.distance(from: haystack.plain.startIndex, to: range.lowerBound)
        }
        if needle.folded.count > 2, let range = haystack.folded.range(of: needle.folded) {
            return haystack.folded.distance(from: haystack.folded.startIndex, to: range.lowerBound)
        }
        return nil
    }
}
