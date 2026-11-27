import Foundation
import CryptoKit

// MARK: - Vault Overview Modes, Thresholds & Selection

public enum VaultOverviewViewMode: String, CaseIterable, Identifiable, Sendable {
    case statusHealth
    case poolReserve
    case duplicates
    case tagsTaxonomy
    case modelsSpecs

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .statusHealth: return "Status & Health"
        case .poolReserve: return "Pool & Reserve"
        case .duplicates: return "Duplicates"
        case .tagsTaxonomy: return "Tags & Taxonomy"
        case .modelsSpecs: return "Models & Specs"
        }
    }
}

public struct VaultAuditThresholds: Codable, Equatable, Sendable {
    public var minResolutionPx: Int
    public var targetAspectRatio: Double
    public var aspectRatioTolerancePercent: Double
    public var minTagsPerAsset: Int
    public var lowCharacterReserveCount: Int

    public static let `default` = VaultAuditThresholds(
        minResolutionPx: 1200,
        targetAspectRatio: 2.0 / 3.0,
        aspectRatioTolerancePercent: 10.0,
        minTagsPerAsset: 3,
        lowCharacterReserveCount: 5
    )

    public init(
        minResolutionPx: Int = 1200,
        targetAspectRatio: Double = 2.0 / 3.0,
        aspectRatioTolerancePercent: Double = 10.0,
        minTagsPerAsset: Int = 3,
        lowCharacterReserveCount: Int = 5
    ) {
        self.minResolutionPx = minResolutionPx
        self.targetAspectRatio = targetAspectRatio
        self.aspectRatioTolerancePercent = aspectRatioTolerancePercent
        self.minTagsPerAsset = minTagsPerAsset
        self.lowCharacterReserveCount = lowCharacterReserveCount
    }

    public func isLowResolution(_ asset: VaultAsset) -> Bool {
        asset.width <= 0 || asset.height <= 0 || min(asset.width, asset.height) < minResolutionPx
    }

    public func isAspectOutlier(_ asset: VaultAsset) -> Bool {
        guard asset.width > 0, asset.height > 0, targetAspectRatio > 0 else { return false }
        let ratio = Double(asset.width) / Double(asset.height)
        let deviationPercent = abs(ratio - targetAspectRatio) / targetAspectRatio * 100.0
        return deviationPercent > aspectRatioTolerancePercent
    }

    public func isUnderTagged(_ asset: VaultAsset) -> Bool {
        asset.tags.count < minTagsPerAsset
    }
}

public enum VaultDuplicateSensitivity: String, CaseIterable, Identifiable, Sendable {
    case strict
    case balanced
    case loose

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .strict: return "Strict (≤ 4)"
        case .balanced: return "Balanced (≤ 8)"
        case .loose: return "Loose (≤ 12)"
        }
    }

    public var shortLabel: String {
        switch self {
        case .strict: return "Strict"
        case .balanced: return "Balanced"
        case .loose: return "Loose"
        }
    }

    public var maxHammingDistance: Int {
        switch self {
        case .strict: return 4
        case .balanced: return 8
        case .loose: return 12
        }
    }
}

public enum VaultReserveSortMode: String, CaseIterable, Identifiable, Sendable {
    case unusedAscending
    case totalDescending
    case storageDescending
    case name

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .unusedAscending: return "Lowest Reserve"
        case .totalDescending: return "Most Assets"
        case .storageDescending: return "Largest Storage"
        case .name: return "Name A–Z"
        }
    }
}

public enum VaultHygieneCheckKind: String, CaseIterable, Identifiable, Sendable {
    case missingFiles
    case metadataOutOfSync
    case lowResolution
    case aspectOutliers
    case untagged
    case underTagged
    case noCharacter
    case noPrompt

    public var id: String { rawValue }
}

public enum VaultAuditSeverity: String, Sendable {
    case error
    case warning
    case info
    case ok
}

public enum VaultOverviewSelection: Equatable, Hashable, Sendable {
    case hygieneCheck(VaultHygieneCheckKind)
    case characterReserve(characterId: String)
    case unassignedPool
    case unusedGems
    case duplicateCluster(clusterKey: String)
    case tagCategory(categoryId: String)
    case tagDetail(tagName: String)
    case tagMergeCandidate(sourceTag: String, targetTag: String)
    case modelGroup(modelName: String)
    case sourceToolGroup(sourceTool: String)
}

// MARK: - Analytics Result Structures

public struct VaultHealthScore: Sendable {
    public let score: Int
    public let gradeLabel: String
    public let totalPenalty: Int
}

public struct VaultHygieneCheckRow: Identifiable, Sendable {
    public var id: String { kind.rawValue }
    public let kind: VaultHygieneCheckKind
    public let title: String
    public let subtitle: String
    public let count: Int
    public let severity: VaultAuditSeverity
    public let requiresDiskScan: Bool
    public let isDiskScanAvailable: Bool
    public let assetIds: [String]
    public let quickFilter: VaultQuickIssueFilter?
}

public struct VaultWorkflowBreakdown: Sendable {
    public let openCount: Int
    public let reworkCount: Int
    public let upscalingCount: Int
    public let finishedCount: Int
    public let totalCount: Int
}

public struct VaultCharacterReserveRow: Identifiable, Sendable {
    public var id: String { character.id }
    public let character: VaultCharacter
    public let totalAssets: Int
    public let inStoryCount: Int
    public let unusedCount: Int
    public let leadCount: Int
    public let coStarCount: Int
    public let finishedCount: Int
    public let reworkCount: Int
    public let upscalingCount: Int
    public let lowResCount: Int
    public let totalBytes: Int64
    public let isLowReserve: Bool
    public let assetIds: [String]
    public let unusedAssetIds: [String]
}

public struct VaultDuplicateCluster: Identifiable, Sendable {
    public let id: String // deterministic clusterKey
    public let assets: [VaultAsset]
    public let recommendedKeepAssetId: String
    public let protectedAssetIds: Set<String>
    public let trashableAssets: [VaultAsset]
    public let reclaimableBytes: Int64
    public let minHammingDistance: Int
    public let hasExactPixelMatch: Bool
    public let isDismissed: Bool
}

public struct VaultTagCountItem: Identifiable, Hashable, Sendable {
    public var id: String { name.lowercased() }
    public let name: String
    public let count: Int
}

public struct VaultTagCategoryCoverage: Identifiable, Sendable {
    public var id: String { category.id }
    public let category: TagCategoryDefinition
    public let coveredAssetCount: Int
    public let coveragePercent: Double
    public let usedTagCount: Int
    public let totalKnownTagCount: Int
    public let topTags: [VaultTagCountItem]
}

public struct VaultTagUsageRow: Identifiable, Hashable, Sendable {
    public var id: String { name.lowercased() }
    public let name: String
    public let categoryId: String
    public let categoryDisplayName: String
    public let count: Int
    public let isCanonical: Bool
}

public struct VaultTagMergeCandidate: Identifiable, Hashable, Sendable {
    public var id: String { "\(sourceTag.lowercased())->\(targetTag.lowercased())" }
    public let sourceTag: String
    public let sourceCount: Int
    public let targetTag: String
    public let targetCount: Int
    public let targetIsCanonical: Bool
    public let reason: String
}

public struct VaultModelStatsRow: Identifiable, Sendable {
    public var id: String { isUnknown ? "__unknown__" : modelName.lowercased() }
    public let modelName: String
    public let isUnknown: Bool
    public let totalCount: Int
    public let inStoryCount: Int
    public let unusedCount: Int
    public let hitRatePercent: Double
    public let avgMegapixels: Double
    public let totalBytes: Int64
    public let assetIds: [String]
}

public struct VaultSourceToolStatsRow: Identifiable, Sendable {
    public var id: String { sourceTool.lowercased() }
    public let sourceTool: String
    public let totalCount: Int
    public let inStoryCount: Int
    public let unusedCount: Int
    public let hitRatePercent: Double
    public let totalBytes: Int64
    public let assetIds: [String]
}

public struct VaultDistributionBucket: Identifiable, Sendable {
    public let id: String
    public let label: String
    public let count: Int
    public let percent: Double
    public let totalBytes: Int64
    public let assetIds: [String]
}

public struct VaultFormatStatsRow: Identifiable, Sendable {
    public let id: String
    public let formatLabel: String
    public let count: Int
    public let percent: Double
    public let totalBytes: Int64
    public let avgBytes: Int64
    public let assetIds: [String]
}

public struct VaultImportTimelineBucket: Identifiable, Sendable {
    public let id: String
    public let label: String
    public let totalCount: Int
    public let inStoryCount: Int
    public let sortKey: Double
}

public struct VaultComprehensiveAnalytics: Sendable {
    public let totalAssets: Int
    public let inStoryCount: Int
    public let unusedCount: Int
    public let totalBytes: Int64

    public let workflowBreakdown: VaultWorkflowBreakdown
    public let healthScore: VaultHealthScore
    public let hygieneChecks: [VaultHygieneCheckRow]
    public let hasDiskHealthScan: Bool

    public let unassignedAssetIds: [String]
    public let unusedGemAssetIds: [String]
    public let characterReserveRows: [VaultCharacterReserveRow]
    public let lowReserveCharacterCount: Int

    public let allDuplicateClusters: [VaultDuplicateCluster]
    public let activeDuplicateClusters: [VaultDuplicateCluster]
    public let dismissedDuplicateClusters: [VaultDuplicateCluster]
    public let totalDuplicateAssetsCount: Int
    public let reclaimableDuplicateBytes: Int64

    public let categoryCoverage: [VaultTagCategoryCoverage]
    public let topTags: [VaultTagUsageRow]
    public let underTaggedAssetIds: [String]
    public let unusedCustomTags: [VaultTagUsageRow]
    public let tagMergeCandidates: [VaultTagMergeCandidate]

    public let modelStats: [VaultModelStatsRow]
    public let sourceToolStats: [VaultSourceToolStatsRow]
    public let resolutionBuckets: [VaultDistributionBucket]
    public let formatStats: [VaultFormatStatsRow]
    public let importTimeline: [VaultImportTimelineBucket]

    public func hygieneCheck(for kind: VaultHygieneCheckKind) -> VaultHygieneCheckRow? {
        hygieneChecks.first(where: { $0.kind == kind })
    }

    public func sortedCharacterRows(by sortMode: VaultReserveSortMode) -> [VaultCharacterReserveRow] {
        characterReserveRows.sorted { lhs, rhs in
            switch sortMode {
            case .unusedAscending:
                if lhs.unusedCount != rhs.unusedCount { return lhs.unusedCount < rhs.unusedCount }
                if lhs.totalAssets != rhs.totalAssets { return lhs.totalAssets > rhs.totalAssets }
                return lhs.character.name.localizedCaseInsensitiveCompare(rhs.character.name) == .orderedAscending
            case .totalDescending:
                if lhs.totalAssets != rhs.totalAssets { return lhs.totalAssets > rhs.totalAssets }
                return lhs.character.name.localizedCaseInsensitiveCompare(rhs.character.name) == .orderedAscending
            case .storageDescending:
                if lhs.totalBytes != rhs.totalBytes { return lhs.totalBytes > rhs.totalBytes }
                return lhs.character.name.localizedCaseInsensitiveCompare(rhs.character.name) == .orderedAscending
            case .name:
                return lhs.character.name.localizedCaseInsensitiveCompare(rhs.character.name) == .orderedAscending
            }
        }
    }
}

// MARK: - Analytics Computation Engine (Pure & Zero Disk I/O)

public enum VaultOverviewEngine {

    public static func isUnusedGem(_ asset: VaultAsset, thresholds: VaultAuditThresholds) -> Bool {
        !asset.isInStory && !asset.tags.isEmpty && !thresholds.isLowResolution(asset)
    }

    public static func buildAnalytics(
        assets: [VaultAsset],
        characters: [VaultCharacter],
        tags: [VaultTag],
        healthReport: VaultHealthReport?,
        dismissedDuplicateKeys: Set<String>,
        duplicateSensitivity: VaultDuplicateSensitivity = .balanced,
        thresholds: VaultAuditThresholds = .default
    ) -> VaultComprehensiveAnalytics {
        let inStoryCount = assets.filter(\.isInStory).count
        let unusedCount = assets.count - inStoryCount
        let totalBytes = assets.reduce(Int64(0)) { $0 + max(0, $1.fileSize) }

        // Workflow stage breakdown
        var openCount = 0
        var reworkCount = 0
        var upscalingCount = 0
        var finishedCount = 0
        for asset in assets {
            switch asset.workflowStage {
            case .none: openCount += 1
            case .rework: reworkCount += 1
            case .upscaling: upscalingCount += 1
            case .ready: finishedCount += 1
            }
        }
        let workflowBreakdown = VaultWorkflowBreakdown(
            openCount: openCount,
            reworkCount: reworkCount,
            upscalingCount: upscalingCount,
            finishedCount: finishedCount,
            totalCount: assets.count
        )

        // Hygiene checks
        let validAssetIds = Set(assets.map(\.id))
        let missingIds = (healthReport?.missingFileAssets ?? []).map(\.id).filter { validAssetIds.contains($0) }
        let outOfSyncIds = (healthReport?.metadataOutOfSyncAssets ?? []).map(\.id).filter { validAssetIds.contains($0) }

        var lowResIds: [String] = []
        var aspectOutlierIds: [String] = []
        var untaggedIds: [String] = []
        var underTaggedIds: [String] = []
        var noCharIds: [String] = []
        var noPromptIds: [String] = []
        var unusedGemIds: [String] = []

        for asset in assets {
            if thresholds.isLowResolution(asset) { lowResIds.append(asset.id) }
            if thresholds.isAspectOutlier(asset) { aspectOutlierIds.append(asset.id) }
            if asset.tags.isEmpty { untaggedIds.append(asset.id) }
            if thresholds.isUnderTagged(asset) { underTaggedIds.append(asset.id) }
            if !asset.hasAnyCharacter { noCharIds.append(asset.id) }
            if (asset.prompt ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                noPromptIds.append(asset.id)
            }
            if isUnusedGem(asset, thresholds: thresholds) {
                unusedGemIds.append(asset.id)
            }
        }

        let hasDiskScan = healthReport != nil
        let hygieneChecks: [VaultHygieneCheckRow] = [
            VaultHygieneCheckRow(
                kind: .missingFiles,
                title: "Missing Disk Files",
                subtitle: hasDiskScan ? "Database records whose image file is missing on disk" : "Run disk scan to verify file paths",
                count: missingIds.count,
                severity: !hasDiskScan ? .info : (missingIds.isEmpty ? .ok : .error),
                requiresDiskScan: true,
                isDiskScanAvailable: hasDiskScan,
                assetIds: missingIds,
                quickFilter: .missingFile
            ),
            VaultHygieneCheckRow(
                kind: .metadataOutOfSync,
                title: "Metadata Out-of-Sync",
                subtitle: hasDiskScan ? "PNG iTXt / JPEG IPTC differs from DB tags or character" : "Run disk scan to inspect embedded metadata",
                count: outOfSyncIds.count,
                severity: !hasDiskScan ? .info : (outOfSyncIds.isEmpty ? .ok : .warning),
                requiresDiskScan: true,
                isDiskScanAvailable: hasDiskScan,
                assetIds: outOfSyncIds,
                quickFilter: .metadataOutOfSync
            ),
            VaultHygieneCheckRow(
                kind: .lowResolution,
                title: "Low Resolution (< \(thresholds.minResolutionPx) px)",
                subtitle: "Smallest side below \(thresholds.minResolutionPx) px print minimum",
                count: lowResIds.count,
                severity: lowResIds.isEmpty ? .ok : .warning,
                requiresDiskScan: false,
                isDiskScanAvailable: true,
                assetIds: lowResIds,
                quickFilter: .lowResolution
            ),
            VaultHygieneCheckRow(
                kind: .aspectOutliers,
                title: "Aspect Ratio Outliers",
                subtitle: String(format: "Outside 2:3 comic portrait (±%.0f%% tolerance)", thresholds.aspectRatioTolerancePercent),
                count: aspectOutlierIds.count,
                severity: aspectOutlierIds.isEmpty ? .ok : .info,
                requiresDiskScan: false,
                isDiskScanAvailable: true,
                assetIds: aspectOutlierIds,
                quickFilter: .aspectOutlier
            ),
            VaultHygieneCheckRow(
                kind: .untagged,
                title: "Untagged Assets",
                subtitle: "Images with 0 tags attached",
                count: untaggedIds.count,
                severity: untaggedIds.isEmpty ? .ok : .warning,
                requiresDiskScan: false,
                isDiskScanAvailable: true,
                assetIds: untaggedIds,
                quickFilter: .untagged
            ),
            VaultHygieneCheckRow(
                kind: .underTagged,
                title: "Under-Tagged (< \(thresholds.minTagsPerAsset) Tags)",
                subtitle: "Harder to surface via Story drawer & tag filters",
                count: underTaggedIds.count,
                severity: underTaggedIds.isEmpty ? .ok : .info,
                requiresDiskScan: false,
                isDiskScanAvailable: true,
                assetIds: underTaggedIds,
                quickFilter: .underTagged
            ),
            VaultHygieneCheckRow(
                kind: .noCharacter,
                title: "No Character Assigned",
                subtitle: "Missing both Primary Lead and Co-Star character links",
                count: noCharIds.count,
                severity: noCharIds.isEmpty ? .ok : .warning,
                requiresDiskScan: false,
                isDiskScanAvailable: true,
                assetIds: noCharIds,
                quickFilter: nil
            ),
            VaultHygieneCheckRow(
                kind: .noPrompt,
                title: "Missing AI Prompt",
                subtitle: "No positive prompt text recorded in database",
                count: noPromptIds.count,
                severity: noPromptIds.isEmpty ? .ok : .info,
                requiresDiskScan: false,
                isDiskScanAvailable: true,
                assetIds: noPromptIds,
                quickFilter: .noPrompt
            )
        ]

        // Character Pool & Reserve
        let characterReserveRows: [VaultCharacterReserveRow] = characters.map { character in
            var matching: [VaultAsset] = []
            var inStory = 0
            var unusedIds: [String] = []
            var lead = 0
            var coStar = 0
            var finished = 0
            var rework = 0
            var upscaling = 0
            var lowRes = 0
            var bytes: Int64 = 0

            for asset in assets where asset.containsCharacter(character.id) {
                matching.append(asset)
                if asset.isInStory {
                    inStory += 1
                } else {
                    unusedIds.append(asset.id)
                }
                if asset.characterId == character.id {
                    lead += 1
                } else if asset.secondaryCharacterIds.contains(character.id) {
                    coStar += 1
                }
                switch asset.workflowStage {
                case .ready: finished += 1
                case .rework: rework += 1
                case .upscaling: upscaling += 1
                case .none: break
                }
                if thresholds.isLowResolution(asset) { lowRes += 1 }
                bytes += max(0, asset.fileSize)
            }

            let unused = unusedIds.count
            return VaultCharacterReserveRow(
                character: character,
                totalAssets: matching.count,
                inStoryCount: inStory,
                unusedCount: unused,
                leadCount: lead,
                coStarCount: coStar,
                finishedCount: finished,
                reworkCount: rework,
                upscalingCount: upscaling,
                lowResCount: lowRes,
                totalBytes: bytes,
                isLowReserve: unused < thresholds.lowCharacterReserveCount,
                assetIds: matching.map(\.id),
                unusedAssetIds: unusedIds
            )
        }
        let lowReserveCharacterCount = characterReserveRows.filter(\.isLowReserve).count

        // Health Score (0-100)
        let healthScore = computeHealthScore(
            totalAssets: assets.count,
            missingCount: missingIds.count,
            outOfSyncCount: outOfSyncIds.count,
            lowResCount: lowResIds.count,
            aspectOutlierCount: aspectOutlierIds.count,
            untaggedCount: untaggedIds.count,
            underTaggedCount: underTaggedIds.count,
            noCharCount: noCharIds.count,
            lowReserveCharacterCount: lowReserveCharacterCount
        )

        // Near-Duplicate & Exact Pixel Clusters
        let allDuplicateClusters = buildDuplicateClusters(
            assets: assets,
            sensitivity: duplicateSensitivity,
            dismissedKeys: dismissedDuplicateKeys
        )
        let activeDuplicateClusters = allDuplicateClusters.filter { !$0.isDismissed }
        let dismissedDuplicateClusters = allDuplicateClusters.filter(\.isDismissed)
        let totalDuplicateAssetsCount = activeDuplicateClusters.reduce(0) { $0 + $1.assets.count }
        let reclaimableDuplicateBytes = activeDuplicateClusters.reduce(Int64(0)) { $0 + $1.reclaimableBytes }

        // Tags & Taxonomy
        let tagAnalytics = buildTagAnalytics(
            assets: assets,
            tags: tags,
            underTaggedAssetIds: underTaggedIds
        )

        // Models, Source Tools, Resolution Buckets, File Formats & Import Timeline
        let modelStats = buildModelStats(assets: assets)
        let sourceToolStats = buildSourceToolStats(assets: assets)
        let resolutionBuckets = buildResolutionBuckets(assets: assets, minResolutionPx: thresholds.minResolutionPx)
        let formatStats = buildFormatStats(assets: assets)
        let importTimeline = buildImportTimeline(assets: assets)

        return VaultComprehensiveAnalytics(
            totalAssets: assets.count,
            inStoryCount: inStoryCount,
            unusedCount: unusedCount,
            totalBytes: totalBytes,
            workflowBreakdown: workflowBreakdown,
            healthScore: healthScore,
            hygieneChecks: hygieneChecks,
            hasDiskHealthScan: hasDiskScan,
            unassignedAssetIds: noCharIds,
            unusedGemAssetIds: unusedGemIds,
            characterReserveRows: characterReserveRows,
            lowReserveCharacterCount: lowReserveCharacterCount,
            allDuplicateClusters: allDuplicateClusters,
            activeDuplicateClusters: activeDuplicateClusters,
            dismissedDuplicateClusters: dismissedDuplicateClusters,
            totalDuplicateAssetsCount: totalDuplicateAssetsCount,
            reclaimableDuplicateBytes: reclaimableDuplicateBytes,
            categoryCoverage: tagAnalytics.categoryCoverage,
            topTags: tagAnalytics.topTags,
            underTaggedAssetIds: underTaggedIds,
            unusedCustomTags: tagAnalytics.unusedCustomTags,
            tagMergeCandidates: tagAnalytics.mergeCandidates,
            modelStats: modelStats,
            sourceToolStats: sourceToolStats,
            resolutionBuckets: resolutionBuckets,
            formatStats: formatStats,
            importTimeline: importTimeline
        )
    }

    // MARK: - Health Score

    private static func computeHealthScore(
        totalAssets: Int,
        missingCount: Int,
        outOfSyncCount: Int,
        lowResCount: Int,
        aspectOutlierCount: Int,
        untaggedCount: Int,
        underTaggedCount: Int,
        noCharCount: Int,
        lowReserveCharacterCount: Int
    ) -> VaultHealthScore {
        guard totalAssets > 0 else {
            return VaultHealthScore(score: 100, gradeLabel: "EMPTY", totalPenalty: 0)
        }

        let totalD = Double(totalAssets)
        func proportionalPenalty(_ count: Int, weight: Double, maxCap: Int, minIfNonZero: Int = 1) -> Int {
            guard count > 0 else { return 0 }
            let raw = Int(round((Double(count) / totalD) * weight))
            return min(maxCap, max(minIfNonZero, raw))
        }

        var penalty = 0
        penalty += proportionalPenalty(missingCount, weight: 60.0, maxCap: 35, minIfNonZero: 6)
        penalty += proportionalPenalty(outOfSyncCount, weight: 25.0, maxCap: 15, minIfNonZero: 2)
        penalty += proportionalPenalty(lowResCount, weight: 30.0, maxCap: 20, minIfNonZero: 3)
        penalty += proportionalPenalty(aspectOutlierCount, weight: 15.0, maxCap: 10, minIfNonZero: 1)
        penalty += proportionalPenalty(untaggedCount, weight: 25.0, maxCap: 15, minIfNonZero: 2)
        penalty += proportionalPenalty(underTaggedCount, weight: 10.0, maxCap: 6, minIfNonZero: 1)
        penalty += proportionalPenalty(noCharCount, weight: 18.0, maxCap: 10, minIfNonZero: 1)
        penalty += min(10, lowReserveCharacterCount * 2)

        let score = max(0, min(100, 100 - penalty))
        let grade: String
        if score >= 88 {
            grade = "EXCELLENT"
        } else if score >= 70 {
            grade = "HEALTHY"
        } else if score >= 45 {
            grade = "NEEDS CARE"
        } else {
            grade = "CRITICAL"
        }

        return VaultHealthScore(score: score, gradeLabel: grade, totalPenalty: penalty)
    }

    // MARK: - Duplicate Clustering (Union-Find on Exact Pixel Hash + Perceptual dHash)

    public static func clusterKey(for assetIds: [String]) -> String {
        let joined = assetIds.sorted().joined(separator: ",")
        let digest = SHA256.hash(data: Data(joined.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return "dup." + String(hex.prefix(16))
    }

    private static func buildDuplicateClusters(
        assets: [VaultAsset],
        sensitivity: VaultDuplicateSensitivity,
        dismissedKeys: Set<String>
    ) -> [VaultDuplicateCluster] {
        let n = assets.count
        guard n >= 2 else { return [] }

        var parent = Array(0..<n)
        func find(_ x: Int) -> Int {
            var root = x
            while parent[root] != root {
                parent[root] = parent[parent[root]]
                root = parent[root]
            }
            return root
        }
        func unite(_ a: Int, _ b: Int) {
            let ra = find(a)
            let rb = find(b)
            if ra != rb {
                parent[rb] = ra
            }
        }

        // 1. Connect exact pixelHash matches
        var pixelGroups: [String: [Int]] = [:]
        for (idx, asset) in assets.enumerated() {
            let ph = asset.pixelHash.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !ph.isEmpty, ph != "0x0:unknown" else { continue }
            pixelGroups[ph, default: []].append(idx)
        }
        for indices in pixelGroups.values where indices.count >= 2 {
            let anchor = indices[0]
            for idx in indices.dropFirst() {
                unite(anchor, idx)
            }
        }

        // 2. Connect perceptual dHash matches (nonzero dHash only)
        let threshold = sensitivity.maxHammingDistance
        let dhashValues = assets.map(\.dhash)
        let validDhashIndices = dhashValues.indices.filter { dhashValues[$0] != 0 }

        if validDhashIndices.count >= 2 {
            for posA in 0..<(validDhashIndices.count - 1) {
                let idxA = validDhashIndices[posA]
                let hashA = dhashValues[idxA]
                for posB in (posA + 1)..<validDhashIndices.count {
                    let idxB = validDhashIndices[posB]
                    if (hashA ^ dhashValues[idxB]).nonzeroBitCount <= threshold {
                        unite(idxA, idxB)
                    }
                }
            }
        }

        // 3. Collect connected components of size >= 2
        var components: [Int: [Int]] = [:]
        for idx in 0..<n {
            components[find(idx), default: []].append(idx)
        }

        var clusters: [VaultDuplicateCluster] = []
        for memberIndices in components.values where memberIndices.count >= 2 {
            let members = memberIndices.map { assets[$0] }.sorted { lhs, rhs in
                if lhs.isInStory != rhs.isInStory { return lhs.isInStory && !rhs.isInStory }
                let areaL = lhs.width * lhs.height
                let areaR = rhs.width * rhs.height
                if areaL != areaR { return areaL > areaR }
                if lhs.tags.count != rhs.tags.count { return lhs.tags.count > rhs.tags.count }
                if lhs.hasAnyCharacter != rhs.hasAnyCharacter { return lhs.hasAnyCharacter && !rhs.hasAnyCharacter }
                let promptL = !(lhs.prompt ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                let promptR = !(rhs.prompt ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                if promptL != promptR { return promptL && !promptR }
                if lhs.fileSize != rhs.fileSize { return lhs.fileSize > rhs.fileSize }
                if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
                return lhs.id < rhs.id
            }

            guard let keep = members.first else { continue }
            let protectedIds = Set(members.filter(\.isInStory).map(\.id))
            let trashable = members.filter { $0.id != keep.id && !protectedIds.contains($0.id) }
            let reclaimable = trashable.reduce(Int64(0)) { $0 + max(0, $1.fileSize) }

            var hasExactPixelMatch = false
            var minDist = Int.max
            for i in 0..<(members.count - 1) {
                for j in (i + 1)..<members.count {
                    let a = members[i]
                    let b = members[j]
                    if !a.pixelHash.isEmpty && a.pixelHash != "0x0:unknown" && a.pixelHash == b.pixelHash {
                        hasExactPixelMatch = true
                        minDist = 0
                    } else if a.dhash != 0 && b.dhash != 0 {
                        let d = (a.dhash ^ b.dhash).nonzeroBitCount
                        if d < minDist { minDist = d }
                    }
                }
            }
            if minDist == Int.max { minDist = 0 }

            let key = clusterKey(for: members.map(\.id))
            clusters.append(
                VaultDuplicateCluster(
                    id: key,
                    assets: members,
                    recommendedKeepAssetId: keep.id,
                    protectedAssetIds: protectedIds,
                    trashableAssets: trashable,
                    reclaimableBytes: reclaimable,
                    minHammingDistance: minDist,
                    hasExactPixelMatch: hasExactPixelMatch,
                    isDismissed: dismissedKeys.contains(key)
                )
            )
        }

        return clusters.sorted { lhs, rhs in
            if lhs.reclaimableBytes != rhs.reclaimableBytes { return lhs.reclaimableBytes > rhs.reclaimableBytes }
            if lhs.assets.count != rhs.assets.count { return lhs.assets.count > rhs.assets.count }
            return lhs.id < rhs.id
        }
    }

    // MARK: - Tag Coverage, Unused Custom Tags & Near-Duplicate Candidates

    private struct TagAnalyticsBundle {
        let categoryCoverage: [VaultTagCategoryCoverage]
        let topTags: [VaultTagUsageRow]
        let unusedCustomTags: [VaultTagUsageRow]
        let mergeCandidates: [VaultTagMergeCandidate]
    }

    private static func buildTagAnalytics(
        assets: [VaultAsset],
        tags: [VaultTag],
        underTaggedAssetIds: [String]
    ) -> TagAnalyticsBundle {
        var storedCategoryByLower: [String: String] = [:]
        var displayNameByLower: [String: String] = [:]

        for cat in TagTaxonomy.categories {
            for tagName in cat.tags {
                storedCategoryByLower[tagName.lowercased()] = cat.id
                displayNameByLower[tagName.lowercased()] = tagName
            }
        }
        for tag in tags {
            let lower = tag.name.lowercased()
            if storedCategoryByLower[lower] == nil {
                storedCategoryByLower[lower] = TagTaxonomy.category(forCategoryId: tag.category)?.id ?? "custom"
            }
            if displayNameByLower[lower] == nil {
                displayNameByLower[lower] = tag.name
            }
        }

        var tagAssetCounts: [String: Int] = [:]
        var categoryCoveredAssetSets: [String: Set<String>] = [:]
        var categoryTagCounts: [String: [String: Int]] = [:]

        for asset in assets {
            var seenLowerForAsset: Set<String> = []
            for rawTag in asset.tags {
                let lower = rawTag.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                guard !lower.isEmpty, !seenLowerForAsset.contains(lower) else { continue }
                seenLowerForAsset.insert(lower)

                if displayNameByLower[lower] == nil {
                    displayNameByLower[lower] = rawTag
                }
                let catId = TagTaxonomy.category(forTagName: rawTag)?.id
                    ?? storedCategoryByLower[lower]
                    ?? "custom"
                tagAssetCounts[lower, default: 0] += 1
                categoryCoveredAssetSets[catId, default: []].insert(asset.id)
                categoryTagCounts[catId, default: [:]][lower, default: 0] += 1
            }
        }

        let totalAssetsD = max(1.0, Double(assets.count))
        let categoryCoverage: [VaultTagCategoryCoverage] = TagTaxonomy.categories.map { cat in
            let covered = assets.isEmpty ? 0 : (categoryCoveredAssetSets[cat.id]?.count ?? 0)
            let catTagMap = categoryTagCounts[cat.id] ?? [:]
            let topItems = catTagMap
                .sorted { lhs, rhs in
                    if lhs.value != rhs.value { return lhs.value > rhs.value }
                    return (displayNameByLower[lhs.key] ?? lhs.key).localizedCaseInsensitiveCompare(displayNameByLower[rhs.key] ?? rhs.key) == .orderedAscending
                }
                .prefix(4)
                .map { VaultTagCountItem(name: displayNameByLower[$0.key] ?? $0.key, count: $0.value) }

            let knownCount: Int = {
                let dbInCat = tags.filter {
                    (TagTaxonomy.category(forTagName: $0.name)?.id ?? TagTaxonomy.category(forCategoryId: $0.category)?.id ?? "custom") == cat.id
                }.count
                return max(cat.tags.count, dbInCat)
            }()

            return VaultTagCategoryCoverage(
                category: cat,
                coveredAssetCount: covered,
                coveragePercent: assets.isEmpty ? 0 : (Double(covered) / totalAssetsD) * 100.0,
                usedTagCount: catTagMap.count,
                totalKnownTagCount: knownCount,
                topTags: topItems
            )
        }

        let topTags: [VaultTagUsageRow] = tagAssetCounts
            .compactMap { lower, count -> VaultTagUsageRow? in
                guard count > 0 else { return nil }
                let name = displayNameByLower[lower] ?? lower
                let catId = TagTaxonomy.category(forTagName: name)?.id ?? storedCategoryByLower[lower] ?? "custom"
                let catName = TagTaxonomy.category(forCategoryId: catId)?.displayName ?? "Custom & Production"
                let isCanon = TagTaxonomy.category(forTagName: name) != nil
                return VaultTagUsageRow(name: name, categoryId: catId, categoryDisplayName: catName, count: count, isCanonical: isCanon)
            }
            .sorted { lhs, rhs in
                if lhs.count != rhs.count { return lhs.count > rhs.count }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }

        let unusedCustomTags: [VaultTagUsageRow] = tags
            .filter { tag in
                TagTaxonomy.category(forTagName: tag.name) == nil && (tagAssetCounts[tag.name.lowercased()] ?? 0) == 0
            }
            .map { tag in
                let catId = TagTaxonomy.category(forCategoryId: tag.category)?.id ?? "custom"
                let catName = TagTaxonomy.category(forCategoryId: catId)?.displayName ?? "Custom & Production"
                return VaultTagUsageRow(name: tag.name, categoryId: catId, categoryDisplayName: catName, count: 0, isCanonical: false)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }

        let mergeCandidates = findTagMergeCandidates(
            tags: tags,
            displayNameByLower: displayNameByLower,
            tagAssetCounts: tagAssetCounts
        )

        _ = underTaggedAssetIds // retained cleanly for caller symmetry
        return TagAnalyticsBundle(
            categoryCoverage: categoryCoverage,
            topTags: topTags,
            unusedCustomTags: unusedCustomTags,
            mergeCandidates: mergeCandidates
        )
    }

    private static func findTagMergeCandidates(
        tags: [VaultTag],
        displayNameByLower: [String: String],
        tagAssetCounts: [String: Int]
    ) -> [VaultTagMergeCandidate] {
        // Canonical targets come from TagTaxonomy; custom tags come from both DB tags & active asset tags
        var canonicalTargets: [(name: String, lower: String, stripped: String, count: Int)] = []
        for (name, _) in TagTaxonomy.allCanonicalTags {
            let lower = name.lowercased()
            canonicalTargets.append((
                name: name,
                lower: lower,
                stripped: stripSeparators(lower),
                count: tagAssetCounts[lower] ?? 0
            ))
        }

        var customLowers: Set<String> = []
        for tag in tags where TagTaxonomy.category(forTagName: tag.name) == nil {
            customLowers.insert(tag.name.lowercased())
        }
        for lower in tagAssetCounts.keys where TagTaxonomy.category(forTagName: lower) == nil {
            customLowers.insert(lower)
        }

        let customEntries: [(name: String, lower: String, stripped: String, count: Int)] = customLowers.map { lower in
            let name = displayNameByLower[lower] ?? lower
            return (name: name, lower: lower, stripped: stripSeparators(lower), count: tagAssetCounts[lower] ?? 0)
        }.sorted { lhs, rhs in
            if lhs.count != rhs.count { return lhs.count < rhs.count }
            return lhs.lower < rhs.lower
        }

        var results: [VaultTagMergeCandidate] = []
        var usedPairs: Set<String> = []

        for custom in customEntries {
            guard !custom.stripped.isEmpty else { continue }
            var bestCandidate: VaultTagMergeCandidate? = nil
            var bestPriority = Int.max

            // Priority 1: match against canonical tags
            for canon in canonicalTargets where canon.lower != custom.lower {
                if let match = classifyTagPair(
                    source: custom.name,
                    sourceLower: custom.lower,
                    sourceStripped: custom.stripped,
                    target: canon.name,
                    targetLower: canon.lower,
                    targetStripped: canon.stripped
                ) {
                    if match.priority < bestPriority {
                        bestPriority = match.priority
                        bestCandidate = VaultTagMergeCandidate(
                            sourceTag: custom.name,
                            sourceCount: custom.count,
                            targetTag: canon.name,
                            targetCount: canon.count,
                            targetIsCanonical: true,
                            reason: match.reason
                        )
                    }
                }
            }

            // Priority 2: match against another custom tag with higher count (or lexicographically earlier if tied)
            if bestCandidate == nil {
                for other in customEntries where other.lower != custom.lower {
                    let prefersOther: Bool = {
                        if other.count != custom.count { return other.count > custom.count }
                        return other.lower < custom.lower
                    }()
                    guard prefersOther else { continue }
                    if let match = classifyTagPair(
                        source: custom.name,
                        sourceLower: custom.lower,
                        sourceStripped: custom.stripped,
                        target: other.name,
                        targetLower: other.lower,
                        targetStripped: other.stripped
                    ) {
                        if match.priority < bestPriority {
                            bestPriority = match.priority
                            bestCandidate = VaultTagMergeCandidate(
                                sourceTag: custom.name,
                                sourceCount: custom.count,
                                targetTag: other.name,
                                targetCount: other.count,
                                targetIsCanonical: false,
                                reason: match.reason
                            )
                        }
                    }
                }
            }

            if let candidate = bestCandidate {
                let pairKey = "\(candidate.sourceTag.lowercased())->\(candidate.targetTag.lowercased())"
                if !usedPairs.contains(pairKey) {
                    usedPairs.insert(pairKey)
                    results.append(candidate)
                }
            }
        }

        return results.sorted { lhs, rhs in
            if lhs.targetIsCanonical != rhs.targetIsCanonical { return lhs.targetIsCanonical && !rhs.targetIsCanonical }
            if lhs.sourceCount != rhs.sourceCount { return lhs.sourceCount > rhs.sourceCount }
            return lhs.sourceTag.localizedCaseInsensitiveCompare(rhs.sourceTag) == .orderedAscending
        }
    }

    private static func stripSeparators(_ lower: String) -> String {
        lower.replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: "_", with: "")
    }

    private static func classifyTagPair(
        source: String,
        sourceLower: String,
        sourceStripped: String,
        target: String,
        targetLower: String,
        targetStripped: String
    ) -> (priority: Int, reason: String)? {
        if sourceStripped == targetStripped {
            return (0, "Spacing / Hyphen Variant")
        }
        if sourceStripped + "s" == targetStripped
            || targetStripped + "s" == sourceStripped
            || sourceStripped + "es" == targetStripped
            || targetStripped + "es" == sourceStripped {
            return (1, "Singular / Plural")
        }
        let minLen = min(sourceLower.count, targetLower.count)
        let maxLen = max(sourceLower.count, targetLower.count)
        guard minLen >= 4, abs(sourceLower.count - targetLower.count) <= 2 else { return nil }
        let maxDist = maxLen >= 7 ? 2 : 1
        let dist = levenshtein(Array(sourceLower), Array(targetLower), maxLimit: maxDist)
        if dist > 0 && dist <= maxDist {
            return (1 + dist, "Similar Spelling")
        }
        return nil
    }

    private static func levenshtein(_ a: [Character], _ b: [Character], maxLimit: Int) -> Int {
        let m = a.count
        let n = b.count
        if abs(m - n) > maxLimit { return maxLimit + 1 }
        var prev = Array(0...n)
        for i in 1...m {
            var curr = [i] + Array(repeating: 0, count: n)
            var rowMin = curr[0]
            for j in 1...n {
                let cost = (a[i - 1] == b[j - 1]) ? 0 : 1
                curr[j] = min(prev[j] + 1, curr[j - 1] + 1, prev[j - 1] + cost)
                rowMin = min(rowMin, curr[j])
            }
            if rowMin > maxLimit { return maxLimit + 1 }
            prev = curr
        }
        return prev[n]
    }

    // MARK: - Models, Source Tools, Specs & Import Timeline

    private static func buildModelStats(assets: [VaultAsset]) -> [VaultModelStatsRow] {
        struct Acc {
            var displayName: String
            var isUnknown: Bool
            var total: Int = 0
            var inStory: Int = 0
            var totalMP: Double = 0
            var totalBytes: Int64 = 0
            var ids: [String] = []
        }

        var map: [String: Acc] = [:]
        for asset in assets {
            let trimmed = (asset.modelName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let isUnknown = trimmed.isEmpty
            let key = isUnknown ? "__unknown__" : trimmed.lowercased()
            let display = isUnknown ? "Unknown / Unparsed" : trimmed

            var acc = map[key] ?? Acc(displayName: display, isUnknown: isUnknown)
            acc.total += 1
            if asset.isInStory { acc.inStory += 1 }
            if asset.width > 0, asset.height > 0 {
                acc.totalMP += Double(asset.width * asset.height) / 1_000_000.0
            }
            acc.totalBytes += max(0, asset.fileSize)
            acc.ids.append(asset.id)
            map[key] = acc
        }

        return map.values.map { acc in
            let hitRate = acc.total > 0 ? (Double(acc.inStory) / Double(acc.total)) * 100.0 : 0.0
            let avgMP = acc.total > 0 ? acc.totalMP / Double(acc.total) : 0.0
            return VaultModelStatsRow(
                modelName: acc.displayName,
                isUnknown: acc.isUnknown,
                totalCount: acc.total,
                inStoryCount: acc.inStory,
                unusedCount: acc.total - acc.inStory,
                hitRatePercent: hitRate,
                avgMegapixels: avgMP,
                totalBytes: acc.totalBytes,
                assetIds: acc.ids
            )
        }.sorted { lhs, rhs in
            if lhs.isUnknown != rhs.isUnknown { return !lhs.isUnknown && rhs.isUnknown }
            if lhs.hitRatePercent != rhs.hitRatePercent { return lhs.hitRatePercent > rhs.hitRatePercent }
            if lhs.totalCount != rhs.totalCount { return lhs.totalCount > rhs.totalCount }
            return lhs.modelName.localizedCaseInsensitiveCompare(rhs.modelName) == .orderedAscending
        }
    }

    private static func buildSourceToolStats(assets: [VaultAsset]) -> [VaultSourceToolStatsRow] {
        struct Acc {
            var name: String
            var total: Int = 0
            var inStory: Int = 0
            var totalBytes: Int64 = 0
            var ids: [String] = []
        }

        var map: [String: Acc] = [:]
        for asset in assets {
            let trimmed = asset.sourceTool.trimmingCharacters(in: .whitespacesAndNewlines)
            let name = trimmed.isEmpty ? "Manual" : trimmed
            let key = name.lowercased()
            var acc = map[key] ?? Acc(name: name)
            acc.total += 1
            if asset.isInStory { acc.inStory += 1 }
            acc.totalBytes += max(0, asset.fileSize)
            acc.ids.append(asset.id)
            map[key] = acc
        }

        return map.values.map { acc in
            let hitRate = acc.total > 0 ? (Double(acc.inStory) / Double(acc.total)) * 100.0 : 0.0
            return VaultSourceToolStatsRow(
                sourceTool: acc.name,
                totalCount: acc.total,
                inStoryCount: acc.inStory,
                unusedCount: acc.total - acc.inStory,
                hitRatePercent: hitRate,
                totalBytes: acc.totalBytes,
                assetIds: acc.ids
            )
        }.sorted { lhs, rhs in
            if lhs.totalCount != rhs.totalCount { return lhs.totalCount > rhs.totalCount }
            return lhs.sourceTool.localizedCaseInsensitiveCompare(rhs.sourceTool) == .orderedAscending
        }
    }

    private static func buildResolutionBuckets(assets: [VaultAsset], minResolutionPx: Int) -> [VaultDistributionBucket] {
        let cutoff1 = max(600, minResolutionPx)
        let cutoff2 = max(cutoff1 + 400, 2000)
        let cutoff3 = max(cutoff2 + 600, 3000)

        var bucketIds: [[String]] = [[], [], [], []]
        var bucketBytes: [Int64] = [0, 0, 0, 0]

        for asset in assets {
            let minSide = min(asset.width, asset.height)
            let bytes = max(0, asset.fileSize)
            if asset.width <= 0 || asset.height <= 0 || minSide < cutoff1 {
                bucketIds[0].append(asset.id)
                bucketBytes[0] += bytes
            } else if minSide < cutoff2 {
                bucketIds[1].append(asset.id)
                bucketBytes[1] += bytes
            } else if minSide < cutoff3 {
                bucketIds[2].append(asset.id)
                bucketBytes[2] += bytes
            } else {
                bucketIds[3].append(asset.id)
                bucketBytes[3] += bytes
            }
        }

        let labels = [
            "Below \(cutoff1) px (Low-Res)",
            "\(cutoff1)–\(cutoff2 - 1) px (Print Ready)",
            "\(cutoff2)–\(cutoff3 - 1) px (Hi-Res)",
            "\(cutoff3)+ px (Upscaled / 4K+)"
        ]
        let totalD = max(1.0, Double(assets.count))

        return (0..<4).map { idx in
            let cnt = bucketIds[idx].count
            return VaultDistributionBucket(
                id: "res.\(idx)",
                label: labels[idx],
                count: cnt,
                percent: assets.isEmpty ? 0 : (Double(cnt) / totalD) * 100.0,
                totalBytes: bucketBytes[idx],
                assetIds: bucketIds[idx]
            )
        }
    }

    private static func buildFormatStats(assets: [VaultAsset]) -> [VaultFormatStatsRow] {
        struct Acc {
            var label: String
            var ids: [String] = []
            var totalBytes: Int64 = 0
        }

        var map: [String: Acc] = [:]
        for asset in assets {
            let ext = asset.fileExtension.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            let label: String
            if ext == "JPEG" || ext == "JPG" {
                label = "JPG"
            } else if ext.isEmpty {
                label = "OTHER"
            } else {
                label = ext
            }
            var acc = map[label] ?? Acc(label: label)
            acc.ids.append(asset.id)
            acc.totalBytes += max(0, asset.fileSize)
            map[label] = acc
        }

        let totalD = max(1.0, Double(assets.count))
        return map.values.map { acc in
            let cnt = acc.ids.count
            return VaultFormatStatsRow(
                id: acc.label,
                formatLabel: acc.label,
                count: cnt,
                percent: assets.isEmpty ? 0 : (Double(cnt) / totalD) * 100.0,
                totalBytes: acc.totalBytes,
                avgBytes: cnt > 0 ? acc.totalBytes / Int64(cnt) : 0,
                assetIds: acc.ids
            )
        }.sorted { lhs, rhs in
            if lhs.totalBytes != rhs.totalBytes { return lhs.totalBytes > rhs.totalBytes }
            return lhs.count > rhs.count
        }
    }

    private static func buildImportTimeline(assets: [VaultAsset]) -> [VaultImportTimelineBucket] {
        let datedAssets = assets.filter { $0.createdAt > 0 }
        guard let minTs = datedAssets.map(\.createdAt).min(),
              let maxTs = datedAssets.map(\.createdAt).max() else {
            return []
        }

        let useDaily = (maxTs - minTs) <= 45.0 * 86400.0
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = useDaily ? "MMM d" : "MMM ''yy"

        struct Acc {
            var label: String
            var total: Int = 0
            var inStory: Int = 0
            var sortKey: Double
        }

        var buckets: [String: Acc] = [:]
        for asset in datedAssets {
            let date = Date(timeIntervalSince1970: asset.createdAt)
            let comps = useDaily
                ? calendar.dateComponents([.year, .month, .day], from: date)
                : calendar.dateComponents([.year, .month], from: date)
            let bucketDate = calendar.date(from: comps) ?? date
            let key = useDaily
                ? String(format: "%04d-%02d-%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
                : String(format: "%04d-%02d", comps.year ?? 0, comps.month ?? 0)
            let label = formatter.string(from: bucketDate)

            var acc = buckets[key] ?? Acc(label: label, sortKey: bucketDate.timeIntervalSince1970)
            acc.total += 1
            if asset.isInStory { acc.inStory += 1 }
            buckets[key] = acc
        }

        let sorted = buckets.map { key, acc in
            VaultImportTimelineBucket(
                id: key,
                label: acc.label,
                totalCount: acc.total,
                inStoryCount: acc.inStory,
                sortKey: acc.sortKey
            )
        }.sorted { $0.sortKey < $1.sortKey }

        return Array(sorted.suffix(12))
    }

    // MARK: - Markdown Vault Audit Report

    public static func renderVaultAuditMarkdownReport(
        projectName: String,
        analytics: VaultComprehensiveAnalytics
    ) -> String {
        let fmtSize: (Int64) -> String = { bytes in
            OmniFormatters.fileBytes(bytes)
        }

        var lines: [String] = []
        lines.append("# OmniVaultX Vault Overview & Library Audit — \(projectName)")
        lines.append("")
        lines.append("## Vault Health & Status")
        lines.append("- **Vault Health Score:** \(analytics.healthScore.score) / 100 (\(analytics.healthScore.gradeLabel))")
        lines.append("- **Total Assets:** \(analytics.totalAssets) (\(fmtSize(analytics.totalBytes)))")
        lines.append("- **Story Usage:** \(analytics.inStoryCount) In Story · \(analytics.unusedCount) Unused Reserve · \(analytics.unusedGemAssetIds.count) Unused Gems")
        lines.append("- **Workflow Stages:** \(analytics.workflowBreakdown.finishedCount) Ready · \(analytics.workflowBreakdown.upscalingCount) Upscaling · \(analytics.workflowBreakdown.reworkCount) Rework · \(analytics.workflowBreakdown.openCount) Open")
        lines.append("")
        lines.append("### Hygiene Checklist")
        for check in analytics.hygieneChecks {
            let statusStr = check.requiresDiskScan && !check.isDiskScanAvailable ? "Not Scanned" : "\(check.count)"
            lines.append("- **\(check.title):** \(statusStr) — \(check.subtitle)")
        }
        lines.append("")
        lines.append("## Character Pool & Reserve")
        if analytics.characterReserveRows.isEmpty {
            lines.append("- No characters created in this project yet.")
        } else {
            for row in analytics.sortedCharacterRows(by: .unusedAscending) {
                let flag = row.isLowReserve ? " [LOW RESERVE]" : ""
                lines.append("- **\(row.character.name)**\(flag): \(row.totalAssets) total (\(row.unusedCount) unused, \(row.inStoryCount) in Story, Lead \(row.leadCount) / Co-Star \(row.coStarCount), \(fmtSize(row.totalBytes))")
            }
        }
        lines.append("- **Unassigned Character Pool:** \(analytics.unassignedAssetIds.count) assets")
        lines.append("")
        lines.append("## Visual & Pixel Duplicates")
        lines.append("- **Active Duplicate Clusters:** \(analytics.activeDuplicateClusters.count) (\(analytics.totalDuplicateAssetsCount) assets, ~\(fmtSize(analytics.reclaimableDuplicateBytes)) reclaimable)")
        lines.append("")
        lines.append("## Tag Taxonomy & Hygiene")
        for cov in analytics.categoryCoverage {
            lines.append(String(format: "- **%@:** %.0f%% (%d/%d assets · %d used tags)", cov.category.displayName, cov.coveragePercent, cov.coveredAssetCount, analytics.totalAssets, cov.usedTagCount))
        }
        lines.append("- **Unused Custom Tags:** \(analytics.unusedCustomTags.count)")
        lines.append("- **Near-Duplicate Tag Merge Candidates:** \(analytics.tagMergeCandidates.count)")
        lines.append("")
        lines.append("## AI Models & Pipeline Telemetry")
        for model in analytics.modelStats {
            lines.append(String(format: "- **%@:** %d renders (%d in Story · %.0f%% hit rate · %.1f avg MP · %@)", model.modelName, model.totalCount, model.inStoryCount, model.hitRatePercent, model.avgMegapixels, fmtSize(model.totalBytes)))
        }
        lines.append("")
        return lines.joined(separator: "\n")
    }
}
