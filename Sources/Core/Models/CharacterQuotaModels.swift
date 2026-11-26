import Foundation

// MARK: - Character Tag Quotas & Dynamic Category Overview

public struct CharacterTagQuota: Identifiable, Equatable, Sendable {
    public var id: String { "\(characterId)::\(tagName.lowercased())" }
    public let projectId: String
    public let characterId: String
    public var tagName: String
    public var requiredCount: Int
    public var createdAt: Double
    public var updatedAt: Double

    public init(
        projectId: String,
        characterId: String,
        tagName: String,
        requiredCount: Int,
        createdAt: Double = Date().timeIntervalSince1970,
        updatedAt: Double = Date().timeIntervalSince1970
    ) {
        self.projectId = projectId
        self.characterId = characterId
        self.tagName = tagName
        self.requiredCount = requiredCount
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public enum CharacterQuotaCountScope: String, CaseIterable, Identifiable, Sendable {
    case allVault
    case inStory
    case unused

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .allVault: return "All Vault"
        case .inStory: return "In Story"
        case .unused: return "Unused"
        }
    }

    public var vaultStoryUsageFilter: StoryUsageFilter {
        switch self {
        case .allVault: return .all
        case .inStory: return .inStory
        case .unused: return .unassigned
        }
    }
}

public enum CharacterQuotaLayoutMode: String, CaseIterable, Identifiable, Sendable {
    case matrix
    case cards

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .matrix: return "Matrix"
        case .cards: return "Cards"
        }
    }
}

public enum CharacterOverviewMiniTab: Hashable, Identifiable, Sendable {
    case allQuotas
    case category(categoryId: String)

    public var id: String {
        switch self {
        case .allQuotas: return "all_quotas"
        case .category(let categoryId): return "cat.\(categoryId)"
        }
    }
}

public enum CharacterOverviewSelection: Equatable, Hashable, Sendable {
    case quotaCell(characterId: String, tagName: String)
    case characterSummary(characterId: String)
    case categorySummary(categoryId: String)
}

public struct CharacterTagQuotaStatus: Identifiable, Sendable {
    public var id: String { "\(characterId)::\(tagName.lowercased())" }
    public let characterId: String
    public let characterName: String
    public let tagName: String
    public let categoryId: String
    public let categoryDisplayName: String
    public let existingCount: Int
    public let requiredCount: Int
    public let matchingAssetIds: [String]

    public var fulfilledCappedCount: Int {
        min(existingCount, requiredCount)
    }

    public var remainingCount: Int {
        max(0, requiredCount - existingCount)
    }

    public var isMet: Bool {
        existingCount >= requiredCount
    }

    public var fulfillmentPercent: Double {
        guard requiredCount > 0 else { return 100.0 }
        return min(100.0, Double(existingCount) / Double(requiredCount) * 100.0)
    }
}

public struct CharacterQuotaCategorySummary: Identifiable, Sendable {
    public var id: String { categoryId }
    public let categoryId: String
    public let displayName: String
    public let shortTabTitle: String
    public let isSingleSelect: Bool
    public let tagNames: [String]
    public let statuses: [CharacterTagQuotaStatus]
    public let metRuleCount: Int
    public let totalRuleCount: Int
    public let totalFulfilledCappedCount: Int
    public let totalRequiredCount: Int
    public let totalMissingCount: Int

    public var fulfillmentPercent: Double {
        guard totalRequiredCount > 0 else { return 100.0 }
        return min(100.0, Double(totalFulfilledCappedCount) / Double(totalRequiredCount) * 100.0)
    }
}

public struct CharacterQuotaCharacterRollup: Identifiable, Sendable {
    public var id: String { character.id }
    public let character: VaultCharacter
    public let totalScopedAssets: Int
    public let quotaStatuses: [CharacterTagQuotaStatus]
    public let metRuleCount: Int
    public let totalRuleCount: Int
    public let totalFulfilledCappedCount: Int
    public let totalRequiredCount: Int
    public let totalMissingCount: Int
    public let activeCategoryIds: [String]

    public var fulfillmentPercent: Double {
        guard totalRequiredCount > 0 else { return 100.0 }
        return min(100.0, Double(totalFulfilledCappedCount) / Double(totalRequiredCount) * 100.0)
    }
}

public struct CharacterQuotaOverviewReport: Sendable {
    public let scope: CharacterQuotaCountScope
    public let leadOnly: Bool
    public let activeCategories: [CharacterQuotaCategorySummary]
    public let characterRollups: [CharacterQuotaCharacterRollup]
    public let statusesByKey: [String: CharacterTagQuotaStatus]
    public let totalQuotaRules: Int
    public let metQuotaRules: Int
    public let totalFulfilledCappedCount: Int
    public let totalRequiredCount: Int
    public let totalMissingCount: Int

    public var overallFulfillmentPercent: Double {
        guard totalRequiredCount > 0 else { return 100.0 }
        return min(100.0, Double(totalFulfilledCappedCount) / Double(totalRequiredCount) * 100.0)
    }

    public func status(characterId: String, tagName: String) -> CharacterTagQuotaStatus? {
        statusesByKey["\(characterId)::\(tagName.lowercased())"]
    }

    public func categorySummary(categoryId: String) -> CharacterQuotaCategorySummary? {
        activeCategories.first(where: { $0.categoryId == categoryId })
    }

    public func characterRollup(characterId: String) -> CharacterQuotaCharacterRollup? {
        characterRollups.first(where: { $0.character.id == characterId })
    }
}

// MARK: - Character Quota Computation & Export Engine

public enum CharacterQuotaEngine {

    public static func shortTabTitle(forCategoryId categoryId: String, fallbackDisplayName: String) -> String {
        switch categoryId.lowercased() {
        case "pose": return "Poses"
        case "action": return "Actions"
        case "emotion": return "Expressions"
        case "camera": return "Framing"
        case "camera_angle": return "Angles"
        case "format": return "Format"
        case "clothing": return "Clothing"
        case "character": return "Traits"
        case "context": return "Settings"
        case "objects": return "Objects"
        case "adult": return "Adult (18+)"
        case "workflow": return "Workflow"
        case "custom": return "Custom"
        case "combination": return "Combos"
        default: return fallbackDisplayName
        }
    }

    public static func resolvedCategoryId(forTag tagName: String, tagCategoryMap: [String: String]) -> String {
        if let cat = TagTaxonomy.category(forTagName: tagName) {
            return cat.id
        }
        if let mapped = tagCategoryMap[tagName.lowercased()],
           let cat = TagTaxonomy.category(forCategoryId: mapped) {
            return cat.id
        }
        return "custom"
    }

    public static func buildReport(
        characters: [VaultCharacter],
        assets: [VaultAsset],
        quotas: [CharacterTagQuota],
        tagCategoryMap: [String: String],
        scope: CharacterQuotaCountScope = .allVault,
        leadOnly: Bool = false
    ) -> CharacterQuotaOverviewReport {
        let validCharacterIds = Set(characters.map(\.id))
        let charactersById = Dictionary(uniqueKeysWithValues: characters.map { ($0.id, $0) })

        // Filter assets by scope
        let scopedAssets = assets.filter { asset in
            switch scope {
            case .allVault: return true
            case .inStory: return asset.isInStory
            case .unused: return !asset.isInStory
            }
        }

        // Index scoped asset IDs by character and (character, tagLower)
        var scopedAssetCountByChar: [String: Int] = [:]
        var assetIdsByCharAndTag: [String: [String]] = [:]

        for asset in scopedAssets {
            let charIds: [String] = leadOnly
                ? [asset.characterId].compactMap { $0 }.filter { validCharacterIds.contains($0) }
                : asset.allCharacterIds.filter { validCharacterIds.contains($0) }

            guard !charIds.isEmpty else { continue }
            var uniqueTagLowers: Set<String> = []
            for raw in asset.tags {
                let lower = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if !lower.isEmpty { uniqueTagLowers.insert(lower) }
            }

            for cid in charIds {
                scopedAssetCountByChar[cid, default: 0] += 1
                for tagLower in uniqueTagLowers {
                    assetIdsByCharAndTag["\(cid)::\(tagLower)", default: []].append(asset.id)
                }
            }
        }

        // Only consider positive quotas belonging to active project characters
        let activeQuotas = quotas.filter { $0.requiredCount > 0 && validCharacterIds.contains($0.characterId) }

        var statusesByKey: [String: CharacterTagQuotaStatus] = [:]
        var statusesByCatId: [String: [CharacterTagQuotaStatus]] = [:]
        var tagNamesByCatAndLower: [String: [String: String]] = [:]
        var statusesByCharId: [String: [CharacterTagQuotaStatus]] = [:]

        for quota in activeQuotas {
            let tagLower = quota.tagName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let key = "\(quota.characterId)::\(tagLower)"
            let catId = resolvedCategoryId(forTag: quota.tagName, tagCategoryMap: tagCategoryMap)
            let catDef = TagTaxonomy.category(forCategoryId: catId)
            let catDisplay = catDef?.displayName ?? "Custom & Production"
            let charName = charactersById[quota.characterId]?.name ?? "Character"
            let matchingIds = assetIdsByCharAndTag[key] ?? []

            let status = CharacterTagQuotaStatus(
                characterId: quota.characterId,
                characterName: charName,
                tagName: quota.tagName,
                categoryId: catId,
                categoryDisplayName: catDisplay,
                existingCount: matchingIds.count,
                requiredCount: quota.requiredCount,
                matchingAssetIds: matchingIds
            )
            statusesByKey[key] = status
            statusesByCatId[catId, default: []].append(status)
            statusesByCharId[quota.characterId, default: []].append(status)
            if tagNamesByCatAndLower[catId]?[tagLower] == nil {
                tagNamesByCatAndLower[catId, default: [:]][tagLower] = quota.tagName
            }
        }

        // Build strictly active categories sorted in canonical TagTaxonomy order
        var activeCategories: [CharacterQuotaCategorySummary] = []
        for cat in TagTaxonomy.categories {
            guard let rawStatuses = statusesByCatId[cat.id], !rawStatuses.isEmpty else { continue }

            let canonicalOrder = Dictionary(
                cat.tags.enumerated().map { ($0.element.lowercased(), $0.offset) },
                uniquingKeysWith: { first, _ in first }
            )
            let lowerToName = tagNamesByCatAndLower[cat.id] ?? [:]
            let sortedTagNames = lowerToName.keys.sorted { a, b in
                let idxA = canonicalOrder[a] ?? Int.max
                let idxB = canonicalOrder[b] ?? Int.max
                if idxA != idxB { return idxA < idxB }
                return (lowerToName[a] ?? a).localizedCaseInsensitiveCompare(lowerToName[b] ?? b) == .orderedAscending
            }.compactMap { lowerToName[$0] }

            let metRules = rawStatuses.filter(\.isMet).count
            let totalFulfilled = rawStatuses.reduce(0) { $0 + $1.fulfilledCappedCount }
            let totalRequired = rawStatuses.reduce(0) { $0 + $1.requiredCount }
            let totalMissing = rawStatuses.reduce(0) { $0 + $1.remainingCount }

            activeCategories.append(
                CharacterQuotaCategorySummary(
                    categoryId: cat.id,
                    displayName: cat.displayName,
                    shortTabTitle: shortTabTitle(forCategoryId: cat.id, fallbackDisplayName: cat.displayName),
                    isSingleSelect: cat.isSingleSelect,
                    tagNames: sortedTagNames,
                    statuses: rawStatuses,
                    metRuleCount: metRules,
                    totalRuleCount: rawStatuses.count,
                    totalFulfilledCappedCount: totalFulfilled,
                    totalRequiredCount: totalRequired,
                    totalMissingCount: totalMissing
                )
            )
        }

        let categoryOrder = Dictionary(
            TagTaxonomy.categories.enumerated().map { ($0.element.id, $0.offset) },
            uniquingKeysWith: { first, _ in first }
        )

        let characterRollups: [CharacterQuotaCharacterRollup] = characters.map { char in
            let charStatuses = (statusesByCharId[char.id] ?? []).sorted { lhs, rhs in
                let cA = categoryOrder[lhs.categoryId] ?? Int.max
                let cB = categoryOrder[rhs.categoryId] ?? Int.max
                if cA != cB { return cA < cB }
                if lhs.remainingCount != rhs.remainingCount { return lhs.remainingCount > rhs.remainingCount }
                return lhs.tagName.localizedCaseInsensitiveCompare(rhs.tagName) == .orderedAscending
            }
            let activeCatIds = Array(Set(charStatuses.map(\.categoryId))).sorted {
                (categoryOrder[$0] ?? Int.max) < (categoryOrder[$1] ?? Int.max)
            }
            return CharacterQuotaCharacterRollup(
                character: char,
                totalScopedAssets: scopedAssetCountByChar[char.id] ?? 0,
                quotaStatuses: charStatuses,
                metRuleCount: charStatuses.filter(\.isMet).count,
                totalRuleCount: charStatuses.count,
                totalFulfilledCappedCount: charStatuses.reduce(0) { $0 + $1.fulfilledCappedCount },
                totalRequiredCount: charStatuses.reduce(0) { $0 + $1.requiredCount },
                totalMissingCount: charStatuses.reduce(0) { $0 + $1.remainingCount },
                activeCategoryIds: activeCatIds
            )
        }

        let allStatuses = Array(statusesByKey.values)
        return CharacterQuotaOverviewReport(
            scope: scope,
            leadOnly: leadOnly,
            activeCategories: activeCategories,
            characterRollups: characterRollups,
            statusesByKey: statusesByKey,
            totalQuotaRules: allStatuses.count,
            metQuotaRules: allStatuses.filter(\.isMet).count,
            totalFulfilledCappedCount: allStatuses.reduce(0) { $0 + $1.fulfilledCappedCount },
            totalRequiredCount: allStatuses.reduce(0) { $0 + $1.requiredCount },
            totalMissingCount: allStatuses.reduce(0) { $0 + $1.remainingCount }
        )
    }

    // MARK: - Exports

    public static func renderMissingShotList(
        projectName: String,
        report: CharacterQuotaOverviewReport
    ) -> String {
        var lines: [String] = []
        lines.append("RENDER SHOT LIST — \(projectName) [\(report.scope.label)\(report.leadOnly ? " · Lead Only" : "")]")
        lines.append("")

        var anyMissing = false
        for rollup in report.characterRollups {
            let missing = rollup.quotaStatuses.filter { !$0.isMet }
            guard !missing.isEmpty else { continue }
            anyMissing = true
            lines.append("## \(rollup.character.name) (Need \(rollup.totalMissingCount) render(s))")
            for status in missing {
                lines.append("- \(status.categoryDisplayName): #\(status.tagName) — \(status.existingCount)/\(status.requiredCount) (need \(status.remainingCount) more)")
            }
            lines.append("")
        }

        if !anyMissing {
            lines.append("All active character tag quotas are currently met!")
        }
        return lines.joined(separator: "\n")
    }

    public static func renderQuotaMarkdownReport(
        projectName: String,
        report: CharacterQuotaOverviewReport
    ) -> String {
        var lines: [String] = []
        lines.append("# Character Tag Quotas Report — \(projectName)")
        lines.append("")
        lines.append("- **Scope:** \(report.scope.label)\(report.leadOnly ? " (Lead Only)" : " (Lead + Co-Star)")")
        lines.append(String(format: "- **Overall Fulfillment:** %.0f%% (%d/%d quotas met · %d renders remaining)", report.overallFulfillmentPercent, report.metQuotaRules, report.totalQuotaRules, report.totalMissingCount))
        lines.append("")

        if !report.activeCategories.isEmpty {
            lines.append("## Active Categories")
            for cat in report.activeCategories {
                lines.append(String(format: "- **%@ (%@):** %.0f%% (%d/%d met · %d missing)", cat.displayName, cat.shortTabTitle, cat.fulfillmentPercent, cat.metRuleCount, cat.totalRuleCount, cat.totalMissingCount))
            }
            lines.append("")
        }

        lines.append("## By Character")
        for rollup in report.characterRollups where rollup.totalRuleCount > 0 {
            lines.append(String(format: "### %@ — %.0f%% (%d/%d quotas met · %d missing)", rollup.character.name, rollup.fulfillmentPercent, rollup.metRuleCount, rollup.totalRuleCount, rollup.totalMissingCount))
            for status in rollup.quotaStatuses {
                let mark = status.isMet ? "✓" : "need \(status.remainingCount)"
                lines.append("- **#\(status.tagName)** (\(status.categoryDisplayName)): \(status.existingCount)/\(status.requiredCount) (\(mark))")
            }
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }
}
