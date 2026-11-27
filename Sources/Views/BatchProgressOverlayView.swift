import SwiftUI

public struct BatchProgressOverlayView: View {
    @ObservedObject var vaultStore: VaultStore
    let state: BatchProgressState

    public init(vaultStore: VaultStore, state: BatchProgressState) {
        self.vaultStore = vaultStore
        self.state = state
    }

    public var body: some View {
        ZStack {
            Color.black.opacity(0.58)
                .ignoresSafeArea()
                .contentShape(Rectangle())

            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(OmniTheme.burgundy.opacity(0.6))
                            .frame(width: 40, height: 40)
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .stroke(OmniTheme.highlight.opacity(0.6), lineWidth: 1.0)
                            )
                        OmniIcon(state.kind.icon, size: 17, color: OmniTheme.highlight, hasGlow: true)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(state.title.uppercased())
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .tracking(1.3)
                            .foregroundColor(OmniTheme.textPrimary)

                        Text(state.phaseText)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(OmniTheme.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }

                    Spacer()

                    Text(state.totalCount > 0 ? "\(state.percentInt)%" : "SCAN")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(OmniTheme.highlight)
                        .monospacedDigit()
                }

                // Progress bar
                if state.totalCount > 0 {
                    VStack(alignment: .leading, spacing: 7) {
                        OmniProgressBar(progress: state.fraction, height: 8, cornerRadius: 4)

                        HStack(spacing: 10) {
                            Text(state.currentFilename.isEmpty ? "Preparing…" : state.currentFilename)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(OmniTheme.textPrimary)
                                .lineLimit(1)
                                .truncationMode(.middle)

                            Spacer()

                            Text("\(state.processedCount) / \(state.totalCount)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textSecondary)
                                .monospacedDigit()

                            if let eta = state.etaText() {
                                Text("· \(eta)")
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .foregroundColor(OmniTheme.accentTeal)
                            }
                        }
                    }
                } else {
                    HStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                            .tint(OmniTheme.highlight)
                        Text("Discovering PNG / JPG / WebP images across selected folders…")
                            .font(.system(size: 11.5))
                            .foregroundColor(OmniTheme.textSecondary)
                    }
                    .padding(.vertical, 6)
                }

                if !state.statPills.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(state.statPills) { stat in
                            let color = colorForTone(stat.tone)
                            HStack(spacing: 5) {
                                Text(stat.label.uppercased())
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundColor(OmniTheme.textMuted)
                                Text(stat.value)
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(color)
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.68)))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(color.opacity(0.32), lineWidth: 0.8))
                        }
                        Spacer()
                    }
                }

                Rectangle()
                    .fill(OmniTheme.borderSubtle)
                    .frame(height: 1)

                HStack {
                    Text(state.isCancelling
                         ? "Finishing in-flight work cleanly — already processed items are kept."
                         : "Cancel stops safely and keeps all already-processed images.")
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textMuted)
                        .lineLimit(2)

                    Spacer()

                    Button {
                        vaultStore.cancelActiveBatchOperation()
                    } label: {
                        Text(state.isCancelling ? "Cancelling…" : "Cancel")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(state.isCancelling ? OmniTheme.bgCard : OmniTheme.burgundy.opacity(0.85))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(state.isCancelling ? OmniTheme.borderSubtle : OmniTheme.highlight.opacity(0.6), lineWidth: 0.9)
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(state.isCancelling)
                    .opacity(state.isCancelling ? 0.6 : 1.0)
                    .pointingHandCursor()
                }
            }
            .padding(20)
            .frame(width: 520)
            .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.92)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 1.1)
            )
            .shadow(color: Color.black.opacity(0.65), radius: 28, y: 12)
        }
    }

    private func colorForTone(_ tone: BatchProgressStatTone) -> Color {
        switch tone {
        case .neutral: return OmniTheme.textPrimary
        case .success: return OmniTheme.statusSuccess
        case .warning: return OmniTheme.statusWarning
        case .accent: return OmniTheme.accentTeal
        }
    }
}
