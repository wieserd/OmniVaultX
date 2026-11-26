import SwiftUI

public struct VaultOverviewView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState

    @State private var showThresholdPopover: Bool = false
    @State private var showCleanUnusedTagsAlert: Bool = false

    public init(vaultStore: VaultStore, navState: NavigationState) {
        self.vaultStore = vaultStore
        self.navState = navState
    }

    public var body: some View {
        let analytics = vaultStore.vaultComprehensiveAnalytics

        VStack(spacing: 0) {
            headerBar(analytics: analytics)

            Rectangle()
                .fill(OmniTheme.borderSubtle)
                .frame(height: 1)

            if vaultStore.assets.isEmpty {
                emptyVaultState
            } else {
                switch vaultStore.vaultOverviewMode {
                case .statusHealth:
                    VaultOverviewStatusHealthSectionView(
                        vaultStore: vaultStore,
                        navState: navState,
                        analytics: analytics
                    )
                case .poolReserve:
                    VaultOverviewPoolReserveSectionView(
                        vaultStore: vaultStore,
                        navState: navState,
                        analytics: analytics
                    )
                case .duplicates:
                    VaultOverviewDuplicatesSectionView(
                        vaultStore: vaultStore,
                        navState: navState,
                        analytics: analytics
                    )
                case .tagsTaxonomy:
                    VaultOverviewTagsTaxonomySectionView(
                        vaultStore: vaultStore,
                        navState: navState,
                        analytics: analytics,
                        onRequestCleanAllUnused: {
                            showCleanUnusedTagsAlert = true
                        }
                    )
                case .modelsSpecs:
                    VaultOverviewModelsSpecsSectionView(
                        vaultStore: vaultStore,
                        navState: navState,
                        analytics: analytics
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            vaultStore.ensureInitialVaultHealthScanIfNeeded()
        }
        .onChange(of: vaultStore.selectedProjectId) { _, _ in
            vaultStore.ensureInitialVaultHealthScanIfNeeded()
        }
        .alert(
            "Delete All Unused Custom Tags?",
            isPresented: $showCleanUnusedTagsAlert
        ) {
            Button("Delete \(analytics.unusedCustomTags.count) Custom Tag(s)", role: .destructive) {
                vaultStore.deleteAllUnusedCustomTags()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes \(analytics.unusedCustomTags.count) custom tag(s) currently attached to 0 images. Built-in canonical taxonomy tags are never deleted.")
        }
    }

    // MARK: - Top Header Bar

    private func headerBar(analytics: VaultComprehensiveAnalytics) -> some View {
        HStack(spacing: 8) {
            OmniIcon(.storyboard, size: 14, color: OmniTheme.highlight, hasGlow: true)

            HStack(spacing: 2) {
                ForEach(VaultOverviewViewMode.allCases) { mode in
                    let active = vaultStore.vaultOverviewMode == mode
                    let titleText: String = {
                        switch mode {
                        case .duplicates:
                            return "Duplicates (\(analytics.activeDuplicateClusters.count))"
                        default:
                            return mode.label
                        }
                    }()

                    Button {
                        withAnimation(.smooth(duration: 0.16)) {
                            vaultStore.vaultOverviewMode = mode
                        }
                    } label: {
                        Text(titleText)
                            .font(.system(size: 10.5, weight: active ? .bold : .semibold))
                            .foregroundColor(active ? .white : OmniTheme.textSecondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(active ? OmniTheme.highlight.opacity(0.85) : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }
            .padding(2)
            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.75)))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))

            Spacer(minLength: 4)

            switch vaultStore.vaultOverviewMode {
            case .statusHealth:
                thresholdsButton

                Button {
                    vaultStore.runVaultHealthScan()
                } label: {
                    HStack(spacing: 5) {
                        if vaultStore.isScanningVaultHealth {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(OmniTheme.highlight)
                        } else {
                            OmniIcon(.refresh, size: 10.5, color: OmniTheme.highlight)
                        }
                        Text(vaultStore.isScanningVaultHealth ? "Scanning…" : "Re-Scan")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                }
                .buttonStyle(.plain)
                .disabled(vaultStore.isScanningVaultHealth || vaultStore.assets.isEmpty)
                .pointingHandCursor()
                .help("Re-scan disk files and embedded PNG/JPEG metadata")

                reportButtons

            case .poolReserve:
                if analytics.lowReserveCharacterCount > 0 {
                    Text("\(analytics.lowReserveCharacterCount) LOW RESERVE")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.statusWarning)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(OmniTheme.statusWarning.opacity(0.14)))
                        .overlay(Capsule().stroke(OmniTheme.statusWarning.opacity(0.45), lineWidth: 0.8))
                }

                Menu {
                    ForEach(VaultReserveSortMode.allCases) { mode in
                        Button {
                            vaultStore.vaultReserveSortMode = mode
                        } label: {
                            HStack {
                                Text(mode.label)
                                if vaultStore.vaultReserveSortMode == mode {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(OmniTheme.highlight)
                        Text(vaultStore.vaultReserveSortMode.label)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8.5))
                            .foregroundColor(OmniTheme.textMuted)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .pointingHandCursor()

            case .duplicates:
                HStack(spacing: 2) {
                    ForEach(VaultDuplicateSensitivity.allCases) { sensitivity in
                        let selected = vaultStore.vaultDuplicateSensitivity == sensitivity
                        Button {
                            withAnimation(.smooth(duration: 0.15)) {
                                vaultStore.vaultDuplicateSensitivity = sensitivity
                            }
                        } label: {
                            Text(sensitivity.shortLabel)
                                .font(.system(size: 10.5, weight: selected ? .bold : .medium))
                                .foregroundColor(selected ? .white : OmniTheme.textSecondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4.5)
                                .background(RoundedRectangle(cornerRadius: 6).fill(selected ? OmniTheme.burgundy.opacity(0.8) : Color.clear))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .help("Perceptual similarity cutoff: \(sensitivity.label)")
                    }
                }
                .padding(2)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))

                if !analytics.dismissedDuplicateClusters.isEmpty || vaultStore.vaultDuplicatesShowDismissed {
                    Button {
                        vaultStore.vaultDuplicatesShowDismissed.toggle()
                    } label: {
                        Text("Dismissed (\(analytics.dismissedDuplicateClusters.count))")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(vaultStore.vaultDuplicatesShowDismissed ? .white : OmniTheme.textSecondary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(vaultStore.vaultDuplicatesShowDismissed ? OmniTheme.burgundy.opacity(0.7) : OmniTheme.bgDeep.opacity(0.6)))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }

            case .tagsTaxonomy:
                if !analytics.underTaggedAssetIds.isEmpty {
                    let underIds = Set(analytics.underTaggedAssetIds)
                    Button {
                        let targets = vaultStore.assets.filter { underIds.contains($0.id) }
                        vaultStore.prepareAutoTagProposals(for: targets)
                    } label: {
                        HStack(spacing: 4) {
                            OmniIcon(.sparkle, size: 10.5, color: .white)
                            Text("Auto-Tag Under-Tagged (\(analytics.underTaggedAssetIds.count))")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }

                if !analytics.unusedCustomTags.isEmpty {
                    Button {
                        showCleanUnusedTagsAlert = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "trash")
                                .font(.system(size: 10))
                                .foregroundColor(OmniTheme.statusWarning)
                            Text("Clean Unused (\(analytics.unusedCustomTags.count))")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(OmniTheme.statusWarning)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.statusWarning.opacity(0.12)))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.statusWarning.opacity(0.4), lineWidth: 0.9))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }

            case .modelsSpecs:
                reportButtons
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var thresholdsButton: some View {
        Button {
            showThresholdPopover.toggle()
        } label: {
            HStack(spacing: 4) {
                OmniIcon(.settings, size: 10.5, color: OmniTheme.highlight)
                Text("Thresholds")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(OmniTheme.textPrimary)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .popover(isPresented: $showThresholdPopover) {
            vaultThresholdsPopover
        }
    }

    private var vaultThresholdsPopover: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("VAULT OVERVIEW THRESHOLDS")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.1)
                    .foregroundColor(OmniTheme.highlight)
                Spacer()
                Button("Reset") {
                    vaultStore.resetVaultAuditThresholds()
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(OmniTheme.textSecondary)
                .pointingHandCursor()
            }

            Divider().overlay(OmniTheme.borderSubtle)

            thresholdStepperRow(
                label: "Minimum Print Side",
                valueText: "\(vaultStore.vaultAuditThresholds.minResolutionPx) px",
                value: $vaultStore.vaultAuditThresholds.minResolutionPx,
                range: 400...4000,
                step: 100
            )

            thresholdDoubleStepperRow(
                label: "2:3 Aspect Tolerance",
                valueText: String(format: "±%.0f%%", vaultStore.vaultAuditThresholds.aspectRatioTolerancePercent),
                value: $vaultStore.vaultAuditThresholds.aspectRatioTolerancePercent,
                range: 2...40,
                step: 2
            )

            thresholdStepperRow(
                label: "Under-Tagged Cutoff",
                valueText: "< \(vaultStore.vaultAuditThresholds.minTagsPerAsset) tags",
                value: $vaultStore.vaultAuditThresholds.minTagsPerAsset,
                range: 1...8,
                step: 1
            )

            thresholdStepperRow(
                label: "Low Character Reserve",
                valueText: "< \(vaultStore.vaultAuditThresholds.lowCharacterReserveCount) unused",
                value: $vaultStore.vaultAuditThresholds.lowCharacterReserveCount,
                range: 1...25,
                step: 1
            )
        }
        .padding(14)
        .frame(width: 280)
        .background(OmniTheme.bgDeep)
    }

    private func thresholdStepperRow(
        label: String,
        valueText: String,
        value: Binding<Int>,
        range: ClosedRange<Int>,
        step: Int
    ) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(OmniTheme.textPrimary)
                Text(valueText)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(OmniTheme.highlight)
            }
            Spacer()
            Stepper("", value: value, in: range, step: step)
                .labelsHidden()
        }
    }

    private func thresholdDoubleStepperRow(
        label: String,
        valueText: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double
    ) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(OmniTheme.textPrimary)
                Text(valueText)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(OmniTheme.highlight)
            }
            Spacer()
            Stepper("", value: value, in: range, step: step)
                .labelsHidden()
        }
    }

    private var reportButtons: some View {
        HStack(spacing: 6) {
            Button {
                vaultStore.copyVaultAuditReport()
            } label: {
                HStack(spacing: 4) {
                    OmniIcon(.copy, size: 10.5, color: OmniTheme.textPrimary)
                    Text("Copy Report")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()

            Button {
                vaultStore.exportVaultAuditReportMarkdown()
            } label: {
                HStack(spacing: 4) {
                    OmniIcon(.externalLink, size: 10.5, color: .white)
                    Text("Export .md…")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
        }
    }

    private var emptyVaultState: some View {
        VStack(spacing: 16) {
            Spacer()
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(OmniTheme.burgundy.opacity(0.45))
                    .frame(width: 64, height: 64)
                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 1.0))
                OmniIcon(.storyboard, size: 26, color: OmniTheme.highlight, hasGlow: true)
            }
            Text("No Assets in Vault Yet")
                .font(.system(size: 19, weight: .semibold, design: .rounded))
                .foregroundColor(OmniTheme.textPrimary)
            Text("Commit approved images from Triage first. Vault Overview will then audit print readiness, character reserve, duplicates, tag hygiene, and AI models.")
                .font(.system(size: 12.5))
                .foregroundColor(OmniTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 440)
            Button {
                withAnimation(.smooth(duration: 0.2)) {
                    navState.selectMode(.triage)
                }
            } label: {
                HStack(spacing: 6) {
                    OmniIcon(.inbox, size: 13, color: .white)
                    Text("Go to Triage")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.redGradient))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(OmniTheme.highlight.opacity(0.7), lineWidth: 1.0))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
