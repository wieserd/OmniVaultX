import SwiftUI

// MARK: - Shared Formatting & Card Styling Helpers

private func formatVaultBytes(_ bytes: Int64) -> String {
    guard bytes > 0 else { return "0 KB" }
    return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
}

private func vaultSeverityColor(_ severity: VaultAuditSeverity) -> Color {
    switch severity {
    case .error: return OmniTheme.highlight
    case .warning: return OmniTheme.statusWarning
    case .info: return OmniTheme.textSecondary
    case .ok: return OmniTheme.statusSuccess
    }
}

private func vaultFilterQuickButton(title: String = "Filter →", tint: Color = OmniTheme.highlight, action: @escaping () -> Void) -> some View {
    Button(action: action) {
        Text(title)
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundColor(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(tint.opacity(0.14)))
            .overlay(Capsule().stroke(tint.opacity(0.4), lineWidth: 0.8))
    }
    .buttonStyle(.plain)
    .pointingHandCursor()
}

private func vaultCardContainer<Content: View>(@ViewBuilder content: () -> Content) -> some View {
    VStack(alignment: .leading, spacing: 12) {
        content()
    }
    .padding(14)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 13).fill(OmniTheme.bgDeep.opacity(0.5)))
    .overlay(RoundedRectangle(cornerRadius: 13).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
}

private func vaultSectionTitle(_ title: String, subtitle: String? = nil) -> some View {
    HStack(spacing: 8) {
        Text(title)
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .tracking(1.2)
            .foregroundColor(OmniTheme.textSecondary)
        Spacer()
        if let subtitle {
            Text(subtitle)
                .font(.system(size: 10))
                .foregroundColor(OmniTheme.textMuted)
        }
    }
}

@MainActor
private func drillDownQuickIssue(
    check: VaultHygieneCheckRow,
    vaultStore: VaultStore,
    navState: NavigationState
) {
    if let qf = check.quickFilter {
        vaultStore.openVaultAssetsFiltered(navState: navState, quickIssue: qf)
    } else if check.kind == .noCharacter {
        vaultStore.openVaultAssetsFiltered(navState: navState, characterId: "__none__")
    } else {
        vaultStore.openVaultAssetsFiltered(navState: navState, assetIds: Set(check.assetIds))
    }
}

// MARK: - 1. Status & Health Section

public struct VaultOverviewStatusHealthSectionView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    let analytics: VaultComprehensiveAnalytics

    public init(
        vaultStore: VaultStore,
        navState: NavigationState,
        analytics: VaultComprehensiveAnalytics
    ) {
        self.vaultStore = vaultStore
        self.navState = navState
        self.analytics = analytics
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                healthBanner
                workflowStageCard
                liveDatabaseHygieneCard
                diskIntegrityCard
            }
            .padding(16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var healthBanner: some View {
        let score = analytics.healthScore
        let scoreColor: Color = {
            if score.score >= 88 { return OmniTheme.statusSuccess }
            if score.score >= 70 { return OmniTheme.statusWarning }
            return OmniTheme.highlight
        }()
        let usedPct = analytics.totalAssets > 0
            ? Int(round(Double(analytics.inStoryCount) / Double(analytics.totalAssets) * 100.0))
            : 0

        return HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("VAULT HEALTH SCORE")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(OmniTheme.textMuted)
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text("\(score.score)")
                        .font(.system(size: 30, weight: .heavy, design: .monospaced))
                        .foregroundColor(scoreColor)
                    Text("/ 100")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                }
                Text(score.gradeLabel)
                    .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                    .foregroundColor(scoreColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(scoreColor.opacity(0.16)))
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 11).fill(OmniTheme.bgCard.opacity(0.65)))
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(scoreColor.opacity(0.4), lineWidth: 0.9))

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    metricChip(label: "TOTAL ASSETS", value: "\(analytics.totalAssets)", tint: OmniTheme.textPrimary) {
                        vaultStore.openVaultAssetsFiltered(navState: navState)
                    }
                    metricChip(label: "STORAGE", value: formatVaultBytes(analytics.totalBytes), tint: OmniTheme.highlight) {
                        vaultStore.vaultOverviewMode = .modelsSpecs
                    }
                    metricChip(label: "IN STORY", value: "\(analytics.inStoryCount) (\(usedPct)%)", tint: OmniTheme.statusSuccess) {
                        vaultStore.openVaultAssetsFiltered(navState: navState, storyUsage: .inStory)
                    }
                    metricChip(label: "UNUSED RESERVE", value: "\(analytics.unusedCount)", tint: OmniTheme.statusWarning) {
                        vaultStore.openVaultAssetsFiltered(navState: navState, storyUsage: .unassigned)
                    }
                    metricChip(label: "UNUSED GEMS", value: "\(analytics.unusedGemAssetIds.count)", tint: OmniTheme.highlight) {
                        vaultStore.vaultOverviewSelection = .unusedGems
                    }
                }

                HStack(spacing: 14) {
                    let activeDupCount = analytics.activeDuplicateClusters.count
                    Text("Near-Duplicates: \(activeDupCount) cluster(s) · ~\(formatVaultBytes(analytics.reclaimableDuplicateBytes)) reclaimable")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(activeDupCount > 0 ? OmniTheme.statusWarning : OmniTheme.textSecondary)
                    Text("·")
                        .foregroundColor(OmniTheme.textMuted)
                    Text("Low Reserve Cast: \(analytics.lowReserveCharacterCount)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(analytics.lowReserveCharacterCount > 0 ? OmniTheme.statusWarning : OmniTheme.textSecondary)
                }
            }

            Spacer()
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 13).fill(OmniTheme.bgDeep.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }

    private func metricChip(label: String, value: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
                Text(value)
                    .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                    .foregroundColor(tint)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.55)))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle.opacity(0.9), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    private var workflowStageCard: some View {
        let wf = analytics.workflowBreakdown
        let total = max(1, wf.totalCount)

        return vaultCardContainer {
            vaultSectionTitle("PRODUCTION WORKFLOW BREAKDOWN", subtitle: "Click Rework, Upscaling, or Ready to filter Vault Assets")

            GeometryReader { geo in
                HStack(spacing: 2) {
                    if wf.finishedCount > 0 {
                        Rectangle()
                            .fill(OmniTheme.statusSuccess)
                            .frame(width: max(4, geo.size.width * CGFloat(wf.finishedCount) / CGFloat(total)))
                    }
                    if wf.upscalingCount > 0 {
                        Rectangle()
                            .fill(OmniTheme.highlight)
                            .frame(width: max(4, geo.size.width * CGFloat(wf.upscalingCount) / CGFloat(total)))
                    }
                    if wf.reworkCount > 0 {
                        Rectangle()
                            .fill(OmniTheme.statusWarning)
                            .frame(width: max(4, geo.size.width * CGFloat(wf.reworkCount) / CGFloat(total)))
                    }
                    if wf.openCount > 0 {
                        Rectangle()
                            .fill(OmniTheme.textMuted.opacity(0.35))
                            .frame(width: max(4, geo.size.width * CGFloat(wf.openCount) / CGFloat(total)))
                    }
                }
            }
            .frame(height: 10)
            .clipShape(Capsule())
            .background(Capsule().fill(OmniTheme.bgCard.opacity(0.5)))

            HStack(spacing: 10) {
                stagePill(title: "Finished ✓", count: wf.finishedCount, tint: OmniTheme.statusSuccess) {
                    vaultStore.openVaultAssetsFiltered(navState: navState, tagName: WorkflowStage.ready.tag)
                }
                stagePill(title: "Upscaling", count: wf.upscalingCount, tint: OmniTheme.highlight) {
                    vaultStore.openVaultAssetsFiltered(navState: navState, tagName: WorkflowStage.upscaling.tag)
                }
                stagePill(title: "Rework", count: wf.reworkCount, tint: OmniTheme.statusWarning) {
                    vaultStore.openVaultAssetsFiltered(navState: navState, tagName: WorkflowStage.rework.tag)
                }
                stagePill(title: "Open / Unmarked", count: wf.openCount, tint: OmniTheme.textSecondary) {
                    let openIds = Set(vaultStore.assets.filter { $0.workflowStage == nil }.map(\.id))
                    vaultStore.openVaultAssetsFiltered(navState: navState, assetIds: openIds)
                }
            }
        }
    }

    private func stagePill(title: String, count: Int, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Circle().fill(tint).frame(width: 7, height: 7)
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(OmniTheme.textPrimary)
                Spacer()
                Text("\(count)")
                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                    .foregroundColor(tint)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.45)))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(tint.opacity(0.32), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    private var liveDatabaseHygieneCard: some View {
        let dbChecks = analytics.hygieneChecks.filter { !$0.requiresDiskScan }
        return vaultCardContainer {
            vaultSectionTitle("LIVE LIBRARY HYGIENE & PRINT QUALITY", subtitle: "Click row to inspect · click Filter → to browse in Assets")

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(dbChecks) { check in
                    hygieneCheckCard(check)
                }
            }
        }
    }

    private var diskIntegrityCard: some View {
        let diskChecks = analytics.hygieneChecks.filter { $0.requiresDiskScan }
        let outOfSyncCount = vaultStore.vaultHealthReport?.metadataOutOfSyncAssets.count ?? 0

        return vaultCardContainer {
            HStack(spacing: 8) {
                Text("DISK FILES & EMBEDDED METADATA INTEGRITY")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(OmniTheme.textSecondary)

                if vaultStore.isScanningVaultHealth {
                    ProgressView().controlSize(.mini).tint(OmniTheme.highlight)
                    Text("Scanning disk files…")
                        .font(.system(size: 10.5))
                        .foregroundColor(OmniTheme.textMuted)
                }

                Spacer()

                if outOfSyncCount > 0 {
                    Button {
                        vaultStore.reembedAllOutOfSyncMetadata()
                    } label: {
                        HStack(spacing: 5) {
                            if vaultStore.isRepairingMetadata {
                                ProgressView().controlSize(.mini).tint(.white)
                            }
                            Text(vaultStore.isRepairingMetadata ? "Repairing…" : "Repair All Metadata (\(outOfSyncCount))")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                    }
                    .buttonStyle(.plain)
                    .disabled(vaultStore.isRepairingMetadata)
                    .pointingHandCursor()
                }
            }

            if !analytics.hasDiskHealthScan && !vaultStore.isScanningVaultHealth {
                HStack(spacing: 12) {
                    Text("Disk scan has not run yet for this project.")
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textSecondary)
                    Spacer()
                    Button("Scan Disk & Metadata") {
                        vaultStore.runVaultHealthScan()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.burgundy.opacity(0.85)))
                    .pointingHandCursor()
                }
                .padding(.vertical, 4)
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(diskChecks) { check in
                        hygieneCheckCard(check)
                    }
                }
            }
        }
    }

    private func hygieneCheckCard(_ check: VaultHygieneCheckRow) -> some View {
        let selected = vaultStore.vaultOverviewSelection == .hygieneCheck(check.kind)
        let tint = vaultSeverityColor(check.severity)

        return HStack(spacing: 10) {
            Button {
                vaultStore.vaultOverviewSelection = .hygieneCheck(check.kind)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: check.count == 0 && check.isDiskScanAvailable ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(tint)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(check.title)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                            .lineLimit(1)
                        Text(check.subtitle)
                            .font(.system(size: 10))
                            .foregroundColor(OmniTheme.textMuted)
                            .lineLimit(1)
                    }

                    Spacer()

                    Text(check.requiresDiskScan && !check.isDiskScanAvailable ? "—" : "\(check.count)")
                        .font(.system(size: 15, weight: .heavy, design: .monospaced))
                        .foregroundColor(tint)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .pointingHandCursor()

            if check.count > 0 && check.isDiskScanAvailable {
                vaultFilterQuickButton(tint: tint) {
                    drillDownQuickIssue(check: check, vaultStore: vaultStore, navState: navState)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 10).fill(selected ? OmniTheme.burgundy.opacity(0.32) : OmniTheme.bgCard.opacity(0.45)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(selected ? OmniTheme.highlight : tint.opacity(0.3), lineWidth: selected ? 1.4 : 0.8))
    }
}

// MARK: - 2. Pool & Reserve Section

public struct VaultOverviewPoolReserveSectionView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    let analytics: VaultComprehensiveAnalytics

    public init(
        vaultStore: VaultStore,
        navState: NavigationState,
        analytics: VaultComprehensiveAnalytics
    ) {
        self.vaultStore = vaultStore
        self.navState = navState
        self.analytics = analytics
    }

    public var body: some View {
        let sortedRows = analytics.sortedCharacterRows(by: vaultStore.vaultReserveSortMode)

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                summaryStrip
                characterReserveCard(rows: sortedRows)
            }
            .padding(16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var summaryStrip: some View {
        HStack(spacing: 10) {
            summaryCallout(
                title: "LOW RESERVE CAST",
                value: "\(analytics.lowReserveCharacterCount)",
                subtitle: "< \(vaultStore.vaultAuditThresholds.lowCharacterReserveCount) unused renders left",
                tint: analytics.lowReserveCharacterCount > 0 ? OmniTheme.statusWarning : OmniTheme.statusSuccess,
                isSelected: false,
                onSelect: {
                    if let firstLow = analytics.sortedCharacterRows(by: .unusedAscending).first(where: \.isLowReserve) {
                        vaultStore.vaultOverviewSelection = .characterReserve(characterId: firstLow.character.id)
                    }
                },
                onFilter: nil
            )

            let unassignedSelected = vaultStore.vaultOverviewSelection == .unassignedPool
            summaryCallout(
                title: "UNASSIGNED POOL",
                value: "\(analytics.unassignedAssetIds.count)",
                subtitle: "No Primary or Co-Star linked",
                tint: analytics.unassignedAssetIds.isEmpty ? OmniTheme.statusSuccess : OmniTheme.highlight,
                isSelected: unassignedSelected,
                onSelect: {
                    vaultStore.vaultOverviewSelection = .unassignedPool
                },
                onFilter: analytics.unassignedAssetIds.isEmpty ? nil : {
                    vaultStore.openVaultAssetsFiltered(navState: navState, characterId: "__none__")
                }
            )

            let gemsSelected = vaultStore.vaultOverviewSelection == .unusedGems
            summaryCallout(
                title: "UNUSED GEMS",
                value: "\(analytics.unusedGemAssetIds.count)",
                subtitle: "Not in Story · Tagged · Print Ready",
                tint: OmniTheme.statusSuccess,
                isSelected: gemsSelected,
                onSelect: {
                    vaultStore.vaultOverviewSelection = .unusedGems
                },
                onFilter: analytics.unusedGemAssetIds.isEmpty ? nil : {
                    vaultStore.openVaultAssetsFiltered(navState: navState, quickIssue: .unusedGems)
                }
            )
        }
    }

    private func summaryCallout(
        title: String,
        value: String,
        subtitle: String,
        tint: Color,
        isSelected: Bool,
        onSelect: @escaping () -> Void,
        onFilter: (() -> Void)?
    ) -> some View {
        HStack(spacing: 10) {
            Button(action: onSelect) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                    Text(value)
                        .font(.system(size: 20, weight: .heavy, design: .monospaced))
                        .foregroundColor(tint)
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundColor(OmniTheme.textSecondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .pointingHandCursor()

            if let onFilter {
                vaultFilterQuickButton(tint: tint, action: onFilter)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 11).fill(isSelected ? OmniTheme.burgundy.opacity(0.34) : OmniTheme.bgDeep.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(isSelected ? OmniTheme.highlight : OmniTheme.borderSubtle, lineWidth: isSelected ? 1.4 : 0.9))
    }

    private func characterReserveCard(rows: [VaultCharacterReserveRow]) -> some View {
        vaultCardContainer {
            vaultSectionTitle("CHARACTER INVENTORY & FRESH RESERVE", subtitle: "Unused assets determine how much fresh art remains before Story placement")

            if rows.isEmpty {
                Text("No characters created in this project yet. Add cast members in Characters (⌘3).")
                    .font(.system(size: 12))
                    .foregroundColor(OmniTheme.textSecondary)
                    .padding(.vertical, 12)
            } else {
                VStack(spacing: 0) {
                    HStack(spacing: 8) {
                        Text("CHARACTER").frame(maxWidth: .infinity, alignment: .leading)
                        Text("TOTAL").frame(width: 58, alignment: .center)
                        Text("IN STORY").frame(width: 66, alignment: .center)
                        Text("UNUSED").frame(width: 82, alignment: .center)
                        Text("LEAD / CO").frame(width: 78, alignment: .center)
                        Text("READY ✓").frame(width: 62, alignment: .center)
                        Text("STORAGE").frame(width: 72, alignment: .trailing)
                        Text("ACTION").frame(width: 76, alignment: .trailing)
                    }
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(OmniTheme.bgDeep.opacity(0.75))

                    Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

                    ForEach(Array(rows.enumerated()), id: \.element.id) { idx, row in
                        characterReserveRow(row: row, index: idx)
                        if idx < rows.count - 1 {
                            Rectangle().fill(OmniTheme.borderSubtle.opacity(0.45)).frame(height: 1)
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
            }
        }
    }

    private func characterReserveRow(row: VaultCharacterReserveRow, index: Int) -> some View {
        let selected = vaultStore.vaultOverviewSelection == .characterReserve(characterId: row.character.id)
        let portrait = row.character.portraitAssetId.flatMap { vaultStore.asset(forId: $0) }
        let reserveTint: Color = row.isLowReserve ? OmniTheme.statusWarning : OmniTheme.statusSuccess

        return HStack(spacing: 8) {
            Button {
                vaultStore.vaultOverviewSelection = .characterReserve(characterId: row.character.id)
            } label: {
                HStack(spacing: 9) {
                    Group {
                        if let portrait {
                            AsyncThumbnailView(cacheKey: portrait.id, fileURL: portrait.fileURL, maxPixelSize: 120)
                                .frame(width: 30, height: 30)
                                .clipShape(RoundedRectangle(cornerRadius: 7))
                        } else {
                            RoundedRectangle(cornerRadius: 7)
                                .fill(OmniTheme.burgundy.opacity(0.55))
                                .frame(width: 30, height: 30)
                                .overlay(
                                    Text(String(row.character.name.prefix(1)).uppercased())
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(OmniTheme.highlight)
                                )
                        }
                    }

                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 5) {
                            Text(row.character.name)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)
                                .lineLimit(1)
                            if row.isLowReserve {
                                Text("LOW")
                                    .font(.system(size: 8, weight: .heavy, design: .monospaced))
                                    .foregroundColor(.black)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(Capsule().fill(OmniTheme.statusWarning))
                            }
                        }
                        let meta = [row.character.species, row.character.role].filter { !$0.isEmpty }.joined(separator: " · ")
                        if !meta.isEmpty {
                            Text(meta)
                                .font(.system(size: 9.5))
                                .foregroundColor(OmniTheme.textMuted)
                                .lineLimit(1)
                        }
                    }
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, alignment: .leading)
            .pointingHandCursor()

            Text("\(row.totalAssets)")
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundColor(OmniTheme.textPrimary)
                .frame(width: 58, alignment: .center)

            Text("\(row.inStoryCount)")
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundColor(OmniTheme.textSecondary)
                .frame(width: 66, alignment: .center)

            Text("\(row.unusedCount)")
                .font(.system(size: 11.5, weight: .heavy, design: .monospaced))
                .foregroundColor(reserveTint)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(reserveTint.opacity(0.14)))
                .frame(width: 82, alignment: .center)

            Text("\(row.leadCount) / \(row.coStarCount)")
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundColor(OmniTheme.textSecondary)
                .frame(width: 78, alignment: .center)

            Text("\(row.finishedCount)")
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(row.finishedCount > 0 ? OmniTheme.statusSuccess : OmniTheme.textMuted)
                .frame(width: 62, alignment: .center)

            Text(formatVaultBytes(row.totalBytes))
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundColor(OmniTheme.textSecondary)
                .frame(width: 72, alignment: .trailing)

            HStack {
                Spacer()
                vaultFilterQuickButton(title: "Unused →", tint: row.unusedCount > 0 ? OmniTheme.highlight : OmniTheme.textMuted) {
                    vaultStore.openVaultAssetsFiltered(
                        navState: navState,
                        characterId: row.character.id,
                        storyUsage: .unassigned
                    )
                }
                .disabled(row.unusedCount == 0 && row.totalAssets == 0)
            }
            .frame(width: 76, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(selected ? OmniTheme.burgundy.opacity(0.28) : (index.isMultiple(of: 2) ? OmniTheme.bgCard.opacity(0.32) : OmniTheme.bgDeep.opacity(0.24)))
    }
}

// MARK: - 3. Duplicates & Burst Clusters Section

public struct VaultOverviewDuplicatesSectionView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    let analytics: VaultComprehensiveAnalytics

    public init(
        vaultStore: VaultStore,
        navState: NavigationState,
        analytics: VaultComprehensiveAnalytics
    ) {
        self.vaultStore = vaultStore
        self.navState = navState
        self.analytics = analytics
    }

    public var body: some View {
        let clusters = vaultStore.vaultDuplicatesShowDismissed
            ? analytics.allDuplicateClusters
            : analytics.activeDuplicateClusters

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                summaryBanner

                if clusters.isEmpty {
                    emptyClustersState
                } else {
                    LazyVStack(spacing: 12) {
                        ForEach(Array(clusters.enumerated()), id: \.element.id) { index, cluster in
                            clusterCard(cluster: cluster, clusterNumber: index + 1)
                        }
                    }
                }
            }
            .padding(16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var summaryBanner: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text("ACTIVE CLUSTERS")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
                Text("\(analytics.activeDuplicateClusters.count)")
                    .font(.system(size: 20, weight: .heavy, design: .monospaced))
                    .foregroundColor(analytics.activeDuplicateClusters.isEmpty ? OmniTheme.statusSuccess : OmniTheme.statusWarning)
            }

            Divider().frame(height: 30).overlay(OmniTheme.borderSubtle)

            VStack(alignment: .leading, spacing: 3) {
                Text("DUPLICATE RENDERS")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
                Text("\(analytics.totalDuplicateAssetsCount)")
                    .font(.system(size: 20, weight: .heavy, design: .monospaced))
                    .foregroundColor(OmniTheme.textPrimary)
            }

            Divider().frame(height: 30).overlay(OmniTheme.borderSubtle)

            VStack(alignment: .leading, spacing: 3) {
                Text("RECLAIMABLE SPACE")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
                Text(formatVaultBytes(analytics.reclaimableDuplicateBytes))
                    .font(.system(size: 20, weight: .heavy, design: .monospaced))
                    .foregroundColor(OmniTheme.highlight)
            }

            Spacer()

            HStack(spacing: 6) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 12))
                    .foregroundColor(OmniTheme.statusSuccess)
                Text("In-Story pages are protected & cannot be trashed here")
                    .font(.system(size: 10.5))
                    .foregroundColor(OmniTheme.textSecondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.statusSuccess.opacity(0.10)))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.statusSuccess.opacity(0.32), lineWidth: 0.8))
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 13).fill(OmniTheme.bgDeep.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }

    private func clusterCard(cluster: VaultDuplicateCluster, clusterNumber: Int) -> some View {
        let selected = vaultStore.vaultOverviewSelection == .duplicateCluster(clusterKey: cluster.id)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("CLUSTER #\(clusterNumber)")
                    .font(.system(size: 10.5, weight: .heavy, design: .monospaced))
                    .foregroundColor(OmniTheme.textPrimary)

                if cluster.hasExactPixelMatch {
                    Text("EXACT PIXEL MATCH")
                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                        .foregroundColor(.black)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(OmniTheme.highlight))
                } else {
                    Text("dHash Δ ≤ \(cluster.minHammingDistance)")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.statusWarning)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(OmniTheme.statusWarning.opacity(0.16)))
                }

                Text("\(cluster.assets.count) images · ~\(formatVaultBytes(cluster.reclaimableBytes)) reclaimable")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundColor(OmniTheme.textSecondary)

                if cluster.isDismissed {
                    Text("DISMISSED")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(OmniTheme.bgCard))
                }

                Spacer()

                if !cluster.trashableAssets.isEmpty {
                    Button {
                        vaultStore.batchTrashConfirmAssets = cluster.trashableAssets
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 10))
                            Text("Keep Best & Trash Rest (\(cluster.trashableAssets.count))")
                                .font(.system(size: 10.5, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }

                vaultFilterQuickButton(title: "Open in Assets →") {
                    vaultStore.openVaultAssetsFiltered(
                        navState: navState,
                        assetIds: Set(cluster.assets.map(\.id))
                    )
                }

                Button {
                    vaultStore.setDuplicateClusterDismissed(clusterKey: cluster.id, dismissed: !cluster.isDismissed)
                } label: {
                    Text(cluster.isDismissed ? "Restore" : "Not a Duplicate")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(OmniTheme.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.6)))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }

            ScrollView(.horizontal, showsIndicators: true) {
                HStack(spacing: 10) {
                    ForEach(cluster.assets) { asset in
                        duplicateMemberTile(asset: asset, cluster: cluster)
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(selected ? OmniTheme.burgundy.opacity(0.24) : OmniTheme.bgDeep.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected ? OmniTheme.highlight : OmniTheme.borderSubtle, lineWidth: selected ? 1.5 : 0.9))
        .onTapGesture {
            vaultStore.vaultOverviewSelection = .duplicateCluster(clusterKey: cluster.id)
        }
    }

    private func duplicateMemberTile(asset: VaultAsset, cluster: VaultDuplicateCluster) -> some View {
        let isBest = asset.id == cluster.recommendedKeepAssetId
        let isProtected = cluster.protectedAssetIds.contains(asset.id)

        return VStack(alignment: .leading, spacing: 6) {
            ComicPageThumbnailView(
                cacheKey: asset.id,
                fileURL: asset.fileURL,
                maxPixelSize: 320,
                cornerRadius: 8
            )
            .frame(width: 112, height: 168)
            .overlay(alignment: .topLeading) {
                if isBest {
                    Text("KEEP ★")
                        .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                        .foregroundColor(.black)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(OmniTheme.statusWarning))
                        .padding(5)
                }
            }
            .overlay(alignment: .topTrailing) {
                if isProtected {
                    HStack(spacing: 2) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 7.5, weight: .bold))
                        Text("STORY")
                            .font(.system(size: 8, weight: .heavy, design: .monospaced))
                    }
                    .foregroundColor(.black)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(OmniTheme.statusSuccess))
                    .padding(5)
                }
            }
            .onTapGesture(count: 2) {
                vaultStore.quickLookAsset = asset
            }

            Text(asset.filename)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(OmniTheme.textPrimary)
                .lineLimit(1)

            Text("\(asset.width)×\(asset.height) · \(asset.fileSizeText)")
                .font(.system(size: 9.5, design: .monospaced))
                .foregroundColor(OmniTheme.textSecondary)
                .lineLimit(1)

            HStack(spacing: 6) {
                Text("\(asset.tags.count) tags")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
                Spacer()
                Button {
                    vaultStore.quickLookAsset = asset
                } label: {
                    Image(systemName: "eye")
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textSecondary)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help("Quick Look")

                if isProtected {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10.5))
                        .foregroundColor(OmniTheme.statusSuccess.opacity(0.7))
                        .help("Protected: placed in Story")
                } else {
                    Button {
                        vaultStore.trashConfirmAsset = asset
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 11))
                            .foregroundColor(OmniTheme.highlight)
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .help("Move this duplicate to Trash")
                }
            }
        }
        .padding(8)
        .frame(width: 128)
        .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.bgCard.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(isBest ? OmniTheme.statusWarning.opacity(0.65) : OmniTheme.borderSubtle, lineWidth: isBest ? 1.2 : 0.8))
    }

    private var emptyClustersState: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 32))
                .foregroundColor(OmniTheme.statusSuccess)
            Text("No Near-Duplicate Clusters Detected")
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(OmniTheme.textPrimary)
            Text("At \(vaultStore.vaultDuplicateSensitivity.label) perceptual sensitivity, your Vault contains zero near-identical image clusters.")
                .font(.system(size: 12))
                .foregroundColor(OmniTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }
}

// MARK: - 4. Tags & Taxonomy Section

public struct VaultOverviewTagsTaxonomySectionView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    let analytics: VaultComprehensiveAnalytics
    let onRequestCleanAllUnused: () -> Void

    public init(
        vaultStore: VaultStore,
        navState: NavigationState,
        analytics: VaultComprehensiveAnalytics,
        onRequestCleanAllUnused: @escaping () -> Void
    ) {
        self.vaultStore = vaultStore
        self.navState = navState
        self.analytics = analytics
        self.onRequestCleanAllUnused = onRequestCleanAllUnused
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                underTaggedBanner
                categoryCoverageCard
                if !analytics.tagMergeCandidates.isEmpty {
                    mergeCandidatesCard
                }
                topTagsCard
                unusedCustomTagsCard
            }
            .padding(16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var underTaggedBanner: some View {
        let count = analytics.underTaggedAssetIds.count
        let cutoff = vaultStore.vaultAuditThresholds.minTagsPerAsset
        let underSet = Set(analytics.underTaggedAssetIds)

        return HStack(spacing: 12) {
            Image(systemName: count == 0 ? "checkmark.seal.fill" : "tag.slash.fill")
                .font(.system(size: 18))
                .foregroundColor(count == 0 ? OmniTheme.statusSuccess : OmniTheme.statusWarning)

            VStack(alignment: .leading, spacing: 2) {
                Text(count == 0 ? "All Assets Well-Tagged (≥ \(cutoff) Tags)" : "\(count) Under-Tagged Asset(s) with < \(cutoff) Tags")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(OmniTheme.textPrimary)
                Text("Rich multi-category tagging improves Story Doctor motif tracking and AI drawer search.")
                    .font(.system(size: 10.5))
                    .foregroundColor(OmniTheme.textSecondary)
            }

            Spacer()

            if count > 0 {
                Button {
                    let targets = vaultStore.assets.filter { underSet.contains($0.id) }
                    vaultStore.prepareAutoTagProposals(for: targets)
                } label: {
                    HStack(spacing: 5) {
                        OmniIcon(.sparkle, size: 11, color: .white)
                        Text("Batch Auto-Tag")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                vaultFilterQuickButton(tint: OmniTheme.statusWarning) {
                    vaultStore.openVaultAssetsFiltered(navState: navState, quickIssue: .underTagged)
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(OmniTheme.bgDeep.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }

    private var categoryCoverageCard: some View {
        vaultCardContainer {
            vaultSectionTitle("\(TagTaxonomy.categories.count)-CATEGORY TAXONOMY COVERAGE", subtitle: "Click a category to inspect top tags and missing assets")

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(analytics.categoryCoverage) { cov in
                    let selected = vaultStore.vaultOverviewSelection == .tagCategory(categoryId: cov.category.id)
                    let pctColor: Color = cov.coveragePercent >= 60
                        ? OmniTheme.statusSuccess
                        : (cov.coveragePercent >= 25 ? OmniTheme.statusWarning : OmniTheme.textMuted)

                    Button {
                        vaultStore.vaultOverviewSelection = .tagCategory(categoryId: cov.category.id)
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                Text(cov.category.displayName)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(1)
                                Spacer()
                                Text(String(format: "%.0f%%", cov.coveragePercent))
                                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(pctColor)
                            }

                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(OmniTheme.bgDeep.opacity(0.8))
                                    Capsule()
                                        .fill(pctColor)
                                        .frame(width: max(cov.coveredAssetCount > 0 ? 4 : 0, geo.size.width * CGFloat(cov.coveragePercent / 100.0)))
                                }
                            }
                            .frame(height: 6)

                            HStack(spacing: 6) {
                                Text("\(cov.coveredAssetCount)/\(analytics.totalAssets) assets · \(cov.usedTagCount)/\(cov.totalKnownTagCount) tags used")
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundColor(OmniTheme.textMuted)
                                Spacer()
                            }

                            if !cov.topTags.isEmpty {
                                HStack(spacing: 4) {
                                    ForEach(cov.topTags.prefix(3)) { item in
                                        Text("#\(item.name) \(item.count)")
                                            .font(.system(size: 9, weight: .medium))
                                            .foregroundColor(OmniTheme.textSecondary)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill(OmniTheme.bgDeep.opacity(0.7)))
                                            .lineLimit(1)
                                    }
                                }
                            }
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 10).fill(selected ? OmniTheme.burgundy.opacity(0.32) : OmniTheme.bgCard.opacity(0.45)))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(selected ? OmniTheme.highlight : OmniTheme.borderSubtle, lineWidth: selected ? 1.4 : 0.8))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }
        }
    }

    private var mergeCandidatesCard: some View {
        vaultCardContainer {
            vaultSectionTitle("NEAR-DUPLICATE CUSTOM TAG MERGES", subtitle: "Canonical tags are protected; merging transfers all assets cleanly")

            VStack(spacing: 8) {
                ForEach(analytics.tagMergeCandidates) { candidate in
                    let selected = vaultStore.vaultOverviewSelection == .tagMergeCandidate(
                        sourceTag: candidate.sourceTag,
                        targetTag: candidate.targetTag
                    )

                    HStack(spacing: 10) {
                        Button {
                            vaultStore.vaultOverviewSelection = .tagMergeCandidate(
                                sourceTag: candidate.sourceTag,
                                targetTag: candidate.targetTag
                            )
                        } label: {
                            HStack(spacing: 8) {
                                Text("#\(candidate.sourceTag)")
                                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                    .foregroundColor(OmniTheme.statusWarning)
                                Text("(\(candidate.sourceCount))")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(OmniTheme.textMuted)

                                Image(systemName: "arrow.right")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(OmniTheme.highlight)

                                Text("#\(candidate.targetTag)")
                                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(OmniTheme.statusSuccess)
                                Text("(\(candidate.targetCount))")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(OmniTheme.textMuted)

                                if candidate.targetIsCanonical {
                                    Text("CANONICAL")
                                        .font(.system(size: 8, weight: .heavy, design: .monospaced))
                                        .foregroundColor(.black)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1.5)
                                        .background(Capsule().fill(OmniTheme.statusSuccess))
                                }

                                Text(candidate.reason)
                                    .font(.system(size: 9.5))
                                    .foregroundColor(OmniTheme.textMuted)

                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()

                        Button {
                            vaultStore.mergeTag(source: candidate.sourceTag, into: candidate.targetTag)
                        } label: {
                            Text("Merge →")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 9).fill(selected ? OmniTheme.burgundy.opacity(0.32) : OmniTheme.bgCard.opacity(0.45)))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(selected ? OmniTheme.highlight : OmniTheme.borderSubtle, lineWidth: selected ? 1.4 : 0.8))
                }
            }
        }
    }

    private var topTagsCard: some View {
        vaultCardContainer {
            vaultSectionTitle("MOST USED TAGS (\(min(24, analytics.topTags.count)))", subtitle: "Click a tag to inspect in Inspector or filter Assets")

            if analytics.topTags.isEmpty {
                Text("No tags assigned to Vault images yet.")
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textMuted)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 155, maximum: 220), spacing: 8)], spacing: 8) {
                    ForEach(analytics.topTags.prefix(24)) { row in
                        let selected = vaultStore.vaultOverviewSelection == .tagDetail(tagName: row.name)

                        HStack(spacing: 6) {
                            Button {
                                vaultStore.vaultOverviewSelection = .tagDetail(tagName: row.name)
                            } label: {
                                HStack(spacing: 5) {
                                    Text("#\(row.name)")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(OmniTheme.textPrimary)
                                        .lineLimit(1)
                                    Spacer(minLength: 2)
                                    Text("\(row.count)")
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .foregroundColor(OmniTheme.highlight)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()

                            Button {
                                vaultStore.openVaultAssetsFiltered(navState: navState, tagName: row.name)
                            } label: {
                                Image(systemName: "arrow.up.right.square")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(OmniTheme.textSecondary)
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                            .help("Filter Vault Assets by '#\(row.name)'")
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8).fill(selected ? OmniTheme.burgundy.opacity(0.4) : OmniTheme.bgCard.opacity(0.45)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(selected ? OmniTheme.highlight : OmniTheme.borderSubtle, lineWidth: selected ? 1.3 : 0.8))
                    }
                }
            }
        }
    }

    private var unusedCustomTagsCard: some View {
        vaultCardContainer {
            HStack {
                Text("UNUSED CUSTOM TAGS (\(analytics.unusedCustomTags.count))")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(OmniTheme.textSecondary)
                Spacer()
                if !analytics.unusedCustomTags.isEmpty {
                    Button {
                        onRequestCleanAllUnused()
                    } label: {
                        Text("Clean All Unused (\(analytics.unusedCustomTags.count))")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(OmniTheme.statusWarning)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.statusWarning.opacity(0.14)))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }

            if analytics.unusedCustomTags.isEmpty {
                Text("No unused custom tags found. All custom tags are attached to at least one asset (canonical tags are preserved).")
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textMuted)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 155, maximum: 220), spacing: 8)], spacing: 8) {
                    ForEach(analytics.unusedCustomTags) { row in
                        HStack(spacing: 6) {
                            Text("#\(row.name)")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(OmniTheme.textSecondary)
                                .lineLimit(1)
                            Spacer()
                            Button {
                                vaultStore.deleteTag(row.name)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(OmniTheme.highlight)
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                            .help("Delete unused custom tag '#\(row.name)'")
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.45)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                    }
                }
            }
        }
    }
}

// MARK: - 5. Models & Specs Section

public struct VaultOverviewModelsSpecsSectionView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    let analytics: VaultComprehensiveAnalytics

    public init(
        vaultStore: VaultStore,
        navState: NavigationState,
        analytics: VaultComprehensiveAnalytics
    ) {
        self.vaultStore = vaultStore
        self.navState = navState
        self.analytics = analytics
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                modelsTableCard
                sourceToolsCard
                HStack(alignment: .top, spacing: 14) {
                    resolutionBucketsCard
                    fileFormatsCard
                }
                importTimelineCard
            }
            .padding(16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var modelsTableCard: some View {
        vaultCardContainer {
            vaultSectionTitle("AI MODELS & STORY HIT RATE", subtitle: "Shows which model renders get selected into comic chapters")

            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Text("MODEL / CHECKPOINT").frame(maxWidth: .infinity, alignment: .leading)
                    Text("RENDERS").frame(width: 66, alignment: .center)
                    Text("IN STORY").frame(width: 68, alignment: .center)
                    Text("HIT RATE").frame(width: 120, alignment: .leading)
                    Text("AVG MP").frame(width: 64, alignment: .center)
                    Text("STORAGE").frame(width: 76, alignment: .trailing)
                    Text("FILTER").frame(width: 72, alignment: .trailing)
                }
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(OmniTheme.bgDeep.opacity(0.75))

                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

                ForEach(Array(analytics.modelStats.enumerated()), id: \.element.id) { idx, row in
                    let filterKey = row.isUnknown ? "__unknown__" : row.modelName
                    let selected = vaultStore.vaultOverviewSelection == .modelGroup(modelName: filterKey)
                    let hitTint: Color = row.hitRatePercent >= 40
                        ? OmniTheme.statusSuccess
                        : (row.hitRatePercent > 0 ? OmniTheme.statusWarning : OmniTheme.textMuted)

                    HStack(spacing: 8) {
                        Button {
                            vaultStore.vaultOverviewSelection = .modelGroup(modelName: filterKey)
                        } label: {
                            Text(row.modelName)
                                .font(.system(size: 11.5, weight: row.isUnknown ? .regular : .semibold))
                                .foregroundColor(row.isUnknown ? OmniTheme.textMuted : OmniTheme.textPrimary)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()

                        Text("\(row.totalCount)")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundColor(OmniTheme.textPrimary)
                            .frame(width: 66, alignment: .center)

                        Text("\(row.inStoryCount)")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(row.inStoryCount > 0 ? OmniTheme.statusSuccess : OmniTheme.textMuted)
                            .frame(width: 68, alignment: .center)

                        HStack(spacing: 6) {
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(OmniTheme.bgDeep.opacity(0.85))
                                    Capsule()
                                        .fill(hitTint)
                                        .frame(width: max(row.inStoryCount > 0 ? 4 : 0, geo.size.width * CGFloat(min(100, row.hitRatePercent) / 100.0)))
                                }
                            }
                            .frame(height: 6)

                            Text(String(format: "%.0f%%", row.hitRatePercent))
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(hitTint)
                                .frame(width: 34, alignment: .trailing)
                        }
                        .frame(width: 120)

                        Text(row.avgMegapixels > 0 ? String(format: "%.1f", row.avgMegapixels) : "—")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(OmniTheme.textSecondary)
                            .frame(width: 64, alignment: .center)

                        Text(formatVaultBytes(row.totalBytes))
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(OmniTheme.textSecondary)
                            .frame(width: 76, alignment: .trailing)

                        HStack {
                            Spacer()
                            vaultFilterQuickButton {
                                vaultStore.openVaultAssetsFiltered(navState: navState, modelName: filterKey)
                            }
                        }
                        .frame(width: 72)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(selected ? OmniTheme.burgundy.opacity(0.28) : (idx.isMultiple(of: 2) ? OmniTheme.bgCard.opacity(0.32) : OmniTheme.bgDeep.opacity(0.24)))

                    if idx < analytics.modelStats.count - 1 {
                        Rectangle().fill(OmniTheme.borderSubtle.opacity(0.45)).frame(height: 1)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
        }
    }

    private var sourceToolsCard: some View {
        vaultCardContainer {
            vaultSectionTitle("GENERATION PIPELINES (SOURCE TOOL)")

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220, maximum: 320), spacing: 10)], spacing: 10) {
                ForEach(analytics.sourceToolStats) { row in
                    let selected = vaultStore.vaultOverviewSelection == .sourceToolGroup(sourceTool: row.sourceTool)

                    HStack(spacing: 10) {
                        Button {
                            vaultStore.vaultOverviewSelection = .sourceToolGroup(sourceTool: row.sourceTool)
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(row.sourceTool)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                Text(String(format: "%d renders · %d in Story (%.0f%%) · %@", row.totalCount, row.inStoryCount, row.hitRatePercent, formatVaultBytes(row.totalBytes)))
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(OmniTheme.textSecondary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()

                        vaultFilterQuickButton {
                            vaultStore.openVaultAssetsFiltered(navState: navState, sourceTool: row.sourceTool)
                        }
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 9).fill(selected ? OmniTheme.burgundy.opacity(0.32) : OmniTheme.bgCard.opacity(0.45)))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(selected ? OmniTheme.highlight : OmniTheme.borderSubtle, lineWidth: selected ? 1.4 : 0.8))
                }
            }
        }
    }

    private var resolutionBucketsCard: some View {
        vaultCardContainer {
            vaultSectionTitle("RESOLUTION TIERS", subtitle: "Smallest pixel edge")

            VStack(spacing: 8) {
                ForEach(Array(analytics.resolutionBuckets.enumerated()), id: \.element.id) { idx, bucket in
                    let tint: Color = idx == 0 ? OmniTheme.statusWarning : (idx >= 2 ? OmniTheme.statusSuccess : OmniTheme.highlight)
                    Button {
                        if !bucket.assetIds.isEmpty {
                            vaultStore.openVaultAssetsFiltered(navState: navState, assetIds: Set(bucket.assetIds))
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(bucket.label)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                Spacer()
                                Text(String(format: "%d (%.0f%%) · %@", bucket.count, bucket.percent, formatVaultBytes(bucket.totalBytes)))
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(OmniTheme.textSecondary)
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(OmniTheme.bgDeep.opacity(0.85))
                                    Capsule()
                                        .fill(tint)
                                        .frame(width: max(bucket.count > 0 ? 4 : 0, geo.size.width * CGFloat(bucket.percent / 100.0)))
                                }
                            }
                            .frame(height: 6)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(bucket.count == 0)
                    .pointingHandCursor()
                }
            }
        }
    }

    private var fileFormatsCard: some View {
        vaultCardContainer {
            vaultSectionTitle("FILE FORMATS & STORAGE", subtitle: "Click format to filter Assets")

            VStack(spacing: 8) {
                ForEach(analytics.formatStats) { row in
                    Button {
                        vaultStore.openVaultAssetsFiltered(navState: navState, assetIds: Set(row.assetIds))
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(row.formatLabel)
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(OmniTheme.highlight)
                                Spacer()
                                Text(String(format: "%d (%.0f%%) · %@ (avg %@/img)", row.count, row.percent, formatVaultBytes(row.totalBytes), formatVaultBytes(row.avgBytes)))
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(OmniTheme.textSecondary)
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(OmniTheme.bgDeep.opacity(0.85))
                                    Capsule()
                                        .fill(OmniTheme.burgundy.opacity(0.9))
                                        .frame(width: max(row.count > 0 ? 4 : 0, geo.size.width * CGFloat(row.percent / 100.0)))
                                }
                            }
                            .frame(height: 6)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }
        }
    }

    private var importTimelineCard: some View {
        vaultCardContainer {
            vaultSectionTitle("IMPORT ACTIVITY TIMELINE", subtitle: "Last \(analytics.importTimeline.count) period(s) · Green = Placed in Story")

            if analytics.importTimeline.isEmpty {
                Text("No timestamped import history available.")
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textMuted)
            } else {
                let peak = max(1, analytics.importTimeline.map(\.totalCount).max() ?? 1)
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(analytics.importTimeline) { bucket in
                        let totalH = max(6.0, CGFloat(bucket.totalCount) / CGFloat(peak) * 76.0)
                        let storyH = bucket.inStoryCount > 0
                            ? max(4.0, CGFloat(bucket.inStoryCount) / CGFloat(peak) * 76.0)
                            : 0.0

                        VStack(spacing: 4) {
                            Text("\(bucket.totalCount)")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textSecondary)

                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(OmniTheme.burgundy.opacity(0.75))
                                    .frame(width: 24, height: totalH)
                                if storyH > 0 {
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(OmniTheme.statusSuccess)
                                        .frame(width: 24, height: min(totalH, storyH))
                                }
                            }
                            .frame(height: 80, alignment: .bottom)

                            Text(bucket.label)
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.top, 4)
            }
        }
    }
}
