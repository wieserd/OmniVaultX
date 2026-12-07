import SwiftUI

public struct WorkspaceCanvasView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var vaultStore: VaultStore

    public init(navState: NavigationState, vaultStore: VaultStore) {
        self.navState = navState
        self.vaultStore = vaultStore
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Text((vaultStore.selectedProject?.name ?? "Crimson Nocturne").uppercased())
                    .foregroundColor(OmniTheme.textSecondary)
                Text("/")
                    .foregroundColor(OmniTheme.textMuted.opacity(0.6))
                Text(navState.activeMode.title.uppercased())
                    .foregroundColor(OmniTheme.textSecondary)
                Text("/")
                    .foregroundColor(OmniTheme.textMuted.opacity(0.6))
                Text(navState.activeSubTab.title.uppercased())
                    .foregroundColor(OmniTheme.highlight)

                Spacer()

                Text("MEILENSTEIN 2")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.highlight)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(OmniTheme.burgundy.opacity(0.45)))
            }
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .tracking(1.4)
            .padding(.horizontal, 22)
            .padding(.top, 18)

            Spacer()

            VStack(spacing: 22) {
                VStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(OmniTheme.burgundy.opacity(0.45))
                            .frame(width: 60, height: 60)
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 1.0)
                            )

                        OmniIcon(navState.activeSubTab.icon, size: 26, color: OmniTheme.highlight, hasGlow: true)
                    }

                    Text(navState.activeSubTab.title)
                        .font(.system(size: 22, weight: .semibold, design: .rounded))
                        .foregroundColor(OmniTheme.textPrimary)

                    Text(navState.activeSubTab.subtitle)
                        .font(.system(size: 13, weight: .regular))
                        .foregroundColor(OmniTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 480)
                }

                wireframePreview(for: navState.activeSubTab.layoutHint)
                    .opacity(0.35)
                    .frame(maxWidth: 440)
            }
            .padding(.horizontal, 32)

            Spacer()
        }
        .id("\(navState.activeMode.rawValue)-\(navState.activeSubTab.id)")
        .transition(.opacity)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
    }

    @ViewBuilder
    private func wireframePreview(for hint: LayoutHint) -> some View {
        switch hint {
        case .storyOverview, .storyTemplates, .storyChapters, .storyBoard:
            VStack(alignment: .leading, spacing: 8) {
                wireframeBlock(height: 24, radius: 8)
                wireframeBlock(height: 22, radius: 7)
                    .padding(.leading, 24)
                wireframeBlock(height: 22, radius: 7)
                    .padding(.leading, 24)
                wireframeBlock(height: 24, radius: 8)
            }

        case .storyScript:
            VStack(alignment: .leading, spacing: 8) {
                wireframeBlock(height: 16, radius: 4)
                    .frame(width: 160)
                wireframeBlock(height: 12, radius: 4)
                wireframeBlock(height: 12, radius: 4)
                wireframeBlock(height: 44, radius: 10)
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(OmniTheme.borderSubtle, lineWidth: 1.0)
            )
            .frame(maxWidth: 340)

        case .storyPrompts:
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    wireframeBlock(height: 56, radius: 10)
                    wireframeBlock(height: 56, radius: 10)
                }
                HStack(spacing: 10) {
                    wireframeBlock(height: 56, radius: 10)
                    wireframeBlock(height: 56, radius: 10)
                }
            }

        case .publishCover:
            HStack(spacing: 6) {
                wireframeBlock(height: 120, radius: 8)
                    .frame(width: 82)
                wireframeBlock(height: 120, radius: 4)
                    .frame(width: 18)
                wireframeBlock(height: 120, radius: 8)
                    .frame(width: 82)
            }

        default:
            HStack(spacing: 12) {
                wireframeBlock(height: 104, radius: 12)
                    .frame(width: 120)
                VStack(spacing: 8) {
                    wireframeBlock(height: 28, radius: 8)
                    wireframeBlock(height: 28, radius: 8)
                    wireframeBlock(height: 32, radius: 8)
                }
            }
        }
    }

    private func wireframeBlock(height: CGFloat, radius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(OmniTheme.bgDeep.opacity(0.6))
            .frame(height: height)
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(OmniTheme.borderSubtle, lineWidth: 1.0)
            )
    }
}
