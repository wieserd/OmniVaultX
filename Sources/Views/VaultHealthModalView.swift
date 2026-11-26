import SwiftUI

public struct VaultHealthModalView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState

    public init(vaultStore: VaultStore, navState: NavigationState) {
        self.vaultStore = vaultStore
        self.navState = navState
    }

    public var body: some View {
        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea()
                .onTapGesture {
                    vaultStore.isVaultHealthModalOpen = false
                }

            VStack(spacing: 0) {
                headerBar
                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if let report = vaultStore.vaultHealthReport {
                            quickFilterRow(report: report)
                            metadataIntegritySection(report: report)
                            missingFilesSection(report: report)
                        } else {
                            HStack(spacing: 10) {
                                ProgressView().controlSize(.small).tint(OmniTheme.highlight)
                                Text("Scanning Vault files and embedded metadata…")
                                    .font(.system(size: 12.5))
                                    .foregroundColor(OmniTheme.textSecondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 48)
                        }
                    }
                    .padding(18)
                }

                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
                footerBar
            }
            .frame(maxWidth: 760, maxHeight: 600)
            .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.94)
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 1.0))
            .padding(28)
        }
    }

    private var headerBar: some View {
        HStack(spacing: 10) {
            OmniIcon(.shield, size: 15, color: OmniTheme.highlight, hasGlow: true)

            VStack(alignment: .leading, spacing: 2) {
                Text("VAULT HEALTH & INTEGRITY CHECK")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1.4)
                    .foregroundColor(OmniTheme.textPrimary)

                Text(vaultStore.isScanningVaultHealth ? "Scanning Managed Vault…" : "Audit missing files, embedded PNG/JPEG metadata, and untagged assets.")
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textSecondary)
            }

            Spacer()

            Button {
                vaultStore.runVaultHealthScan()
            } label: {
                HStack(spacing: 5) {
                    OmniIcon(.refresh, size: 11, color: OmniTheme.highlight)
                    Text("Re-Scan")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
            }
            .buttonStyle(.plain)
            .disabled(vaultStore.isScanningVaultHealth)
            .pointingHandCursor()
        }
        .padding(16)
    }

    private func quickFilterRow(report: VaultHealthReport) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("COVERAGE & QUICK FILTERS (CLICK TO FILTER VAULT)")
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .tracking(1.1)
                .foregroundColor(OmniTheme.textMuted)

            HStack(spacing: 10) {
                quickStatTile(label: "UNTAGGED", count: report.untaggedAssets.count, tint: .orange) {
                    vaultStore.clearVaultFilters()
                    vaultStore.filterQuickIssue = .untagged
                    vaultStore.isVaultHealthModalOpen = false
                    navState.openSubTab("vault.assets", in: .vault)
                }

                quickStatTile(label: "NO CHARACTER", count: report.noCharacterAssets.count, tint: OmniTheme.highlight) {
                    vaultStore.clearVaultFilters()
                    vaultStore.filterCharacterId = "__none__"
                    vaultStore.isVaultHealthModalOpen = false
                    navState.openSubTab("vault.assets", in: .vault)
                }

                quickStatTile(label: "NO AI PROMPT", count: report.noPromptAssets.count, tint: OmniTheme.textSecondary) {
                    vaultStore.clearVaultFilters()
                    vaultStore.filterQuickIssue = .noPrompt
                    vaultStore.isVaultHealthModalOpen = false
                    navState.openSubTab("vault.assets", in: .vault)
                }
            }
        }
    }

    private func quickStatTile(label: String, count: Int, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(count)")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(count > 0 ? tint : OmniTheme.statusSuccess)
                    Text("Filter →")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(OmniTheme.textSecondary)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 11).fill(OmniTheme.bgDeep.opacity(0.6)))
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    private func metadataIntegritySection(report: VaultHealthReport) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("EMBEDDED METADATA INTEGRITY (PNG iTXt / JPEG IPTC)")
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .tracking(1.1)
                .foregroundColor(OmniTheme.textMuted)

            let outCount = report.metadataOutOfSyncAssets.count
            HStack(spacing: 12) {
                Image(systemName: outCount == 0 ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 18))
                    .foregroundColor(outCount == 0 ? OmniTheme.statusSuccess : OmniTheme.statusWarning)

                VStack(alignment: .leading, spacing: 2) {
                    Text(outCount == 0
                         ? "All Vault files have synced embedded metadata"
                         : "\(outCount) Vault file(s) have missing or out-of-sync embedded metadata")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)

                    Text(outCount == 0
                         ? "OmniVault IDs, characters, tags, and prompts match disk files."
                         : "Re-embed lossless PNG iTXt / JPEG IPTC payloads so every file stays portable across machines.")
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textSecondary)
                }

                Spacer()

                if outCount > 0 {
                    Button {
                        vaultStore.reembedAllOutOfSyncMetadata()
                    } label: {
                        HStack(spacing: 6) {
                            if vaultStore.isRepairingMetadata {
                                ProgressView().controlSize(.small).tint(.white)
                            }
                            Text(vaultStore.isRepairingMetadata ? "Repairing…" : "Re-Embed All (\(outCount))")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                    }
                    .buttonStyle(.plain)
                    .disabled(vaultStore.isRepairingMetadata)
                    .pointingHandCursor()
                }
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 11).fill(OmniTheme.bgDeep.opacity(0.6)))
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(outCount == 0 ? OmniTheme.statusSuccess.opacity(0.35) : OmniTheme.statusWarning.opacity(0.45), lineWidth: 0.9))
        }
    }

    private func missingFilesSection(report: VaultHealthReport) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("MISSING FILES ON DISK (\(report.missingFileAssets.count))")
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .tracking(1.1)
                .foregroundColor(OmniTheme.textMuted)

            if report.missingFileAssets.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundColor(OmniTheme.statusSuccess)
                    Text("Zero missing files — all \(report.totalAssets) database records exist on disk.")
                        .font(.system(size: 12))
                        .foregroundColor(OmniTheme.textSecondary)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 11).fill(OmniTheme.bgDeep.opacity(0.5)))
            } else {
                VStack(spacing: 8) {
                    ForEach(report.missingFileAssets) { asset in
                        missingAssetRow(asset)
                    }
                }
            }
        }
    }

    private func missingAssetRow(_ asset: VaultAsset) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(asset.filename)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(OmniTheme.textPrimary)
                    .lineLimit(1)
                Text(asset.filePath)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()

            Button("Relocate…") {
                vaultStore.relocateMissingAsset(asset)
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.burgundy.opacity(0.85)))
            .pointingHandCursor()

            Button("Remove Record") {
                vaultStore.removeMissingAssetRecord(asset)
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .medium))
            .foregroundColor(OmniTheme.highlight)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.65)))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
            .pointingHandCursor()
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.bgDeep.opacity(0.6)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(OmniTheme.statusWarning.opacity(0.4), lineWidth: 0.8))
    }

    private var footerBar: some View {
        HStack {
            Text("Total assets: \(vaultStore.assets.count)")
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
            Spacer()
            Button("Close") {
                vaultStore.isVaultHealthModalOpen = false
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
            .pointingHandCursor()
        }
        .padding(16)
    }
}
