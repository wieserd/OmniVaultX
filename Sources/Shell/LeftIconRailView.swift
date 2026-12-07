import SwiftUI
import AppKit

public struct LeftIconRailView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var vaultStore: VaultStore
    let brandIcon: NSImage?

    @State private var hoveredMode: StudioMode? = nil
    @State private var isBrandHovered: Bool = false

    public init(navState: NavigationState, vaultStore: VaultStore, brandIcon: NSImage?) {
        self.navState = navState
        self.vaultStore = vaultStore
        self.brandIcon = brandIcon
    }

    public var body: some View {
        Group {
            if navState.isBlankWorkspace {
                VStack(spacing: 14) {
                    Spacer(minLength: 12)
                    blankWorkspaceSettingsButton
                }
            } else {
                VStack(spacing: 14) {
                    brandStandbyButton

                    RoundedRectangle(cornerRadius: 1)
                        .fill(OmniTheme.borderSubtle)
                        .frame(width: 28, height: 1)

                    VStack(spacing: 8) {
                        ForEach(StudioMode.primaryModes) { mode in
                            railModeButton(for: mode)
                        }
                    }

                    Spacer(minLength: 12)

                    RoundedRectangle(cornerRadius: 1)
                        .fill(OmniTheme.borderSubtle)
                        .frame(width: 28, height: 1)

                    railModeButton(for: .settings)
                }
            }
        }
        .padding(.vertical, 14)
        .frame(width: 68)
        .frame(maxHeight: .infinity)
        .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.64)
    }

    private var blankWorkspaceSettingsButton: some View {
        let isActive = navState.isWorkspaceSettingsOpen
        let isHovered = hoveredMode == .settings

        return Button {
            withAnimation(.smooth(duration: 0.22)) {
                navState.toggleBlankWorkspaceSettings()
            }
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        isActive
                            ? OmniTheme.burgundy.opacity(0.65)
                            : (isHovered ? OmniTheme.bgGlassHover.opacity(0.60) : Color.clear)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(
                                isActive
                                    ? OmniTheme.highlight.opacity(0.55)
                                    : (isHovered ? OmniTheme.borderSubtle : Color.clear),
                                lineWidth: 1.0
                            )
                    )

                OmniIcon(
                    .settings,
                    size: 18,
                    color: isActive ? OmniTheme.highlight : (isHovered ? OmniTheme.textPrimary : OmniTheme.textSecondary),
                    hasGlow: isActive
                )
            }
            .frame(width: 44, height: 44)
            .overlay(alignment: .leading) {
                if isActive {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(OmniTheme.highlight)
                        .frame(width: 3, height: 20)
                        .offset(x: -7)
                        .cyberGlow(color: OmniTheme.highlight, radius: 6, opacity: 0.8)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.smooth(duration: 0.15)) {
                hoveredMode = hovering ? .settings : (hoveredMode == .settings ? nil : hoveredMode)
            }
        }
        .pointingHandCursor()
        .help("Settings (⌘,)")
    }

    private var brandStandbyButton: some View {
        let isStandby = navState.isStandbyActive
        return Button {
            withAnimation(.smooth(duration: 0.25)) {
                navState.toggleStandby()
            }
        } label: {
            Group {
                if let icon = brandIcon {
                    Image(nsImage: icon)
                        .resizable()
                        .scaledToFit()
                } else {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(OmniTheme.redGradient)
                }
            }
            .frame(width: 40, height: 40)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(
                        isStandby ? OmniTheme.highlight : OmniTheme.highlight.opacity(isBrandHovered ? 0.90 : 0.65),
                        lineWidth: isStandby ? 1.8 : 1.2
                    )
            )
            .cyberGlow(
                color: OmniTheme.highlight,
                radius: isStandby ? 12 : (isBrandHovered ? 10 : 7),
                opacity: isStandby ? 0.72 : (isBrandHovered ? 0.58 : 0.40)
            )
            .scaleEffect(isBrandHovered ? 1.04 : 1.0)
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.smooth(duration: 0.16)) {
                isBrandHovered = hovering
            }
        }
        .pointingHandCursor()
        .help("Mascot Standby (⌘0)")
    }

    private func railModeButton(for mode: StudioMode) -> some View {
        let isActive = !navState.isStandbyActive && navState.activeMode == mode
        let isHovered = hoveredMode == mode
        let badgeCount: Int = {
            switch mode {
            case .triage: return vaultStore.triagePendingCount
            case .finish: return vaultStore.unfinishedStoryPlacementCount
            default: return 0
            }
        }()

        return Button {
            withAnimation(.smooth(duration: 0.22)) {
                navState.selectMode(mode, hasStoryChapters: !vaultStore.storyChapters.isEmpty)
            }
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        isActive
                            ? OmniTheme.burgundy.opacity(0.65)
                            : (isHovered ? OmniTheme.bgGlassHover.opacity(0.60) : Color.clear)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(
                                isActive
                                    ? OmniTheme.highlight.opacity(0.55)
                                    : (isHovered ? OmniTheme.borderSubtle : Color.clear),
                                lineWidth: 1.0
                            )
                    )

                OmniIcon(
                    mode.icon,
                    size: 18,
                    color: isActive ? OmniTheme.highlight : (isHovered ? OmniTheme.textPrimary : OmniTheme.textSecondary),
                    hasGlow: isActive
                )
            }
            .frame(width: 44, height: 44)
            .overlay(alignment: .topTrailing) {
                if badgeCount > 0 {
                    Text(badgeCount > 99 ? "99+" : "\(badgeCount)")
                        .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                        .foregroundColor(.white)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(OmniTheme.highlight))
                        .offset(x: 4, y: -3)
                }
            }
            .overlay(alignment: .leading) {
                if isActive {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(OmniTheme.highlight)
                        .frame(width: 3, height: 20)
                        .offset(x: -7)
                        .cyberGlow(color: OmniTheme.highlight, radius: 6, opacity: 0.8)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.smooth(duration: 0.15)) {
                hoveredMode = hovering ? mode : (hoveredMode == mode ? nil : hoveredMode)
            }
        }
        .pointingHandCursor()
        .help("\(mode.title) (\(mode.shortcutLabel))")
    }
}
