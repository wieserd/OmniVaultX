import SwiftUI
import AppKit

extension RightInspectorView {

    // MARK: - Vault Overview Inspector

    @ViewBuilder
    var vaultOverviewInspector: some View {
        let analytics = vaultStore.vaultComprehensiveAnalytics
        let assetsById = vaultStore.assetsById

        if let selection = vaultStore.vaultOverviewSelection {
            switch selection {
            case .hygieneCheck(let kind):
                if let check = analytics.hygieneCheck(for: kind) {
                    let matchedAssets = check.assetIds.compactMap { assetsById[$0] }
                    inspectorSection(title: "HYGIENE CHECK", icon: .shield) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(check.title)
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(OmniTheme.textPrimary)
                            Text(check.subtitle)
                                .font(.system(size: 10.5))
                                .foregroundColor(OmniTheme.textSecondary)

                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "AFFECTED", value: check.requiresDiskScan && !check.isDiskScanAvailable ? "—" : "\(check.count)")
                                metricTile(label: "VAULT SHARE", value: analytics.totalAssets > 0 ? String(format: "%.0f%%", Double(check.count) / Double(analytics.totalAssets) * 100.0) : "0%")
                            }

                            if kind == .metadataOutOfSync && !matchedAssets.isEmpty {
                                actionChip("Repair All Metadata (\(matchedAssets.count))") {
                                    vaultStore.reembedAllOutOfSyncMetadata()
                                }
                            } else if (kind == .untagged || kind == .underTagged) && !matchedAssets.isEmpty {
                                actionChip("Auto-Tag Affected (\(matchedAssets.count))") {
                                    vaultStore.prepareAutoTagProposals(for: matchedAssets)
                                }
                            } else if check.requiresDiskScan {
                                actionChip(vaultStore.isScanningVaultHealth ? "Scanning…" : "Re-Scan Disk Files") {
                                    vaultStore.runVaultHealthScan()
                                }
                            }

                            if check.count > 0 && check.isDiskScanAvailable {
                                filterInAssetsButton("Filter in Assets →") {
                                    if let qf = check.quickFilter {
                                        vaultStore.openVaultAssetsFiltered(navState: navState, quickIssue: qf)
                                    } else if check.kind == .noCharacter {
                                        vaultStore.openVaultAssetsFiltered(navState: navState, characterId: "__none__")
                                    } else {
                                        vaultStore.openVaultAssetsFiltered(navState: navState, assetIds: Set(check.assetIds))
                                    }
                                }
                            }
                        }
                    }

                    if !matchedAssets.isEmpty {
                        vaultOverviewThumbGrid(title: "AFFECTED ASSETS (\(matchedAssets.count))", assets: matchedAssets)
                    }
                } else {
                    vaultOverviewDefaultSnapshot(analytics: analytics)
                }

            case .characterReserve(let characterId):
                if let row = analytics.characterReserveRows.first(where: { $0.character.id == characterId }) {
                    let portrait = row.character.portraitAssetId.flatMap { assetsById[$0] }
                    let unusedAssets = row.unusedAssetIds.compactMap { assetsById[$0] }
                    let allCharAssets = row.assetIds.compactMap { assetsById[$0] }
                    let previewAssets = unusedAssets.isEmpty ? allCharAssets : unusedAssets

                    inspectorSection(title: "CHARACTER RESERVE", icon: .characters) {
                        VStack(alignment: .leading, spacing: 9) {
                            HStack(spacing: 10) {
                                if let portrait {
                                    AsyncThumbnailView(cacheKey: portrait.id, fileURL: portrait.fileURL, maxPixelSize: 120)
                                        .frame(width: 40, height: 40)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(row.character.name)
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(OmniTheme.textPrimary)
                                    Text(row.isLowReserve ? "LOW UNUSED RESERVE" : "Healthy unused reserve")
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .foregroundColor(row.isLowReserve ? OmniTheme.statusWarning : OmniTheme.statusSuccess)
                                }
                            }

                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "TOTAL ASSETS", value: "\(row.totalAssets)")
                                metricTile(label: "UNUSED RESERVE", value: "\(row.unusedCount)")
                                metricTile(label: "IN STORY", value: "\(row.inStoryCount)")
                                metricTile(label: "LEAD / CO-STAR", value: "\(row.leadCount) / \(row.coStarCount)")
                                metricTile(label: "FINISHED ✓", value: "\(row.finishedCount)")
                                metricTile(label: "LOW-RES", value: "\(row.lowResCount)")
                            }

                            filterInAssetsButton("Filter Unused in Assets →") {
                                vaultStore.openVaultAssetsFiltered(
                                    navState: navState,
                                    characterId: row.character.id,
                                    storyUsage: .unassigned
                                )
                            }

                            actionChip("Show All Character Assets →") {
                                vaultStore.openVaultAssetsFiltered(
                                    navState: navState,
                                    characterId: row.character.id
                                )
                            }
                        }
                    }

                    if !previewAssets.isEmpty {
                        vaultOverviewThumbGrid(
                            title: unusedAssets.isEmpty ? "ALL ASSETS (\(previewAssets.count))" : "UNUSED RESERVE (\(previewAssets.count))",
                            assets: previewAssets
                        )
                    }
                } else {
                    vaultOverviewDefaultSnapshot(analytics: analytics)
                }

            case .unassignedPool:
                let poolAssets = analytics.unassignedAssetIds.compactMap { assetsById[$0] }
                inspectorSection(title: "UNASSIGNED POOL", icon: .characters) {
                    VStack(alignment: .leading, spacing: 8) {
                        metricTile(label: "NO CHARACTER ASSETS", value: "\(poolAssets.count)")
                        if !poolAssets.isEmpty {
                            actionChip("Auto-Tag Unassigned (\(poolAssets.count))") {
                                vaultStore.prepareAutoTagProposals(for: poolAssets)
                            }
                            filterInAssetsButton("Filter Unassigned in Assets →") {
                                vaultStore.openVaultAssetsFiltered(navState: navState, characterId: "__none__")
                            }
                        }
                    }
                }
                if !poolAssets.isEmpty {
                    vaultOverviewThumbGrid(title: "UNASSIGNED PREVIEW (\(poolAssets.count))", assets: poolAssets)
                }

            case .unusedGems:
                let gemAssets = analytics.unusedGemAssetIds.compactMap { assetsById[$0] }
                inspectorSection(title: "UNUSED GEMS", icon: .sparkle) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Print-ready, tagged images in Vault not yet placed into any Story chapter.")
                            .font(.system(size: 10.5))
                            .foregroundColor(OmniTheme.textSecondary)
                        metricTile(label: "READY TO PLACE", value: "\(gemAssets.count)")
                        if !gemAssets.isEmpty {
                            filterInAssetsButton("Filter Unused Gems →") {
                                vaultStore.openVaultAssetsFiltered(navState: navState, quickIssue: .unusedGems)
                            }
                        }
                    }
                }
                if !gemAssets.isEmpty {
                    vaultOverviewThumbGrid(title: "GEMS PREVIEW (\(gemAssets.count))", assets: gemAssets)
                }

            case .duplicateCluster(let clusterKey):
                if let cluster = analytics.allDuplicateClusters.first(where: { $0.id == clusterKey }) {
                    inspectorSection(title: "DUPLICATE CLUSTER", icon: .copy) {
                        VStack(alignment: .leading, spacing: 8) {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "SIMILAR COPIES", value: "\(cluster.assets.count)")
                                metricTile(label: "RECLAIMABLE", value: OmniFormatters.fileBytes(cluster.reclaimableBytes))
                                metricTile(label: "MATCH", value: cluster.hasExactPixelMatch ? "Exact Pixel" : "dHash Δ≤\(cluster.minHammingDistance)")
                                metricTile(label: "STORY LOCKED", value: "\(cluster.protectedAssetIds.count)")
                            }

                            if !cluster.trashableAssets.isEmpty {
                                filterInAssetsButton("Keep Best & Trash Rest (\(cluster.trashableAssets.count))") {
                                    vaultStore.batchTrashConfirmAssets = cluster.trashableAssets
                                }
                            }

                            HStack(spacing: 6) {
                                actionChip("Open in Assets →") {
                                    vaultStore.openVaultAssetsFiltered(
                                        navState: navState,
                                        assetIds: Set(cluster.assets.map(\.id))
                                    )
                                }
                                actionChip(cluster.isDismissed ? "Restore" : "Not a Duplicate") {
                                    vaultStore.setDuplicateClusterDismissed(clusterKey: cluster.id, dismissed: !cluster.isDismissed)
                                }
                            }
                        }
                    }

                    vaultOverviewThumbGrid(title: "CLUSTER MEMBERS (\(cluster.assets.count))", assets: cluster.assets)
                } else {
                    vaultOverviewDefaultSnapshot(analytics: analytics)
                }

            case .tagCategory(let categoryId):
                if let cov = analytics.categoryCoverage.first(where: { $0.category.id == categoryId }) {
                    let catMap = vaultStore.tagCategoryMap
                    let missingCatAssets = vaultStore.assets.filter { asset in
                        !asset.tags.contains { tagName in
                            let resolved = TagTaxonomy.category(forTagName: tagName)?.id ?? catMap[tagName.lowercased()] ?? "custom"
                            return resolved == categoryId
                        }
                    }

                    inspectorSection(title: "TAG CATEGORY", icon: .tag) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(cov.category.displayName)
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(OmniTheme.textPrimary)

                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "COVERAGE", value: String(format: "%.0f%%", cov.coveragePercent))
                                metricTile(label: "ASSETS TAGGED", value: "\(cov.coveredAssetCount)/\(analytics.totalAssets)")
                                metricTile(label: "TAGS USED", value: "\(cov.usedTagCount)/\(cov.totalKnownTagCount)")
                                metricTile(label: "MISSING ASSETS", value: "\(missingCatAssets.count)")
                            }

                            if !cov.topTags.isEmpty {
                                Text("TOP TAGS (CLICK TO FILTER)")
                                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(OmniTheme.textMuted)
                                VStack(spacing: 4) {
                                    ForEach(cov.topTags) { item in
                                        Button {
                                            vaultStore.openVaultAssetsFiltered(navState: navState, tagName: item.name)
                                        } label: {
                                            HStack {
                                                Text("#\(item.name)")
                                                    .font(.system(size: 11, weight: .medium))
                                                    .foregroundColor(OmniTheme.textPrimary)
                                                Spacer()
                                                Text("\(item.count) →")
                                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                                    .foregroundColor(OmniTheme.highlight)
                                            }
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 5)
                                            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.5)))
                                        }
                                        .buttonStyle(.plain)
                                        .pointingHandCursor()
                                    }
                                }
                            }

                            if !missingCatAssets.isEmpty {
                                filterInAssetsButton("Filter Missing Category (\(missingCatAssets.count)) →") {
                                    vaultStore.openVaultAssetsFiltered(
                                        navState: navState,
                                        assetIds: Set(missingCatAssets.map(\.id))
                                    )
                                }
                            }
                        }
                    }
                } else {
                    vaultOverviewDefaultSnapshot(analytics: analytics)
                }

            case .tagDetail(let tagName):
                let matchingAssets = vaultStore.assets.filter { asset in
                    asset.tags.contains { $0.caseInsensitiveCompare(tagName) == .orderedSame }
                }
                let isCanonical = TagTaxonomy.category(forTagName: tagName) != nil

                inspectorSection(title: "TAG DETAIL", icon: .tag) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("#\(tagName)")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(OmniTheme.highlight)
                            Spacer()
                            Text(isCanonical ? "CANONICAL" : "CUSTOM")
                                .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                                .foregroundColor(.black)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(isCanonical ? OmniTheme.statusSuccess : OmniTheme.statusWarning))
                        }
                        Text(vaultStore.categoryDisplayName(forTag: tagName))
                            .font(.system(size: 10.5))
                            .foregroundColor(OmniTheme.textSecondary)

                        metricTile(label: "TAGGED ASSETS", value: "\(matchingAssets.count)")

                        filterInAssetsButton("Filter '#\(tagName)' in Assets →") {
                            vaultStore.openVaultAssetsFiltered(navState: navState, tagName: tagName)
                        }

                        if !isCanonical {
                            actionChip("Delete Custom Tag", destructive: true) {
                                vaultStore.deleteTag(tagName)
                            }
                        }
                    }
                }

                if !matchingAssets.isEmpty {
                    vaultOverviewThumbGrid(title: "TAGGED ASSETS (\(matchingAssets.count))", assets: matchingAssets)
                }

            case .tagMergeCandidate(let sourceTag, let targetTag):
                let sourceAssets = vaultStore.assets.filter { asset in
                    asset.tags.contains { $0.caseInsensitiveCompare(sourceTag) == .orderedSame }
                }
                let targetCount = vaultStore.assetCount(forTag: targetTag)

                inspectorSection(title: "TAG MERGE PREVIEW", icon: .tag) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("#\(sourceTag) → #\(targetTag)")
                            .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textPrimary)
                        Text("Reassigns all \(sourceAssets.count) image(s) from '#\(sourceTag)' to '#\(targetTag)' (currently on \(targetCount) image(s)) and removes the duplicate custom tag.")
                            .font(.system(size: 10.5))
                            .foregroundColor(OmniTheme.textSecondary)

                        filterInAssetsButton("Merge '#\(sourceTag)' → '#\(targetTag)'") {
                            vaultStore.mergeTag(source: sourceTag, into: targetTag)
                        }

                        if !sourceAssets.isEmpty {
                            actionChip("Inspect '#\(sourceTag)' Assets →") {
                                vaultStore.openVaultAssetsFiltered(navState: navState, tagName: sourceTag)
                            }
                        }
                    }
                }

                if !sourceAssets.isEmpty {
                    vaultOverviewThumbGrid(title: "ASSETS USING '#\(sourceTag)'", assets: sourceAssets)
                }

            case .modelGroup(let modelName):
                if let row = analytics.modelStats.first(where: {
                    modelName == "__unknown__" ? $0.isUnknown : $0.modelName.caseInsensitiveCompare(modelName) == .orderedSame
                }) {
                    let matchingAssets = row.assetIds.compactMap { assetsById[$0] }
                    inspectorSection(title: "AI MODEL TELEMETRY", icon: .cpu) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(row.modelName)
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(OmniTheme.textPrimary)

                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "RENDERS", value: "\(row.totalCount)")
                                metricTile(label: "IN STORY", value: "\(row.inStoryCount)")
                                metricTile(label: "HIT RATE", value: String(format: "%.0f%%", row.hitRatePercent))
                                metricTile(label: "AVG MP", value: row.avgMegapixels > 0 ? String(format: "%.1f MP", row.avgMegapixels) : "—")
                            }

                            filterInAssetsButton("Filter Model in Assets →") {
                                vaultStore.openVaultAssetsFiltered(
                                    navState: navState,
                                    modelName: row.isUnknown ? "__unknown__" : row.modelName
                                )
                            }
                        }
                    }

                    if !matchingAssets.isEmpty {
                        vaultOverviewThumbGrid(title: "MODEL RENDERS (\(matchingAssets.count))", assets: matchingAssets)
                    }
                } else {
                    vaultOverviewDefaultSnapshot(analytics: analytics)
                }

            case .sourceToolGroup(let sourceTool):
                if let row = analytics.sourceToolStats.first(where: {
                    $0.sourceTool.caseInsensitiveCompare(sourceTool) == .orderedSame
                }) {
                    let matchingAssets = row.assetIds.compactMap { assetsById[$0] }
                    inspectorSection(title: "GENERATION PIPELINE", icon: .cpu) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(row.sourceTool)
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(OmniTheme.textPrimary)

                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "RENDERS", value: "\(row.totalCount)")
                                metricTile(label: "IN STORY", value: "\(row.inStoryCount)")
                                metricTile(label: "HIT RATE", value: String(format: "%.0f%%", row.hitRatePercent))
                                metricTile(label: "STORAGE", value: OmniFormatters.fileBytes(row.totalBytes))
                            }

                            filterInAssetsButton("Filter Tool in Assets →") {
                                vaultStore.openVaultAssetsFiltered(navState: navState, sourceTool: row.sourceTool)
                            }
                        }
                    }

                    if !matchingAssets.isEmpty {
                        vaultOverviewThumbGrid(title: "\(row.sourceTool.uppercased()) ASSETS", assets: matchingAssets)
                    }
                } else {
                    vaultOverviewDefaultSnapshot(analytics: analytics)
                }
            }
        } else {
            vaultOverviewDefaultSnapshot(analytics: analytics)
        }
    }

    @ViewBuilder
    private func vaultOverviewDefaultSnapshot(analytics: VaultComprehensiveAnalytics) -> some View {
        inspectorSection(title: "VAULT SNAPSHOT", icon: .storyboard) {
            VStack(alignment: .leading, spacing: 8) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    metricTile(label: "HEALTH SCORE", value: "\(analytics.healthScore.score) / 100")
                    metricTile(label: "TOTAL ASSETS", value: "\(analytics.totalAssets)")
                    metricTile(label: "STORAGE", value: OmniFormatters.fileBytes(analytics.totalBytes))
                    metricTile(label: "IN STORY / UNUSED", value: "\(analytics.inStoryCount) / \(analytics.unusedCount)")
                    metricTile(label: "DUP CLUSTERS", value: "\(analytics.activeDuplicateClusters.count)")
                    metricTile(label: "LOW RESERVE CAST", value: "\(analytics.lowReserveCharacterCount)")
                }

                HStack(spacing: 6) {
                    actionChip(vaultStore.isScanningVaultHealth ? "Scanning…" : "Re-Scan Disk") {
                        vaultStore.runVaultHealthScan()
                    }
                    actionChip("Copy Report") {
                        vaultStore.copyVaultAuditReport()
                    }
                }
            }
        }
        emptyInspectorState("Click any Hygiene check, Character, Duplicate cluster, Tag, or AI Model on the left to inspect previews and 1-click drill-downs.")
    }

    @ViewBuilder
    private func vaultOverviewThumbGrid(title: String, assets: [VaultAsset], maxShown: Int = 8) -> some View {
        let slice = Array(assets.prefix(maxShown))
        inspectorSection(title: title, icon: .photo) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(slice) { asset in
                    Button {
                        vaultStore.quickLookAsset = asset
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            ComicPageThumbnailView(
                                cacheKey: asset.id,
                                fileURL: asset.fileURL,
                                maxPixelSize: 220,
                                cornerRadius: 7
                            )
                            .aspectRatio(2.0 / 3.0, contentMode: .fit)
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                            Text(asset.filename)
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)
                                .lineLimit(1)

                            Text("\(asset.width)×\(asset.height)")
                                .font(.system(size: 8.5, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                        }
                        .padding(5)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.45)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle.opacity(0.8), lineWidth: 0.7))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .help("Click to Quick Look '\(asset.filename)'")
                }
            }

            if assets.count > slice.count {
                Text("Showing \(slice.count) of \(assets.count) matching images.")
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
            }
        }
    }

    private func filterInAssetsButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    // MARK: - Characters Overview Quota Inspector (Read-Only + Filter)

    @ViewBuilder
    var characterOverviewInspector: some View {
        let report = vaultStore.characterQuotaOverviewReport
        let assetsById = vaultStore.assetsById

        if let selection = vaultStore.characterOverviewSelection {
            switch selection {
            case .quotaCell(let characterId, let tagName):
                if let status = report.status(characterId: characterId, tagName: tagName) {
                    let matchingAssets = status.matchingAssetIds.compactMap { assetsById[$0] }
                    let charPortrait = vaultStore.charactersById[characterId]?.portraitAssetId.flatMap { assetsById[$0] }

                    inspectorSection(title: "TAG QUOTA CELL", icon: .checklist) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 9) {
                                if let charPortrait {
                                    AsyncThumbnailView(cacheKey: charPortrait.id, fileURL: charPortrait.fileURL, maxPixelSize: 120)
                                        .frame(width: 34, height: 34)
                                        .clipShape(RoundedRectangle(cornerRadius: 7))
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(status.characterName)
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(OmniTheme.textPrimary)
                                    Text("#\(status.tagName) · \(status.categoryDisplayName)")
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundColor(OmniTheme.highlight)
                                }
                            }

                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "EXISTING", value: "\(status.existingCount)")
                                metricTile(label: "REQUIRED", value: "\(status.requiredCount)")
                                metricTile(label: "REMAINING", value: status.isMet ? "Complete ✓" : "\(status.remainingCount) needed")
                                metricTile(label: "SCOPE", value: report.scope.label)
                            }

                            filterInAssetsButton("Filter in Vault →") {
                                vaultStore.openVaultAssetsFiltered(
                                    navState: navState,
                                    characterId: characterId,
                                    tagName: status.tagName,
                                    storyUsage: report.scope.vaultStoryUsageFilter
                                )
                            }
                        }
                    }

                    if !matchingAssets.isEmpty {
                        vaultOverviewThumbGrid(title: "MATCHING RENDERS (\(matchingAssets.count))", assets: matchingAssets)
                    } else {
                        emptyInspectorState("No images matching '#\(status.tagName)' for \(status.characterName) under \(report.scope.label).")
                    }
                } else {
                    characterOverviewDefaultSnapshot(report: report)
                }

            case .characterSummary(let characterId):
                if let rollup = report.characterRollup(characterId: characterId) {
                    let portrait = rollup.character.portraitAssetId.flatMap { assetsById[$0] }
                    let unmet = rollup.quotaStatuses.filter { !$0.isMet }

                    inspectorSection(title: "CHARACTER QUOTAS", icon: .characters) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 9) {
                                if let portrait {
                                    AsyncThumbnailView(cacheKey: portrait.id, fileURL: portrait.fileURL, maxPixelSize: 120)
                                        .frame(width: 36, height: 36)
                                        .clipShape(RoundedRectangle(cornerRadius: 7))
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(rollup.character.name)
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(OmniTheme.textPrimary)
                                    Text(String(format: "%.0f%% fulfilled (%d/%d met)", rollup.fulfillmentPercent, rollup.metRuleCount, rollup.totalRuleCount))
                                        .font(.system(size: 10.5))
                                        .foregroundColor(OmniTheme.textSecondary)
                                }
                            }

                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "FULFILLED", value: "\(rollup.totalFulfilledCappedCount)/\(rollup.totalRequiredCount)")
                                metricTile(label: "MISSING", value: "\(rollup.totalMissingCount)")
                                metricTile(label: "SCOPED ASSETS", value: "\(rollup.totalScopedAssets)")
                                metricTile(label: "CATEGORIES", value: "\(rollup.activeCategoryIds.count)")
                            }

                            filterInAssetsButton("Filter Character in Vault →") {
                                vaultStore.openVaultAssetsFiltered(
                                    navState: navState,
                                    characterId: characterId,
                                    storyUsage: report.scope.vaultStoryUsageFilter
                                )
                            }
                        }
                    }

                    if !unmet.isEmpty {
                        inspectorSection(title: "UNMET QUOTAS (\(unmet.count))", icon: .checklist) {
                            VStack(spacing: 5) {
                                ForEach(unmet) { status in
                                    Button {
                                        vaultStore.characterOverviewSelection = .quotaCell(characterId: characterId, tagName: status.tagName)
                                    } label: {
                                        HStack {
                                            Text("#\(status.tagName)")
                                                .font(.system(size: 11, weight: .semibold))
                                                .foregroundColor(OmniTheme.textPrimary)
                                            Spacer()
                                            Text("\(status.existingCount)/\(status.requiredCount)")
                                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                                .foregroundColor(status.existingCount > 0 ? OmniTheme.statusWarning : OmniTheme.highlight)
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 5)
                                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.45)))
                                    }
                                    .buttonStyle(.plain)
                                    .pointingHandCursor()
                                }
                            }
                        }
                    }
                } else {
                    characterOverviewDefaultSnapshot(report: report)
                }

            case .categorySummary(let categoryId):
                if let summary = report.categorySummary(categoryId: categoryId) {
                    let unmet = summary.statuses.filter { !$0.isMet }

                    inspectorSection(title: "CATEGORY QUOTAS", icon: .tag) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(summary.displayName)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(OmniTheme.textPrimary)

                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "FULFILLMENT", value: String(format: "%.0f%%", summary.fulfillmentPercent))
                                metricTile(label: "RULES MET", value: "\(summary.metRuleCount)/\(summary.totalRuleCount)")
                                metricTile(label: "PAGES NEEDED", value: "\(summary.totalMissingCount)")
                                metricTile(label: "QUOTA TAGS", value: "\(summary.tagNames.count)")
                            }
                        }
                    }

                    if !unmet.isEmpty {
                        inspectorSection(title: "MISSING IN CATEGORY (\(unmet.count))", icon: .checklist) {
                            VStack(spacing: 5) {
                                ForEach(unmet.prefix(12)) { status in
                                    Button {
                                        vaultStore.characterOverviewSelection = .quotaCell(characterId: status.characterId, tagName: status.tagName)
                                    } label: {
                                        HStack {
                                            Text("\(status.characterName) · #\(status.tagName)")
                                                .font(.system(size: 10.5, weight: .medium))
                                                .foregroundColor(OmniTheme.textPrimary)
                                                .lineLimit(1)
                                            Spacer()
                                            Text("\(status.existingCount)/\(status.requiredCount)")
                                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                                .foregroundColor(OmniTheme.statusWarning)
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 5)
                                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.45)))
                                    }
                                    .buttonStyle(.plain)
                                    .pointingHandCursor()
                                }
                            }
                        }
                    }
                } else {
                    characterOverviewDefaultSnapshot(report: report)
                }
            }
        } else {
            characterOverviewDefaultSnapshot(report: report)
        }
    }

    @ViewBuilder
    private func characterOverviewDefaultSnapshot(report: CharacterQuotaOverviewReport) -> some View {
        inspectorSection(title: "CAST QUOTA SNAPSHOT", icon: .storyboard) {
            VStack(alignment: .leading, spacing: 8) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    metricTile(label: "FULFILLMENT", value: String(format: "%.0f%%", report.overallFulfillmentPercent))
                    metricTile(label: "RULES MET", value: "\(report.metQuotaRules)/\(report.totalQuotaRules)")
                    metricTile(label: "MISSING RENDERS", value: "\(report.totalMissingCount)")
                    metricTile(label: "ACTIVE CATEGORIES", value: "\(report.activeCategories.count)")
                }

                if report.totalQuotaRules > 0 {
                    actionChip("Copy Missing Shot List") {
                        vaultStore.copyCharacterMissingQuotaShotList()
                    }
                }
            }
        }
        emptyInspectorState("Click any Character row or Quota cell on the left to preview matching renders and filter Vault Assets.")
    }

    // MARK: - Story Overview Inspector

    @ViewBuilder
    var storyOverviewInspector: some View {
        switch vaultStore.storyOverviewMode {
        case .status:
            statusOverviewInspector
        case .castMatrix:
            castMatrixOverviewInspector
        case .quotas:
            storyQuotasOverviewInspector
        case .openGaps:
            openGapsOverviewInspector
        case .storyDoctor:
            storyDoctorOverviewInspector
        case .pacingAndMotifs:
            pacingMotifsOverviewInspector
        }
    }

    @ViewBuilder
    private var storyQuotasOverviewInspector: some View {
        let qReport = vaultStore.storyQuotaReport

        inspectorSection(title: "STORY QUOTAS SUMMARY", icon: .checklist) {
            VStack(alignment: .leading, spacing: 9) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    metricTile(label: "RULES MET", value: "\(qReport.metQuotas) / \(qReport.totalQuotas)")
                    metricTile(label: "MISSING HITS", value: "\(qReport.totalMissingHits)")
                    metricTile(label: "STORY PAGES", value: "\(qReport.placedPageCount)")
                    metricTile(label: "PROGRESS", value: qReport.isEmpty ? "—" : "\(Int(qReport.overallPercent.rounded()))%")
                }

                if !qReport.isEmpty {
                    HStack(spacing: 6) {
                        actionChip("Copy Quotas Report") {
                            vaultStore.copyStoryQuotasReport()
                        }
                        actionChip("Export .md…") {
                            vaultStore.exportStoryQuotasReportMarkdown()
                        }
                    }
                }
            }
        }

        if let selectedItem = qReport.item(forId: vaultStore.selectedStoryQuotaId) {
            inspectorSection(title: "SELECTED QUOTA RULE", icon: .tag) {
                VStack(alignment: .leading, spacing: 7) {
                    Text(selectedItem.titleText)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)

                    HStack(spacing: 6) {
                        Text(selectedItem.scopeLabel)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(OmniTheme.textSecondary)
                        Text("·")
                            .foregroundColor(OmniTheme.textMuted)
                        Text(selectedItem.ruleKind.badgeLabel)
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.highlight)
                        if selectedItem.quota.leadOnly {
                            Text("LEAD ONLY")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.statusWarning)
                        }
                    }

                    Text("\(selectedItem.placedCount) / \(selectedItem.requiredCount) placed Story page(s)\(selectedItem.isMet ? " — Met ✓" : " — Need +\(selectedItem.remainingCount) more")")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(selectedItem.isMet ? OmniTheme.statusSuccess : OmniTheme.statusWarning)

                    if !selectedItem.quota.note.isEmpty {
                        Text(selectedItem.quota.note)
                            .font(.system(size: 10.5))
                            .foregroundColor(OmniTheme.textMuted)
                    }

                    if !selectedItem.unusedVaultCandidateIds.isEmpty {
                        actionChip("Browse \(selectedItem.unusedVaultCandidateIds.count) Unplaced in Vault →") {
                            vaultStore.openVaultForStoryQuota(selectedItem, navState: navState)
                        }
                    }
                }
            }

            inspectorSection(title: "MATCHING STORY PAGES (\(selectedItem.matchedPages.count))", icon: .photo) {
                if selectedItem.matchedPages.isEmpty {
                    Text("No pages placed in the Story match this quota yet. Only Story-placed pages count.")
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textMuted)
                } else {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(selectedItem.matchedPages) { page in
                            Button {
                                vaultStore.selectedChapterId = page.chapter.id
                                vaultStore.selectedBeatId = page.beat.id
                                vaultStore.selectedPlacementId = page.placement.id
                                navState.openSubTab("story.chapters", in: .story)
                            } label: {
                                VStack(spacing: 4) {
                                    ZStack(alignment: .topTrailing) {
                                        ComicPageThumbnailView(
                                            cacheKey: page.asset.id,
                                            fileURL: page.asset.fileURL,
                                            maxPixelSize: 220,
                                            cornerRadius: 7
                                        )
                                        .aspectRatio(2.0 / 3.0, contentMode: .fit)
                                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                                        Text("p.\(page.globalPageNumber)")
                                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill(Color.black.opacity(0.75)))
                                            .padding(4)
                                    }

                                    HStack(spacing: 4) {
                                        Text(page.beat.title)
                                            .font(.system(size: 8.5))
                                            .foregroundColor(OmniTheme.textSecondary)
                                            .lineLimit(1)
                                        Spacer()
                                        Text(String(format: "Ch %02d", page.chapterIndex + 1))
                                            .font(.system(size: 8.5, design: .monospaced))
                                            .foregroundColor(OmniTheme.textMuted)
                                    }
                                }
                                .padding(5)
                                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.45)))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle.opacity(0.8), lineWidth: 0.7))
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                        }
                    }
                }
            }
        } else {
            emptyInspectorState("Select any Story Quota row on the left to inspect matching placed Story pages and unused Vault candidates.")
        }
    }

    @ViewBuilder
    private var statusOverviewInspector: some View {
        let analytics = vaultStore.storyComprehensiveAnalytics
        let report = vaultStore.preFlightReport
        let health = analytics.healthScore

        inspectorSection(title: "BOOK HEALTH SUMMARY", icon: .shield) {
            VStack(alignment: .leading, spacing: 9) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    metricTile(label: "SCORE", value: "\(health.score) / 100")
                    metricTile(label: "ERR / WARN", value: "\(health.activeErrorCount) / \(health.activeWarningCount)")
                    metricTile(label: "NOTES COPY", value: "\(analytics.totalNotedPages) / \(analytics.totalPlacedPages)p")
                    metricTile(label: "PDF READY", value: "\(report.chaptersWithReadyPdfCount) / \(report.totalChapters)")
                }

                HStack(spacing: 6) {
                    actionChip("Copy Audit Report") {
                        vaultStore.copyFullStoryAuditReport()
                    }
                    actionChip("Export .md…") {
                        vaultStore.exportFullStoryAuditReportMarkdown()
                    }
                }
            }
        }

        if !analytics.activeFindings.isEmpty {
            inspectorSection(title: "TOP STORY DOCTOR ITEMS", icon: .checklist) {
                VStack(spacing: 6) {
                    ForEach(analytics.activeFindings.prefix(5)) { finding in
                        Button {
                            if let chId = finding.chapterId { vaultStore.selectedChapterId = chId }
                            if let beatId = finding.beatId { vaultStore.selectedBeatId = beatId }
                            vaultStore.selectedPlacementId = finding.placementId
                            navState.openSubTab("story.chapters", in: .story)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("[\(finding.severity.label)] \(finding.title)")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                Text(finding.detail)
                                    .font(.system(size: 9.5))
                                    .foregroundColor(OmniTheme.textMuted)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(7)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.48)))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var storyDoctorOverviewInspector: some View {
        let analytics = vaultStore.storyComprehensiveAnalytics
        let health = analytics.healthScore

        inspectorSection(title: "AUDIT BREAKDOWN", icon: .shield) {
            VStack(alignment: .leading, spacing: 9) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    metricTile(label: "ERRORS", value: "\(health.activeErrorCount)")
                    metricTile(label: "WARNINGS", value: "\(health.activeWarningCount)")
                    metricTile(label: "SUGGESTIONS", value: "\(health.activeInfoCount)")
                    metricTile(label: "IGNORED", value: "\(health.dismissedCount)")
                }

                VStack(spacing: 4) {
                    ForEach(StoryAuditCategory.allCases) { cat in
                        let cnt = analytics.activeFindings.filter { $0.category == cat }.count
                        HStack {
                            Text(cat.label)
                                .font(.system(size: 10.5))
                                .foregroundColor(OmniTheme.textSecondary)
                            Spacer()
                            Text("\(cnt)")
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundColor(cnt > 0 ? OmniTheme.highlight : OmniTheme.textMuted)
                        }
                    }
                }

                if health.dismissedCount > 0 {
                    actionChip("Restore All Dismissed (\(health.dismissedCount))") {
                        vaultStore.restoreAllDismissedAuditFindings()
                    }
                }

                actionChip("Copy Audit Report") {
                    vaultStore.copyFullStoryAuditReport()
                }
            }
        }
    }

    @ViewBuilder
    private var pacingMotifsOverviewInspector: some View {
        let analytics = vaultStore.storyComprehensiveAnalytics
        let orderedPages = vaultStore.orderedStoryPages

        if case .motif(let motifId, let chapterId) = vaultStore.storyOverviewSelection,
           let rule = vaultStore.storyMotifs.first(where: { $0.id == motifId }) {
            let matches = StoryAnalyticsEngine.matchingPages(forMotif: rule, chapterId: chapterId, orderedPages: orderedPages)
            let chapterCol = chapterId.flatMap { chId in vaultStore.storyChapters.enumerated().first(where: { $0.element.id == chId }) }

            inspectorSection(title: "MOTIF INSPECTOR", icon: .tag) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(rule.label)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)

                    if let chapterCol {
                        HStack(spacing: 6) {
                            Text(String(format: "Ch %02d · %@", chapterCol.offset + 1, chapterCol.element.title))
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)
                                .lineLimit(1)
                            Spacer()
                            Button {
                                vaultStore.storyOverviewSelection = .motif(motifId: motifId, chapterId: nil)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 11))
                                    .foregroundColor(OmniTheme.textSecondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.burgundy.opacity(0.42)))
                    }

                    Text("Tags: \(rule.matchTags.joined(separator: ", "))")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                }
            }

            overviewMatchedPagesSection(matches: matches)
        } else {
            inspectorSection(title: "PACING & DIALOGUE SUMMARY", icon: .storyboard) {
                let totalP = analytics.totalPlacedPages
                let silentPct = totalP > 0 ? (Double(analytics.totalSilentPages) / Double(totalP)) * 100.0 : 0.0
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    metricTile(label: "TOTAL PAGES", value: "\(totalP) (\(analytics.healthScore.isTotalPageCountEven ? "Even" : "Odd"))")
                    metricTile(label: "RIGHT TURNS", value: "\(analytics.rightTurnEndingsCount) / \(analytics.populatedChaptersCount)")
                    metricTile(label: "TOTAL WORDS", value: "\(analytics.totalWords)")
                    metricTile(label: "SILENT PAGES", value: String(format: "%d (%.0f%%)", analytics.totalSilentPages, silentPct))
                }
            }
            emptyInspectorState("Click any Motif heatmap cell on the left to inspect all matching Story pages.")
        }
    }

    @ViewBuilder
    private var openGapsOverviewInspector: some View {
        let gapsReport = vaultStore.storyOpenGapsReport
        let groups = gapsReport.filteredGroups(by: vaultStore.storyGapFilterMode)

        inspectorSection(title: "OPEN GAPS SUMMARY", icon: .checklist) {
            VStack(alignment: .leading, spacing: 9) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    metricTile(label: "MISSING PAGES", value: "\(gapsReport.totalMissingPages)")
                    metricTile(label: "EMPTY BEATS", value: "\(gapsReport.emptyBeatCount)")
                    metricTile(label: "PARTIAL BEATS", value: "\(gapsReport.partialBeatCount)")
                    metricTile(label: "FILLED BEATS", value: "\(gapsReport.completedBeatCount) / \(gapsReport.totalBeatCount)")
                }

                if gapsReport.totalTargetPages > 0 {
                    let ratio = min(1.0, max(0.0, Double(gapsReport.totalPlacedPages) / Double(gapsReport.totalTargetPages)))
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("TEMPLATE FILL")
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                            Spacer()
                            Text("\(gapsReport.totalPlacedPages)/\(gapsReport.totalTargetPages)p (\(Int((ratio * 100).rounded()))%)")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textSecondary)
                        }
                        OmniProgressBar(progress: ratio, height: 6)
                    }
                }

                actionChip("Copy Shot List") {
                    vaultStore.copyOpenGapsShotList()
                }
            }
        }

        if groups.isEmpty {
            emptyInspectorState(
                gapsReport.totalOpenBeatCount == 0
                    ? "All template beats currently meet their target page counts."
                    : "No completely empty beats under current filter."
            )
        } else {
            inspectorSection(title: "BY CHAPTER (\(groups.count))", icon: .tree) {
                VStack(spacing: 5) {
                    ForEach(groups) { group in
                        Button {
                            if let firstGap = group.beatGaps.first {
                                vaultStore.selectedChapterId = group.chapter.id
                                vaultStore.selectedBeatId = firstGap.beat.id
                                vaultStore.selectedPlacementId = nil
                                vaultStore.isStoryVaultDrawerOpen = true
                                navState.openSubTab("story.chapters", in: .story)
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(Color(hex: group.chapter.colorHex))
                                    .frame(width: 6, height: 6)
                                Text(String(format: "%02d · %@", group.chapterNumber, group.chapter.title))
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(1)
                                Spacer()
                                Text("+\(group.missingPages)p")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundColor(OmniTheme.statusWarning)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.45)))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var castMatrixOverviewInspector: some View {
        let report = vaultStore.storyOverviewReport
        let orderedPages = vaultStore.orderedStoryPages
        let validCharIds = Set(vaultStore.characters.map(\.id))

        if let selection = vaultStore.storyOverviewSelection {
            let matches = report.matchingPages(
                for: selection,
                orderedPages: orderedPages,
                validCharacterIds: validCharIds
            )

            switch selection {
            case .character(let charId, let chapterId):
                let row = report.characterRows.first(where: { $0.character.id == charId })
                let chapterCol = chapterId.flatMap { chId in report.chapters.first(where: { $0.id == chId }) }
                let portrait = row?.character.portraitAssetId.flatMap { vaultStore.asset(forId: $0) }

                inspectorSection(title: "CAST DEEP-DIVE", icon: .characters) {
                    VStack(alignment: .leading, spacing: 9) {
                        HStack(spacing: 10) {
                            Group {
                                if let portrait {
                                    ComicPageThumbnailView(cacheKey: portrait.id, fileURL: portrait.fileURL, maxPixelSize: 180, cornerRadius: 6)
                                } else {
                                    ZStack {
                                        OmniTheme.burgundy.opacity(0.55)
                                        Text(String((row?.character.name ?? "?").prefix(1)).uppercased())
                                            .font(.system(size: 15, weight: .bold, design: .rounded))
                                            .foregroundColor(OmniTheme.highlight)
                                    }
                                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                }
                            }
                            .frame(width: 40, height: 60)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.9))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(row?.character.name ?? "Character")
                                    .font(.system(size: 13.5, weight: .bold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(1)

                                if let role = row?.character.role, !role.isEmpty {
                                    Text(role)
                                        .font(.system(size: 10.5))
                                        .foregroundColor(OmniTheme.textSecondary)
                                        .lineLimit(1)
                                }

                                if let firstCh = row?.firstAppearanceChapterNumber,
                                   let firstPg = row?.firstAppearancePageNumber,
                                   let lastCh = row?.lastAppearanceChapterNumber,
                                   let lastPg = row?.lastAppearancePageNumber {
                                    Text("First Ch \(String(format: "%02d", firstCh)) · p.\(firstPg)  |  Last Ch \(String(format: "%02d", lastCh)) · p.\(lastPg)")
                                        .font(.system(size: 9.5, design: .monospaced))
                                        .foregroundColor(OmniTheme.textMuted)
                                        .lineLimit(1)
                                }
                            }
                        }

                        if let chapterCol {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(Color(hex: chapterCol.chapter.colorHex))
                                    .frame(width: 6, height: 6)
                                Text(String(format: "Ch %02d · %@", chapterCol.chapterNumber, chapterCol.chapter.title))
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Button {
                                    vaultStore.storyOverviewSelection = .character(characterId: charId, chapterId: nil)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 11))
                                        .foregroundColor(OmniTheme.textSecondary)
                                }
                                .buttonStyle(.plain)
                                .pointingHandCursor()
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.burgundy.opacity(0.42)))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.8))
                        }

                        if let chapterCol, let cell = row?.cellsByChapterId[chapterCol.id] {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "IN CHAPTER", value: "\(cell.totalCount)p")
                                metricTile(label: "CH. SHARE", value: formatOverviewPercent(cell.chapterSharePercent))
                                metricTile(label: "LEAD / CO", value: "\(cell.leadCount)L / \(cell.coStarCount)C")
                                metricTile(label: "BOOK TOTAL", value: "\(row?.totalPages ?? 0)p (\(formatOverviewPercent(row?.screenTimePercent ?? 0)))")
                            }
                        } else if let row {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "PAGES", value: "\(row.totalPages) / \(row.totalStoryPages)")
                                metricTile(label: "SCREEN TIME", value: formatOverviewPercent(row.screenTimePercent))
                                metricTile(label: "LEAD / CO", value: "\(row.leadPages)L / \(row.coStarPages)C")
                                metricTile(label: "CHAPTERS", value: "\(row.chaptersPresentCount) / \(row.totalChaptersCount)")
                            }
                        }

                        VStack(spacing: 6) {
                            if let jumpChapter = chapterCol?.chapter ?? matches.first?.page.chapter {
                                actionChip("Jump to Chapter →") {
                                    vaultStore.selectedChapterId = jumpChapter.id
                                    if let firstMatch = matches.first(where: { $0.page.chapter.id == jumpChapter.id }) {
                                        vaultStore.selectedBeatId = firstMatch.page.beat.id
                                        vaultStore.selectedPlacementId = firstMatch.page.placement.id
                                    } else {
                                        vaultStore.selectedBeatId = vaultStore.beats(forChapterId: jumpChapter.id).first?.id
                                        vaultStore.selectedPlacementId = nil
                                    }
                                    navState.openSubTab("story.chapters", in: .story)
                                }
                            }

                            HStack(spacing: 6) {
                                actionChip("Show in Vault") {
                                    vaultStore.clearVaultFilters()
                                    vaultStore.filterCharacterId = charId
                                    navState.openSubTab("vault.assets", in: .vault)
                                }
                                actionChip("Edit Character") {
                                    vaultStore.selectedCharacterId = charId
                                    navState.openSubTab("characters.roster", in: .characters)
                                }
                            }
                        }
                    }
                }

                if chapterId == nil, let row, !report.chapters.isEmpty {
                    let activeChapters = report.chapters.filter { (row.cellsByChapterId[$0.id]?.totalCount ?? 0) > 0 }
                    if !activeChapters.isEmpty {
                        inspectorSection(title: "BY CHAPTER", icon: .tree) {
                            VStack(spacing: 4) {
                                ForEach(activeChapters) { col in
                                    if let cell = row.cellsByChapterId[col.id] {
                                        Button {
                                            vaultStore.storyOverviewSelection = .character(characterId: charId, chapterId: col.id)
                                        } label: {
                                            HStack(spacing: 6) {
                                                Circle()
                                                    .fill(Color(hex: col.chapter.colorHex))
                                                    .frame(width: 5, height: 5)
                                                Text(String(format: "%02d · %@", col.chapterNumber, col.chapter.title))
                                                    .font(.system(size: 10.5, weight: .medium))
                                                    .foregroundColor(OmniTheme.textPrimary)
                                                    .lineLimit(1)
                                                Spacer()
                                                Text("\(cell.totalCount)p")
                                                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                                    .foregroundColor(OmniTheme.highlight)
                                                if cell.coStarCount > 0 {
                                                    Text("(\(cell.leadCount)L/\(cell.coStarCount)C)")
                                                        .font(.system(size: 9, design: .monospaced))
                                                        .foregroundColor(OmniTheme.textMuted)
                                                }
                                            }
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 5)
                                            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.45)))
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                        .pointingHandCursor()
                                    }
                                }
                            }
                        }
                    }
                }

                overviewMatchedPagesSection(matches: matches)

            case .unassigned(let chapterId):
                let chapterCol = chapterId.flatMap { chId in report.chapters.first(where: { $0.id == chId }) }

                inspectorSection(title: "UNTAGGED PAGES", icon: .characters) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(matches.count) page(s) without a character")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(OmniTheme.statusWarning)

                        if let chapterCol {
                            HStack(spacing: 6) {
                                Text(String(format: "Ch %02d · %@", chapterCol.chapterNumber, chapterCol.chapter.title))
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(1)
                                Spacer()
                                Button {
                                    vaultStore.storyOverviewSelection = .unassigned(chapterId: nil)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 11))
                                        .foregroundColor(OmniTheme.textSecondary)
                                }
                                .buttonStyle(.plain)
                                .pointingHandCursor()
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.statusWarning.opacity(0.14)))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.statusWarning.opacity(0.4), lineWidth: 0.8))
                        } else {
                            Text("Assign a character below to include these pages in cast screen time.")
                                .font(.system(size: 10.5))
                                .foregroundColor(OmniTheme.textSecondary)
                        }
                    }
                }

                inspectorSection(title: "QUICK CHARACTER ASSIGN", icon: .checklist) {
                    if matches.isEmpty {
                        Text("No untagged pages in this scope.")
                            .font(.system(size: 11))
                            .foregroundColor(OmniTheme.textMuted)
                    } else {
                        VStack(spacing: 8) {
                            ForEach(matches) { item in
                                HStack(spacing: 8) {
                                    ComicPageThumbnailView(
                                        cacheKey: item.page.asset.id,
                                        fileURL: item.page.asset.fileURL,
                                        maxPixelSize: 160,
                                        cornerRadius: 5
                                    )
                                    .frame(width: 34, height: 51)
                                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(String(format: "p.%d · Ch %02d", item.page.globalPageNumber, item.page.chapterIndex + 1))
                                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                                            .foregroundColor(OmniTheme.textPrimary)
                                            .lineLimit(1)
                                        Text(item.page.beat.title)
                                            .font(.system(size: 9.5))
                                            .foregroundColor(OmniTheme.textMuted)
                                            .lineLimit(1)

                                        HStack(spacing: 5) {
                                            Menu {
                                                if vaultStore.characters.isEmpty {
                                                    Text("No characters yet")
                                                } else {
                                                    ForEach(vaultStore.characters) { ch in
                                                        Button(ch.name) {
                                                            vaultStore.assignCharacterToAssets(ch.id, assetIds: [item.page.asset.id])
                                                        }
                                                    }
                                                }
                                            } label: {
                                                HStack(spacing: 4) {
                                                    Text("Assign…")
                                                    Image(systemName: "chevron.down")
                                                        .font(.system(size: 8))
                                                }
                                                .font(.system(size: 10, weight: .semibold))
                                                .foregroundColor(OmniTheme.statusWarning)
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 3)
                                                .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.statusWarning.opacity(0.14)))
                                                .overlay(RoundedRectangle(cornerRadius: 5).stroke(OmniTheme.statusWarning.opacity(0.45), lineWidth: 0.7))
                                            }
                                            .menuStyle(.borderlessButton)
                                            .fixedSize()
                                            .pointingHandCursor()

                                            Button {
                                                vaultStore.selectedChapterId = item.page.chapter.id
                                                vaultStore.selectedBeatId = item.page.beat.id
                                                vaultStore.selectedPlacementId = item.page.placement.id
                                                navState.openSubTab("story.chapters", in: .story)
                                            } label: {
                                                Text("Jump →")
                                                    .font(.system(size: 10, weight: .semibold))
                                                    .foregroundColor(OmniTheme.textSecondary)
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 3)
                                                    .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.bgCard.opacity(0.6)))
                                            }
                                            .buttonStyle(.plain)
                                            .pointingHandCursor()
                                        }
                                    }
                                    Spacer(minLength: 2)
                                }
                                .padding(6)
                                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.42)))
                            }
                        }
                    }
                }
            case .pairing(let charAId, let charBId):
                let nameA = vaultStore.characterName(for: charAId) ?? "Character A"
                let nameB = vaultStore.characterName(for: charBId) ?? "Character B"

                inspectorSection(title: "CHARACTER PAIRING", icon: .characters) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(nameA) × \(nameB)")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(OmniTheme.textPrimary)
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                            metricTile(label: "SHARED PAGES", value: "\(matches.count)")
                            let chSet = Set(matches.map { $0.page.chapter.id })
                            metricTile(label: "CHAPTERS", value: "\(chSet.count)")
                        }
                    }
                }

                overviewMatchedPagesSection(matches: matches)

            case .motif(let motifId, let chapterId):
                let rule = vaultStore.storyMotifs.first(where: { $0.id == motifId })
                let motifMatches = rule.map {
                    StoryAnalyticsEngine.matchingPages(forMotif: $0, chapterId: chapterId, orderedPages: orderedPages)
                } ?? []
                inspectorSection(title: "MOTIF SELECTION", icon: .tag) {
                    Text(rule?.label ?? "Motif")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)
                }
                overviewMatchedPagesSection(matches: motifMatches)
            }
        } else {
            inspectorSection(title: "OVERVIEW SUMMARY", icon: .storyboard) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    metricTile(label: "STORY PAGES", value: "\(report.totalStoryPages)")
                    metricTile(label: "CHAPTERS", value: "\(report.chapters.count)")
                    metricTile(label: "ACTIVE CAST", value: "\(report.activeCastCount) / \(report.totalCastCount)")
                    metricTile(label: "UNTAGGED", value: "\(report.unassignedTotalPages)")
                }
            }
            emptyInspectorState("Click any Character row or Chapter cell in the matrix to inspect screen time and placed pages.")
        }
    }

    @ViewBuilder
    private func overviewMatchedPagesSection(matches: [StoryOverviewPageAppearance]) -> some View {
        inspectorSection(title: "STORY PAGES (\(matches.count))", icon: .photo) {
            if matches.isEmpty {
                Text("No placed Story pages match this selection.")
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textMuted)
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(matches) { item in
                        Button {
                            vaultStore.selectedChapterId = item.page.chapter.id
                            vaultStore.selectedBeatId = item.page.beat.id
                            vaultStore.selectedPlacementId = item.page.placement.id
                            navState.openSubTab("story.chapters", in: .story)
                        } label: {
                            VStack(spacing: 4) {
                                ZStack(alignment: .topTrailing) {
                                    ComicPageThumbnailView(
                                        cacheKey: item.page.asset.id,
                                        fileURL: item.page.asset.fileURL,
                                        maxPixelSize: 220,
                                        cornerRadius: 7
                                    )
                                    .aspectRatio(2.0 / 3.0, contentMode: .fit)
                                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                                    Text("p.\(item.page.globalPageNumber)")
                                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(Color.black.opacity(0.75)))
                                        .padding(4)
                                }

                                HStack(spacing: 4) {
                                    Text(item.isLead ? "LEAD" : "CO-STAR")
                                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                                        .foregroundColor(item.isLead ? OmniTheme.highlight : OmniTheme.statusWarning)
                                    Spacer()
                                    Text(String(format: "Ch %02d", item.page.chapterIndex + 1))
                                        .font(.system(size: 8.5, design: .monospaced))
                                        .foregroundColor(OmniTheme.textMuted)
                                }
                            }
                            .padding(5)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.45)))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle.opacity(0.8), lineWidth: 0.7))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .contextMenu {
                            Button("Jump to Story Page") {
                                vaultStore.selectedChapterId = item.page.chapter.id
                                vaultStore.selectedBeatId = item.page.beat.id
                                vaultStore.selectedPlacementId = item.page.placement.id
                                navState.openSubTab("story.chapters", in: .story)
                            }
                            Button("Open in Finish") {
                                vaultStore.selectedFinishPlacementId = item.page.placement.id
                                navState.openSubTab("finish.workbench", in: .finish)
                            }
                            Button("Show in Vault") {
                                vaultStore.clearVaultFilters()
                                vaultStore.selectVaultAsset(item.page.asset)
                                navState.openSubTab("vault.assets", in: .vault)
                            }
                            Button("Quick Look") {
                                vaultStore.quickLookAsset = item.page.asset
                            }
                        }
                    }
                }
            }
        }
    }

    private func formatOverviewPercent(_ pct: Double) -> String {
        if pct <= 0 { return "0%" }
        if pct < 10.0 { return String(format: "%.1f%%", pct) }
        return String(format: "%.0f%%", pct)
    }
}
