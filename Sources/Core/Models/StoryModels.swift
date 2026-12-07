import Foundation

// MARK: - Story Template JSON Schema (`omnivault.story-template`)

public struct StoryTemplateRequiredCharacter: Codable, Identifiable, Sendable, Hashable {
    public var id: String { key }
    public var key: String
    public var name: String?
    public var species: String?
    public var role: String?

    public enum CodingKeys: String, CodingKey {
        case key, name, species, role
    }

    public init(
        key: String,
        name: String? = nil,
        species: String? = nil,
        role: String? = nil
    ) {
        let cleanKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanName = name?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanSpecies = species?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanRole = role?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.key = cleanKey.isEmpty ? UUID().uuidString.lowercased() : cleanKey
        self.name = (cleanName?.isEmpty == false) ? cleanName : nil
        self.species = (cleanSpecies?.isEmpty == false) ? cleanSpecies : nil
        self.role = (cleanRole?.isEmpty == false) ? cleanRole : nil
    }

    public init(from decoder: Decoder) throws {
        if let single = try? decoder.singleValueContainer(),
           let raw = try? single.decode(String.self) {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let slug = ImageIntegrityEngine.slugify(trimmed)
            self.key = slug.isEmpty ? trimmed.lowercased() : slug
            self.name = trimmed.isEmpty ? nil : trimmed
            self.species = trimmed.isEmpty ? nil : trimmed
            self.role = nil
            return
        }

        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rawName = (try? container.decodeIfPresent(String.self, forKey: .name))?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let rawSpecies = (try? container.decodeIfPresent(String.self, forKey: .species))?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let rawRole = (try? container.decodeIfPresent(String.self, forKey: .role))?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let rawKey = (try? container.decodeIfPresent(String.self, forKey: .key))?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let derivedBase = (rawName?.isEmpty == false ? rawName : rawSpecies) ?? ""
        let derivedSlug = ImageIntegrityEngine.slugify(derivedBase)
        let fallbackKey = derivedSlug.isEmpty ? derivedBase.lowercased() : derivedSlug

        self.key = (rawKey?.isEmpty == false) ? rawKey! : (fallbackKey.isEmpty ? UUID().uuidString.lowercased() : fallbackKey)
        self.name = (rawName?.isEmpty == false) ? rawName : nil
        self.species = (rawSpecies?.isEmpty == false) ? rawSpecies : nil
        self.role = (rawRole?.isEmpty == false) ? rawRole : nil
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(key, forKey: .key)
        try container.encodeIfPresent(name, forKey: .name)
        try container.encodeIfPresent(species, forKey: .species)
        try container.encodeIfPresent(role, forKey: .role)
    }

    public var displayLabel: String {
        switch (name, species) {
        case (.some(let n), .some(let s)) where !n.isEmpty && !s.isEmpty && n.caseInsensitiveCompare(s) != .orderedSame:
            return "\(n) (\(s))"
        case (.some(let n), _) where !n.isEmpty:
            return n
        case (_, .some(let s)) where !s.isEmpty:
            return s
        default:
            return key
        }
    }
}

public struct StoryTemplateQuotaRule: Codable, Identifiable, Sendable, Hashable {
    public var id: String {
        "\((character ?? "").lowercased())::\((tag ?? "").lowercased())::\(leadOnly == true ? 1 : 0)::\(requiredCount)::\(note ?? "")"
    }

    public var character: String?
    public var tag: String?
    public var requiredCount: Int
    public var leadOnly: Bool?
    public var note: String?

    public enum CodingKeys: String, CodingKey {
        case character
        case characterKey
        case tag
        case tagName
        case requiredCount
        case count
        case leadOnly
        case note
    }

    public init(
        character: String? = nil,
        tag: String? = nil,
        requiredCount: Int,
        leadOnly: Bool? = nil,
        note: String? = nil
    ) {
        let cleanChar = character?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanTag = tag?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanNote = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.character = (cleanChar?.isEmpty == false) ? cleanChar : nil
        self.tag = (cleanTag?.isEmpty == false) ? cleanTag : nil
        self.requiredCount = requiredCount
        self.leadOnly = leadOnly == true ? true : nil
        self.note = (cleanNote?.isEmpty == false) ? cleanNote : nil
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rawChar = (try? container.decodeIfPresent(String.self, forKey: .character))
            ?? (try? container.decodeIfPresent(String.self, forKey: .characterKey))
        let rawTag = (try? container.decodeIfPresent(String.self, forKey: .tag))
            ?? (try? container.decodeIfPresent(String.self, forKey: .tagName))
        let decodedCount = (try? container.decodeIfPresent(Int.self, forKey: .requiredCount))
            ?? (try? container.decodeIfPresent(Int.self, forKey: .count))
            ?? 0
        let decodedLeadOnly = try? container.decodeIfPresent(Bool.self, forKey: .leadOnly)
        let rawNote = try? container.decodeIfPresent(String.self, forKey: .note)

        let cleanChar = rawChar?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanTag = rawTag?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanNote = rawNote?.trimmingCharacters(in: .whitespacesAndNewlines)

        self.character = (cleanChar?.isEmpty == false) ? cleanChar : nil
        self.tag = (cleanTag?.isEmpty == false) ? cleanTag : nil
        self.requiredCount = decodedCount
        self.leadOnly = decodedLeadOnly == true ? true : nil
        self.note = (cleanNote?.isEmpty == false) ? cleanNote : nil
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(character, forKey: .character)
        try container.encodeIfPresent(tag, forKey: .tag)
        try container.encode(requiredCount, forKey: .requiredCount)
        if leadOnly == true {
            try container.encode(true, forKey: .leadOnly)
        }
        if let note, !note.isEmpty {
            try container.encode(note, forKey: .note)
        }
    }
}

public struct StoryTemplateCustomTag: Codable, Identifiable, Sendable, Hashable {
    public var id: String { name.lowercased() }
    public var name: String
    public var category: String

    public enum CodingKeys: String, CodingKey {
        case name, category
    }

    public init(name: String, category: String = "custom") {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanCat = category.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        self.name = cleanName
        self.category = TagTaxonomy.category(forCategoryId: cleanCat)?.id ?? "custom"
    }

    public init(from decoder: Decoder) throws {
        if let single = try? decoder.singleValueContainer(),
           let raw = try? single.decode(String.self) {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            self.name = trimmed
            self.category = TagTaxonomy.category(forTagName: trimmed)?.id ?? "custom"
            return
        }

        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rawName = (try container.decode(String.self, forKey: .name))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let rawCat = (try? container.decodeIfPresent(String.self, forKey: .category))?
            .trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? "custom"
        self.name = rawName
        self.category = TagTaxonomy.category(forTagName: rawName)?.id
            ?? TagTaxonomy.category(forCategoryId: rawCat)?.id
            ?? "custom"
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encode(category, forKey: .category)
    }
}

public struct StoryTemplateDocument: Codable, Identifiable, Sendable, Hashable {
    public var id: String { template.id }
    public var format: String
    public var schemaVersion: String
    public var template: StoryTemplateMetadata
    public var layout: StoryTemplateLayout
    public var requiredCharacters: [StoryTemplateRequiredCharacter]?
    public var customTags: [StoryTemplateCustomTag]?
    public var storyQuotas: [StoryTemplateQuotaRule]?
    public var sections: [StoryTemplateSection]
    public var audits: [StoryTemplateAudit]?

    public enum CodingKeys: String, CodingKey {
        case format, schemaVersion, template, layout, requiredCharacters, customTags, storyQuotas, sections, audits
    }

    public init(
        format: String = "omnivault.story-template",
        schemaVersion: String = "1.0.0",
        template: StoryTemplateMetadata,
        layout: StoryTemplateLayout = StoryTemplateLayout(),
        requiredCharacters: [StoryTemplateRequiredCharacter]? = nil,
        customTags: [StoryTemplateCustomTag]? = nil,
        storyQuotas: [StoryTemplateQuotaRule]? = nil,
        sections: [StoryTemplateSection],
        audits: [StoryTemplateAudit]? = nil
    ) {
        self.format = format
        self.schemaVersion = schemaVersion
        self.template = template
        self.layout = layout
        self.requiredCharacters = requiredCharacters
        self.customTags = customTags
        self.storyQuotas = storyQuotas
        self.sections = sections
        self.audits = audits
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.format = try container.decode(String.self, forKey: .format)
        self.schemaVersion = (try? container.decodeIfPresent(String.self, forKey: .schemaVersion)) ?? "1.0.0"
        self.template = try container.decode(StoryTemplateMetadata.self, forKey: .template)
        self.layout = (try? container.decodeIfPresent(StoryTemplateLayout.self, forKey: .layout)) ?? StoryTemplateLayout()
        self.requiredCharacters = try? container.decodeIfPresent([StoryTemplateRequiredCharacter].self, forKey: .requiredCharacters)
        self.customTags = try? container.decodeIfPresent([StoryTemplateCustomTag].self, forKey: .customTags)
        self.storyQuotas = try? container.decodeIfPresent([StoryTemplateQuotaRule].self, forKey: .storyQuotas)
        self.sections = try container.decode([StoryTemplateSection].self, forKey: .sections)

        if let list = try? container.decode([StoryTemplateAudit].self, forKey: .audits) {
            self.audits = list
        } else if let dict = try? container.decode([String: GenericAuditPayload].self, forKey: .audits) {
            self.audits = dict.map { (key, val) in
                StoryTemplateAudit(
                    id: key,
                    type: "narrative",
                    enabled: val.enabled ?? true,
                    scope: "chapter",
                    severity: "info",
                    config: val.description.map { ["description": $0] }
                )
            }
        } else {
            self.audits = nil
        }
    }

    public var requiredCharacterCount: Int {
        requiredCharacters?.count ?? 0
    }

    public var totalQuotaRuleCount: Int {
        let globalCount = storyQuotas?.count ?? 0
        let sectionCount = sections.reduce(0) { $0 + ($1.quotas?.count ?? 0) }
        return globalCount + sectionCount
    }
}

public struct GenericAuditPayload: Codable, Sendable, Hashable {
    public var enabled: Bool?
    public var description: String?
}

public struct StoryTemplateMetadata: Codable, Sendable, Hashable {
    public var id: String
    public var name: String
    public var description: String
    public var category: String?
    public var language: String?
    public var author: String?
    public var tags: [String]?
    public var recommendedPageCount: Int?

    public init(
        id: String = UUID().uuidString,
        name: String,
        description: String,
        category: String? = "dramaturgy",
        language: String? = "en",
        author: String? = "OmniVaultX",
        tags: [String]? = [],
        recommendedPageCount: Int? = 20
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.category = category
        self.language = language
        self.author = author
        self.tags = tags
        self.recommendedPageCount = recommendedPageCount
    }
}

public struct StoryTemplateLayout: Codable, Sendable, Hashable {
    public var allocationMode: String
    public var minimumPages: Int?
    public var maximumPages: Int?
    public var allowUnassignedPages: Bool?
    public var autoCreatePages: Bool?

    public init(
        allocationMode: String = "percentage",
        minimumPages: Int? = 1,
        maximumPages: Int? = 200,
        allowUnassignedPages: Bool? = true,
        autoCreatePages: Bool? = false
    ) {
        self.allocationMode = allocationMode
        self.minimumPages = minimumPages
        self.maximumPages = maximumPages
        self.allowUnassignedPages = allowUnassignedPages
        self.autoCreatePages = autoCreatePages
    }
}

public struct StoryTemplateSection: Codable, Identifiable, Sendable, Hashable {
    public var id: String
    public var name: String
    public var order: Int
    public var color: String
    public var purpose: String
    public var allocation: StoryTemplateAllocation
    public var beats: [StoryTemplateBeat]?
    public var dialogueIdeas: [String]?
    public var quotas: [StoryTemplateQuotaRule]?

    public init(
        id: String,
        name: String,
        order: Int,
        color: String = "#A52338",
        purpose: String = "",
        allocation: StoryTemplateAllocation = StoryTemplateAllocation(),
        beats: [StoryTemplateBeat]? = nil,
        dialogueIdeas: [String]? = nil,
        quotas: [StoryTemplateQuotaRule]? = nil
    ) {
        self.id = id
        self.name = name
        self.order = order
        self.color = color
        self.purpose = purpose
        self.allocation = allocation
        self.beats = beats
        self.dialogueIdeas = dialogueIdeas
        self.quotas = quotas
    }
}

public struct StoryTemplateAllocation: Codable, Sendable, Hashable {
    public var percentage: Double?
    public var minPages: Int?
    public var maxPages: Int?
    public var fixedPages: Int?
    public var startPage: Int?
    public var endPage: Int?

    public init(
        percentage: Double? = nil,
        minPages: Int? = nil,
        maxPages: Int? = nil,
        fixedPages: Int? = nil,
        startPage: Int? = nil,
        endPage: Int? = nil
    ) {
        self.percentage = percentage
        self.minPages = minPages
        self.maxPages = maxPages
        self.fixedPages = fixedPages
        self.startPage = startPage
        self.endPage = endPage
    }

    public func resolvedTargetPages(totalRecommended: Int) -> Int {
        if let fixed = fixedPages, fixed > 0 { return fixed }
        if let start = startPage, let end = endPage, end >= start {
            return end - start + 1
        }
        if let pct = percentage, pct > 0 {
            return max(1, Int((Double(totalRecommended) * pct / 100.0).rounded()))
        }
        return max(1, maxPages ?? minPages ?? 8)
    }
}

public struct StoryTemplateBeat: Codable, Identifiable, Sendable, Hashable {
    public var id: String
    public var name: String
    public var description: String
    public var required: Bool?

    public init(id: String, name: String, description: String, required: Bool? = true) {
        self.id = id
        self.name = name
        self.description = description
        self.required = required
    }
}

public struct StoryTemplateAudit: Codable, Identifiable, Sendable, Hashable {
    public var id: String
    public var type: String
    public var enabled: Bool
    public var scope: String
    public var severity: String
    public var config: [String: String]?
}

// MARK: - Story Template Catalog & Parser

public enum StoryTemplateError: LocalizedError {
    case invalidFormat(String)
    case emptySections

    public var errorDescription: String? {
        switch self {
        case .invalidFormat(let got):
            return "Invalid template format '\(got)'. Expected 'omnivault.story-template'."
        case .emptySections:
            return "Story template must contain at least one chapter/section."
        }
    }
}

public struct StoryTemplateCatalog {

    public static func parseJSON(url: URL) throws -> StoryTemplateDocument {
        let data = try Data(contentsOf: url)
        let doc = try JSONDecoder().decode(StoryTemplateDocument.self, from: data)
        guard doc.format == "omnivault.story-template" else {
            throw StoryTemplateError.invalidFormat(doc.format)
        }
        guard !doc.sections.isEmpty else {
            throw StoryTemplateError.emptySections
        }
        return doc
    }

    public static func loadBundledJSONTemplates() -> [StoryTemplateDocument] {
        var searchDirs: [URL] = []
        if let resURL = Bundle.main.resourceURL {
            searchDirs.append(resURL.appendingPathComponent("Templates/Story", isDirectory: true))
            searchDirs.append(resURL)
        }
        searchDirs.append(URL(fileURLWithPath: "Templates/Story", isDirectory: true))

        var loaded: [StoryTemplateDocument] = []
        var seenIds: Set<String> = []
        let fm = FileManager.default

        for dir in searchDirs {
            guard let files = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { continue }
            for file in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) where file.pathExtension.lowercased() == "json" {
                if let doc = try? parseJSON(url: file), !seenIds.contains(doc.id) {
                    seenIds.insert(doc.id)
                    loaded.append(doc)
                }
            }
        }
        return loaded
    }

    public static func builtInTemplates() -> [StoryTemplateDocument] {
        var templates = loadBundledJSONTemplates()
        let existingIds = Set(templates.map(\.id))

        for doc in standardBuiltInTemplates() where !existingIds.contains(doc.id) {
            templates.append(doc)
        }
        return templates
    }

    // MARK: - Persisted Custom Templates & Project Template Export

    public static func customTemplatesDirectory() -> URL {
        VaultRepository.defaultStorageDirectory()
            .appendingPathComponent("CustomStoryTemplates", isDirectory: true)
    }

    public static func loadPersistedCustomTemplates(from directory: URL? = nil) -> [StoryTemplateDocument] {
        let dir = directory ?? customTemplatesDirectory()
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else {
            return []
        }

        var loaded: [StoryTemplateDocument] = []
        var seenIds: Set<String> = []
        for file in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) where file.pathExtension.lowercased() == "json" {
            if let doc = try? parseJSON(url: file), !seenIds.contains(doc.id) {
                seenIds.insert(doc.id)
                loaded.append(doc)
            }
        }
        return loaded
    }

    @discardableResult
    public static func saveCustomTemplate(_ doc: StoryTemplateDocument, to directory: URL? = nil) throws -> URL {
        let dir = directory ?? customTemplatesDirectory()
        let fm = FileManager.default
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)

        try deleteCustomTemplate(id: doc.id, from: dir)

        let slug = ImageIntegrityEngine.slugify(doc.id)
        let baseName = slug.isEmpty ? UUID().uuidString.lowercased() : slug
        var destURL = dir.appendingPathComponent("\(baseName).json")
        if fm.fileExists(atPath: destURL.path) {
            destURL = dir.appendingPathComponent("\(baseName)-\(UUID().uuidString.prefix(8).lowercased()).json")
        }

        try exportTemplateJSON(doc, to: destURL)
        return destURL
    }

    public static func deleteCustomTemplate(id: String, from directory: URL? = nil) throws {
        let dir = directory ?? customTemplatesDirectory()
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { return }

        for file in files where file.pathExtension.lowercased() == "json" {
            if let existing = try? parseJSON(url: file), existing.id == id {
                try? fm.removeItem(at: file)
            }
        }
    }

    public static func exportTemplateJSON(_ doc: StoryTemplateDocument, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(doc)
        try data.write(to: url, options: .atomic)
    }

    public static func buildTemplateFromProject(
        projectName: String,
        chapters: [StoryChapter],
        beats: [StoryBeat],
        characters: [VaultCharacter],
        storyQuotas: [StoryQuota],
        tags: [VaultTag] = []
    ) -> StoryTemplateDocument {
        let cleanName = projectName.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseName = cleanName.isEmpty ? "Exported Story Template" : cleanName
        let templateSlug = ImageIntegrityEngine.slugify(baseName)
        let templateId = templateSlug.isEmpty ? "story-template-\(UUID().uuidString.prefix(8).lowercased())" : templateSlug

        let sortedChapters = chapters.sorted {
            if $0.sortOrder != $1.sortOrder { return $0.sortOrder < $1.sortOrder }
            return $0.createdAt < $1.createdAt
        }
        let totalPages = max(1, sortedChapters.reduce(0) { $0 + max(1, $1.targetPages) })

        // Collect referenced character IDs from Story Quotas cleanly with unique deterministic keys
        let referencedCharIds = Set(storyQuotas.compactMap(\.characterId))
        var charKeyById: [String: String] = [:]
        var usedKeys: Set<String> = []
        var requiredCharacters: [StoryTemplateRequiredCharacter] = []

        for char in characters where referencedCharIds.contains(char.id) {
            let baseSlugRaw = ImageIntegrityEngine.slugify(char.name)
            let baseSlug = baseSlugRaw.isEmpty ? "char" : baseSlugRaw
            var candidateKey = baseSlug
            var suffix = 2
            while usedKeys.contains(candidateKey.lowercased()) {
                candidateKey = "\(baseSlug)-\(suffix)"
                suffix += 1
            }
            usedKeys.insert(candidateKey.lowercased())
            charKeyById[char.id] = candidateKey

            requiredCharacters.append(
                StoryTemplateRequiredCharacter(
                    key: candidateKey,
                    name: char.name,
                    species: char.species.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : char.species,
                    role: char.role.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : char.role
                )
            )
        }

        // Collect any non-canonical tags used in Story Quotas so templates remain self-contained on import
        let tagCategoryByLower = Dictionary(
            tags.map { ($0.name.lowercased(), $0.category) },
            uniquingKeysWith: { first, _ in first }
        )
        var exportedCustomTags: [StoryTemplateCustomTag] = []
        var seenCustomTagKeys: Set<String> = []
        for quota in storyQuotas where quota.requiredCount > 0 {
            guard let rawTag = quota.tagName?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !rawTag.isEmpty else { continue }
            let lower = rawTag.lowercased()
            if TagTaxonomy.category(forTagName: rawTag) == nil && seenCustomTagKeys.insert(lower).inserted {
                let resolvedCat = tagCategoryByLower[lower] ?? "custom"
                exportedCustomTags.append(StoryTemplateCustomTag(name: rawTag, category: resolvedCat))
            }
        }

        func convertQuotaRule(_ quota: StoryQuota) -> StoryTemplateQuotaRule {
            let charKey = quota.characterId.flatMap { charKeyById[$0] }
            return StoryTemplateQuotaRule(
                character: charKey,
                tag: quota.tagName,
                requiredCount: max(1, quota.requiredCount),
                leadOnly: quota.leadOnly ? true : nil,
                note: quota.note.isEmpty ? nil : quota.note
            )
        }

        let sections: [StoryTemplateSection] = sortedChapters.enumerated().map { idx, ch in
            let chapterBeats = beats
                .filter { $0.chapterId == ch.id }
                .sorted {
                    if $0.sortOrder != $1.sortOrder { return $0.sortOrder < $1.sortOrder }
                    return $0.createdAt < $1.createdAt
                }
            let templateBeats: [StoryTemplateBeat] = chapterBeats.enumerated().map { bIdx, b in
                let bSlug = ImageIntegrityEngine.slugify(b.title)
                let beatId = bSlug.isEmpty ? "ch-\(idx + 1)-beat-\(bIdx + 1)" : "\(bSlug)-\(bIdx + 1)"
                return StoryTemplateBeat(
                    id: beatId,
                    name: b.title,
                    description: b.description,
                    required: b.isRequired
                )
            }
            let dialogueLines = ch.dialogueIdeas
                .components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            let chapterQuotaRules = storyQuotas
                .filter { $0.chapterId == ch.id && $0.requiredCount > 0 }
                .map(convertQuotaRule)

            let chSlug = ImageIntegrityEngine.slugify(ch.title)
            let secId = chSlug.isEmpty ? "chapter-\(idx + 1)" : "\(chSlug)-\(idx + 1)"
            return StoryTemplateSection(
                id: secId,
                name: ch.title,
                order: idx + 1,
                color: ch.colorHex,
                purpose: ch.purpose,
                allocation: StoryTemplateAllocation(fixedPages: max(1, ch.targetPages)),
                beats: templateBeats.isEmpty ? nil : templateBeats,
                dialogueIdeas: dialogueLines.isEmpty ? nil : dialogueLines,
                quotas: chapterQuotaRules.isEmpty ? nil : chapterQuotaRules
            )
        }

        let safeSections: [StoryTemplateSection] = sections.isEmpty
            ? [
                StoryTemplateSection(
                    id: "chapter-1",
                    name: "Chapter 1",
                    order: 1,
                    color: "#A52338",
                    purpose: "",
                    allocation: StoryTemplateAllocation(fixedPages: 10),
                    beats: [StoryTemplateBeat(id: "beat-1", name: "Beat 1", description: "", required: true)]
                )
            ]
            : sections

        let globalQuotaRules = storyQuotas
            .filter { $0.chapterId == nil && $0.requiredCount > 0 }
            .map(convertQuotaRule)

        return StoryTemplateDocument(
            format: "omnivault.story-template",
            schemaVersion: "1.1.0",
            template: StoryTemplateMetadata(
                id: templateId,
                name: "\(baseName) Template",
                description: "Exported from OmniVaultX project '\(baseName)' (\(sortedChapters.count) chapters, \(storyQuotas.count) story quota rule(s)).",
                category: "custom",
                language: "en",
                author: "OmniVaultX Export",
                tags: ["exported", "story-quotas"],
                recommendedPageCount: totalPages
            ),
            layout: StoryTemplateLayout(
                allocationMode: "fixed",
                minimumPages: 1,
                maximumPages: max(totalPages, 200)
            ),
            requiredCharacters: requiredCharacters.isEmpty ? nil : requiredCharacters,
            customTags: exportedCustomTags.isEmpty ? nil : exportedCustomTags,
            storyQuotas: globalQuotaRules.isEmpty ? nil : globalQuotaRules,
            sections: safeSections
        )
    }

    public static func sampleQuotaTemplateDocument() -> StoryTemplateDocument {
        StoryTemplateDocument(
            format: "omnivault.story-template",
            schemaVersion: "1.1.0",
            template: StoryTemplateMetadata(
                id: "omnivault-sample-200p-quotas-template",
                name: "Sample 200-Page Story Template (Cast + Quotas + Props)",
                description: "Reference v1.1.0 Story Template showing 200 fixed pages across 4 chapters, required cast matching (name or species), auto-declared customTags, and both story-wide and per-chapter tag/character/object quotas.",
                category: "dramaturgy",
                language: "en",
                author: "OmniVaultX",
                tags: ["sample", "v1.1", "quotas", "objects"],
                recommendedPageCount: 200
            ),
            layout: StoryTemplateLayout(
                allocationMode: "fixed",
                minimumPages: 1,
                maximumPages: 200
            ),
            requiredCharacters: [
                StoryTemplateRequiredCharacter(key: "cow", name: "Cow", species: "Cow", role: "Protagonist"),
                StoryTemplateRequiredCharacter(key: "pig", name: "Pig", species: "Pig", role: "Sidekick"),
                StoryTemplateRequiredCharacter(key: "wolf", name: "Wolf", species: "Wolf", role: "Antagonist")
            ],
            customTags: [
                StoryTemplateCustomTag(name: "bureaucratic stamp", category: "objects")
            ],
            storyQuotas: [
                StoryTemplateQuotaRule(tag: "splash page", requiredCount: 4, note: "Key double-impact openers & climax visuals"),
                StoryTemplateQuotaRule(character: "cow", requiredCount: 40),
                StoryTemplateQuotaRule(character: "wolf", requiredCount: 20, leadOnly: true, note: "Wolf must be Primary/Lead focus"),
                StoryTemplateQuotaRule(character: "cow", tag: "angry", requiredCount: 5),
                StoryTemplateQuotaRule(tag: "machine", requiredCount: 12),
                StoryTemplateQuotaRule(tag: "tubes", requiredCount: 8),
                StoryTemplateQuotaRule(tag: "burger", requiredCount: 4),
                StoryTemplateQuotaRule(tag: "bureaucratic stamp", requiredCount: 3)
            ],
            sections: [
                StoryTemplateSection(
                    id: "ch-1-intake",
                    name: "Chapter 1: Intake & Waiting Room",
                    order: 1,
                    color: "#789BC8",
                    purpose: "Establish characters, waiting bench queues, and bureaucratic dialogue.",
                    allocation: StoryTemplateAllocation(fixedPages: 40),
                    beats: [
                        StoryTemplateBeat(id: "ch1-opening-splash", name: "Opening Lobby Splash", description: "Establish the massive waiting hall."),
                        StoryTemplateBeat(id: "ch1-queue-dialogue", name: "Bench Dialogue & Forms", description: "Waiting on benches with paperwork and small talk.")
                    ],
                    quotas: [
                        StoryTemplateQuotaRule(tag: "splash page", requiredCount: 1),
                        StoryTemplateQuotaRule(tag: "sitting", requiredCount: 10),
                        StoryTemplateQuotaRule(tag: "standing", requiredCount: 10),
                        StoryTemplateQuotaRule(tag: "talking", requiredCount: 10),
                        StoryTemplateQuotaRule(character: "cow", tag: "sitting", requiredCount: 5),
                        StoryTemplateQuotaRule(tag: "bench", requiredCount: 3)
                    ]
                ),
                StoryTemplateSection(
                    id: "ch-2-cafeteria",
                    name: "Chapter 2: Cafeteria & Paperwork",
                    order: 2,
                    color: "#8FBF9F",
                    purpose: "Lunch rush, burger props, and conflicting stamps.",
                    allocation: StoryTemplateAllocation(fixedPages: 60),
                    beats: [
                        StoryTemplateBeat(id: "ch2-lunch-counter", name: "Burger Break & Rumors", description: "Cast gathers over trays and burgers."),
                        StoryTemplateBeat(id: "ch2-stamp-office", name: "Department of Missing Stamps", description: "Bureaucratic obstacle escalates.")
                    ],
                    quotas: [
                        StoryTemplateQuotaRule(tag: "burger", requiredCount: 4),
                        StoryTemplateQuotaRule(character: "pig", requiredCount: 15),
                        StoryTemplateQuotaRule(tag: "bureaucratic stamp", requiredCount: 3)
                    ]
                ),
                StoryTemplateSection(
                    id: "ch-3-machine-hall",
                    name: "Chapter 3: The Machine Hall",
                    order: 3,
                    color: "#D98970",
                    purpose: "Escalation among machinery, tubes, and tangled cables.",
                    allocation: StoryTemplateAllocation(fixedPages: 60),
                    beats: [
                        StoryTemplateBeat(id: "ch3-tubes-cables", name: "Tubes & Conduit Walkway", description: "Entering the restricted machine floor."),
                        StoryTemplateBeat(id: "ch3-wolf-confrontation", name: "Wolf Confrontation", description: "High-tension confrontation under low-angle machinery.")
                    ],
                    quotas: [
                        StoryTemplateQuotaRule(tag: "machine", requiredCount: 10),
                        StoryTemplateQuotaRule(tag: "tubes", requiredCount: 6),
                        StoryTemplateQuotaRule(tag: "cables", requiredCount: 4),
                        StoryTemplateQuotaRule(character: "wolf", tag: "close-up", requiredCount: 4)
                    ]
                ),
                StoryTemplateSection(
                    id: "ch-4-climax",
                    name: "Chapter 4: Climax & Resolution",
                    order: 4,
                    color: "#F04455",
                    purpose: "Peak confrontation splash and final payoff.",
                    allocation: StoryTemplateAllocation(fixedPages: 40),
                    beats: [
                        StoryTemplateBeat(id: "ch4-final-clash", name: "Final Clash Splash", description: "Climactic showdown."),
                        StoryTemplateBeat(id: "ch4-epilogue", name: "Closing Epilogue", description: "Final pages resetting the new status quo.")
                    ],
                    quotas: [
                        StoryTemplateQuotaRule(tag: "splash page", requiredCount: 2),
                        StoryTemplateQuotaRule(character: "cow", tag: "angry", requiredCount: 3)
                    ]
                )
            ]
        )
    }

    public static func sampleQuotaTemplateJSONString() -> String {
        let doc = sampleQuotaTemplateDocument()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(doc),
              let text = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return text
    }

    private static func standardBuiltInTemplates() -> [StoryTemplateDocument] {
        [
            makeTemplate(
                id: "manga-chapter-standard",
                name: "Manga Chapter Structure (24 Pages)",
                description: "Classic comic/manga chapter rhythm with cold-open hook, escalation, climax, and page-turn cliffhanger.",
                category: "manga",
                pages: 24,
                tags: ["manga", "chapter", "hook", "cliffhanger"],
                chapters: [
                    ("Hook & Eyecatcher", "#F04455", "High-impact visual opener or cold start that grabs attention on page 1.", 15, [
                        ("Page 1–3: Opening Hook", "Establish location, mood, and immediate intrigue."),
                        ("Title Splash Beat", "Character entrance or establishing splash panel.")
                    ]),
                    ("Setup & Escalation", "#A52338", "Develop stakes, character interactions, and rising conflict.", 45, [
                        ("Scene Confrontation", "Core dialogue, banter, and tactical friction."),
                        ("Complication Beat", "Unexpected obstacle raises pressure on the protagonist.")
                    ]),
                    ("Climax & Turning Point", "#D98970", "Peak action or emotional reveal of the chapter.", 25, [
                        ("Peak Exchange", "Key reveal, strike, or visual spectacle."),
                        ("Aftermath Reaction", "Close-up emotional beat registering the fallout.")
                    ]),
                    ("Page-Turn Cliffhanger", "#789BC8", "Final page micro-hook leading directly into the next chapter.", 15, [
                        ("Final Page Reveal", "Last-panel shock, silhouette, or ominous line.")
                    ])
                ]
            ),
            makeTemplate(
                id: "three-act-structure",
                name: "3-Act Structure (60 Pages)",
                description: "Universal three-act comic arc: Setup (25%), Confrontation & Midpoint (50%), Climax & Resolution (25%).",
                category: "dramaturgy",
                pages: 60,
                tags: ["3-act", "classic", "issue"],
                chapters: [
                    ("Act I: Setup & Catalyst", "#789BC8", "Introduce characters, world rules, inciting incident, and the point of no return.", 25, [
                        ("Ordinary World", "Establish protagonist routine and visual setting."),
                        ("Inciting Incident", "The event that disrupts the status quo."),
                        ("Break Into Act II", "Committed decision to enter the new conflict.")
                    ]),
                    ("Act II: Confrontation & Midpoint", "#D9B66F", "Rising obstacles, midpoint shift, allies/rivals, and darkest setback.", 50, [
                        ("Rising Complications", "First major trials and world-building showcases."),
                        ("Midpoint Shift", "Major reversal, truth uncovered, or stakes doubled."),
                        ("All Is Lost", "Lowest point before the final push.")
                    ]),
                    ("Act III: Climax & Resolution", "#8FBF9F", "Final confrontation, resolution of the core conflict, and new status quo.", 25, [
                        ("Final Showdown", "Decisive clash resolving the central tension."),
                        ("Epilogue & New Normal", "Closing visual echo showing what changed.")
                    ])
                ]
            ),
            makeTemplate(
                id: "save-the-cat",
                name: "Save the Cat! Beat Sheet (100 Pages)",
                description: "Structured 7-part comic adaptation of Blake Snyder's beat sheet from Opening Image to Finale.",
                category: "dramaturgy",
                pages: 100,
                tags: ["beat-sheet", "feature", "pacing"],
                chapters: [
                    ("1. Opening Image & Setup", "#789BC8", "Snapshot of the starting world and character flaw.", 10, [
                        ("Opening Image", "Visual mirror of the final scene."),
                        ("Setup & Theme Stated", "Daily world plus subtle hint of the central theme.")
                    ]),
                    ("2. Catalyst & Debate", "#7FA9B9", "Call to action and hesitation before stepping forward.", 10, [
                        ("Catalyst", "Disruptive news, encounter, or incident."),
                        ("Debate", "Reluctance, preparation, or counting the cost.")
                    ]),
                    ("3. Break into Two & B-Story", "#8FBF9F", "Entering the upside-down world and introducing the key relationship.", 15, [
                        ("Break Into Two", "Crossing the threshold into the unfamiliar arena."),
                        ("B-Story Introduction", "Relationship or foil carrying the heart of the story.")
                    ]),
                    ("4. Fun and Games", "#D9B66F", "Delivering the core promise of the premise.", 20, [
                        ("Promise of the Premise", "Signature set pieces and visual highlights.")
                    ]),
                    ("5. Midpoint & Closing In", "#D98970", "False victory or false defeat as pressure mounts.", 15, [
                        ("Midpoint Turn", "High-stakes turning point."),
                        ("Bad Guys Close In", "Internal friction and external squeeze.")
                    ]),
                    ("6. All Is Lost & Dark Night", "#C69AD8", "Collapse and reflection before insight strikes.", 15, [
                        ("All Is Lost", "Symbolic defeat or loss of leverage."),
                        ("Dark Night of the Soul", "Quiet reflection yielding the missing realization.")
                    ]),
                    ("7. Finale & Final Image", "#F04455", "Synthesis of A- and B-stories into the climax.", 15, [
                        ("Gathering Forces & Climax", "Final execution of the hard-won lesson."),
                        ("Final Image", "Closing contrast against the Opening Image.")
                    ])
                ]
            ),
            makeTemplate(
                id: "heros-journey",
                name: "Hero's Journey (Campbell / Vogler)",
                description: "Classic mythic transformation arc across Departure, Initiation, and Return.",
                category: "mythic",
                pages: 80,
                tags: ["hero", "journey", "adventure"],
                chapters: [
                    ("Departure", "#789BC8", "Ordinary world, call to adventure, mentor, and crossing the threshold.", 25, [
                        ("Call & Refusal", "Summons into the unknown and initial resistance."),
                        ("Mentor & Threshold", "Guidance gained and crossing into the special world.")
                    ]),
                    ("Initiation", "#D98970", "Trials, allies, enemies, innermost cave, and central ordeal.", 45, [
                        ("Tests, Allies & Enemies", "Learning the rules of the new world."),
                        ("Inmost Cave & Ordeal", "Confronting the greatest fear and claiming the reward.")
                    ]),
                    ("Return", "#8FBF9F", "The road back, resurrection climax, and return transformed.", 30, [
                        ("Road Back & Resurrection", "Pursuit and final proof of transformation."),
                        ("Return with Elixir", "Bringing change back to the original world.")
                    ])
                ]
            ),
            makeTemplate(
                id: "kishotenketsu",
                name: "Kishōtenketsu (起承転結)",
                description: "Four-part East Asian narrative structure driven by contrast and synthesis rather than pure conflict.",
                category: "manga",
                pages: 32,
                tags: ["kishotenketsu", "slice-of-life", "twist"],
                chapters: [
                    ("Ki (起) — Introduction", "#789BC8", "Introduce cast, environment, and baseline mood.", 25, [
                        ("Establishing Beats", "Show characters in their natural element.")
                    ]),
                    ("Shō (承) — Development", "#7FA9B9", "Deepen the routine and build expectation.", 25, [
                        ("Elaboration", "Explore variations and small details of the setup.")
                    ]),
                    ("Ten (転) — Twist / Pivot", "#F04455", "Introduce an unexpected, seemingly unrelated element.", 30, [
                        ("The Pivot", "Sudden tonal shift, surprise arrival, or reversal.")
                    ]),
                    ("Ketsu (結) — Synthesis", "#8FBF9F", "Harmonize Ki/Shō and Ten into a resonant payoff.", 20, [
                        ("Resolution Beat", "Show how the twist recontextualizes the opening.")
                    ])
                ]
            ),
            makeTemplate(
                id: "five-act-structure",
                name: "5-Act Drama Structure (100 Pages)",
                description: "Five-act dramatic architecture: Exposition, Rising Action, Climax, Falling Action, Denouement.",
                category: "dramaturgy",
                pages: 100,
                tags: ["5-act", "drama", "series"],
                chapters: [
                    ("Act 1: Exposition", "#789BC8", "Introduce setting, stakes, and initial tension.", 15, [
                        ("World & Cast Setup", "Key cast introductions and central premise.")
                    ]),
                    ("Act 2: Rising Action", "#7FA9B9", "Entanglements, tactical gains, and deepening rivalries.", 25, [
                        ("Escalating Threads", "Intersecting subplots and mounting tension.")
                    ]),
                    ("Act 3: Climax", "#F04455", "Irreversible turning point at the center of the arc.", 25, [
                        ("The Turning Point", "Decisive clash or point of no return.")
                    ]),
                    ("Act 4: Falling Action", "#D9B66F", "Consequences ripple outward toward the final showdown.", 20, [
                        ("Fallout & Preparation", "Realignment before the closing beat.")
                    ]),
                    ("Act 5: Denouement", "#8FBF9F", "Final resolution and closing echo.", 15, [
                        ("Final Resolution", "Closing confrontation and aftermath.")
                    ])
                ]
            )
        ]
    }

    private static func makeTemplate(
        id: String,
        name: String,
        description: String,
        category: String,
        pages: Int,
        tags: [String],
        chapters: [(title: String, color: String, purpose: String, pct: Double, beats: [(title: String, desc: String)])]
    ) -> StoryTemplateDocument {
        let sections: [StoryTemplateSection] = chapters.enumerated().map { idx, ch in
            let sectionSlug = ImageIntegrityEngine.slugify(ch.title)
            let beatModels: [StoryTemplateBeat] = ch.beats.enumerated().map { bIdx, b in
                StoryTemplateBeat(
                    id: "\(sectionSlug)-beat-\(bIdx + 1)",
                    name: b.title,
                    description: b.desc,
                    required: true
                )
            }
            return StoryTemplateSection(
                id: "\(id)-sec-\(idx + 1)",
                name: ch.title,
                order: idx + 1,
                color: ch.color,
                purpose: ch.purpose,
                allocation: StoryTemplateAllocation(percentage: ch.pct),
                beats: beatModels
            )
        }

        return StoryTemplateDocument(
            template: StoryTemplateMetadata(
                id: id,
                name: name,
                description: description,
                category: category,
                tags: tags,
                recommendedPageCount: pages
            ),
            layout: StoryTemplateLayout(allocationMode: "percentage", minimumPages: 1, maximumPages: pages),
            sections: sections
        )
    }
}

// MARK: - Persisted Story Models

public struct StoryChapter: Identifiable, Equatable, Sendable {
    public let id: String
    public let projectId: String
    public var title: String
    public var sortOrder: Int
    public var colorHex: String
    public var purpose: String
    public var targetPages: Int
    public var dialogueIdeas: String
    public var affinityFilePath: String?
    public var chapterPdfPath: String?
    public var isLetteringComplete: Bool
    public var letteredPagesOverride: Int?
    public var createdAt: Double

    public init(
        id: String = UUID().uuidString,
        projectId: String,
        title: String,
        sortOrder: Int,
        colorHex: String = "#A52338",
        purpose: String = "",
        targetPages: Int = 10,
        dialogueIdeas: String = "",
        affinityFilePath: String? = nil,
        chapterPdfPath: String? = nil,
        isLetteringComplete: Bool = false,
        letteredPagesOverride: Int? = nil,
        createdAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.projectId = projectId
        self.title = title
        self.sortOrder = sortOrder
        self.colorHex = colorHex
        self.purpose = purpose
        self.targetPages = targetPages
        self.dialogueIdeas = dialogueIdeas
        self.affinityFilePath = affinityFilePath
        self.chapterPdfPath = chapterPdfPath
        self.isLetteringComplete = isLetteringComplete
        self.letteredPagesOverride = letteredPagesOverride
        self.createdAt = createdAt
    }
}

public struct StoryBeat: Identifiable, Equatable, Sendable {
    public let id: String
    public let chapterId: String
    public var title: String
    public var description: String
    public var sortOrder: Int
    public var targetPages: Int
    public var isRequired: Bool
    public var createdAt: Double

    public init(
        id: String = UUID().uuidString,
        chapterId: String,
        title: String,
        description: String = "",
        sortOrder: Int,
        targetPages: Int = 4,
        isRequired: Bool = true,
        createdAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.chapterId = chapterId
        self.title = title
        self.description = description
        self.sortOrder = sortOrder
        self.targetPages = targetPages
        self.isRequired = isRequired
        self.createdAt = createdAt
    }
}

public struct StoryPlacement: Identifiable, Equatable, Sendable {
    public let id: String
    public let beatId: String
    public let assetId: String
    public var sortOrder: Int
    public var notes: String
    public var isSpeechBubbleDone: Bool
    public var createdAt: Double

    public init(
        id: String = UUID().uuidString,
        beatId: String,
        assetId: String,
        sortOrder: Int,
        notes: String = "",
        isSpeechBubbleDone: Bool = false,
        createdAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.beatId = beatId
        self.assetId = assetId
        self.sortOrder = sortOrder
        self.notes = notes
        self.isSpeechBubbleDone = isSpeechBubbleDone
        self.createdAt = createdAt
    }
}

public struct StoryPlacementLocation: Identifiable, Equatable, Sendable {
    public let id: String
    public let chapterId: String
    public let chapterTitle: String
    public let beatId: String
    public let beatTitle: String
}

public struct StoryPlacementConflict: Identifiable, Equatable, Sendable {
    public let id: String
    public let asset: VaultAsset
    public let targetBeat: StoryBeat
    public let targetChapter: StoryChapter
    public let existingLocations: [StoryPlacementLocation]

    public init(
        id: String = UUID().uuidString,
        asset: VaultAsset,
        targetBeat: StoryBeat,
        targetChapter: StoryChapter,
        existingLocations: [StoryPlacementLocation]
    ) {
        self.id = id
        self.asset = asset
        self.targetBeat = targetBeat
        self.targetChapter = targetChapter
        self.existingLocations = existingLocations
    }
}

public enum ConflictResolution: Sendable {
    case moveHere
    case reuseInBoth
    case cancel
}

public enum StoryBoardViewMode: String, CaseIterable, Identifiable, Sendable {
    case board = "Board"
    case outline = "Outline"

    public var id: String { rawValue }
}

public struct StoryScratchpadIdea: Identifiable, Equatable, Sendable {
    public let id: String
    public let projectId: String
    public var title: String
    public var notes: String
    public var estimatedPages: Int
    public var sortOrder: Int
    public var createdAt: Double
    public var updatedAt: Double

    public init(
        id: String = UUID().uuidString,
        projectId: String,
        title: String,
        notes: String = "",
        estimatedPages: Int = 2,
        sortOrder: Int = 0,
        createdAt: Double = Date().timeIntervalSince1970,
        updatedAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.projectId = projectId
        self.title = title
        self.notes = notes
        self.estimatedPages = estimatedPages
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
