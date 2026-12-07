import SwiftUI

public struct TopHeaderStripView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var vaultStore: VaultStore
    public let w3Store: Workspace3Store?
    @Namespace private var tabNamespace

    @State private var hoveredTabId: String? = nil
    @State private var isProjectHovered: Bool = false
    @State private var isSearchHovered: Bool = false
    @State private var isRefreshBtnHovered: Bool = false
    @State private var isInspectorBtnHovered: Bool = false

    public init(navState: NavigationState, vaultStore: VaultStore, w3Store: Workspace3Store? = nil) {
        self.navState = navState
        self.vaultStore = vaultStore
        self.w3Store = w3Store
    }

    public var body: some View {
        HStack(spacing: 12) {
            leftZone

            Spacer(minLength: 8)

            centerSubTabsZone

            Spacer(minLength: 8)

            rightZone
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .frame(height: 52)
        .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.64)
    }

    // MARK: - Left Zone

    private var leftZone: some View {
        HStack(spacing: 12) {
            HStack(spacing: 5) {
                Text("OMNIVAULT")
                    .font(.system(size: 13, weight: .regular, design: .rounded))
                    .tracking(2.2)
                    .foregroundColor(OmniTheme.textPrimary)

                Text("X")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(OmniTheme.highlight)
                    .cyberGlow(color: OmniTheme.highlight, radius: 6, opacity: 0.55)

                if navState.isWorkspace3Enhanced {
                    Text("W3 LAB")
                        .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(OmniTheme.burgundy.opacity(0.9)))
                        .overlay(Capsule().stroke(OmniTheme.highlight.opacity(0.6), lineWidth: 0.7))
                        .padding(.leading, 4)
                }
            }
            .fixedSize()

            Rectangle()
                .fill(OmniTheme.borderSubtle)
                .frame(width: 1, height: 18)

            Button {
                withAnimation(.smooth(duration: 0.18)) {
                    navState.toggleProjectSwitcher()
                }
            } label: {
                HStack(spacing: 7) {
                    OmniIcon(.projects, size: 12, color: OmniTheme.highlight)

                    Text(vaultStore.selectedProject?.name ?? "Select Project")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(OmniTheme.textPrimary)
                        .lineLimit(1)

                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(OmniTheme.textSecondary)
                        .rotationEffect(.degrees(navState.isProjectSwitcherOpen ? 180 : 0))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(navState.isProjectSwitcherOpen || isProjectHovered ? OmniTheme.burgundy.opacity(0.45) : OmniTheme.bgDeep.opacity(0.45))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(
                            navState.isProjectSwitcherOpen || isProjectHovered ? OmniTheme.highlight.opacity(0.50) : OmniTheme.borderSubtle,
                            lineWidth: 1.0
                        )
                )
                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(.smooth(duration: 0.15)) {
                    isProjectHovered = hovering
                }
            }
            .pointingHandCursor()
            .help("Switch comic project")
        }
    }

    // MARK: - Center Zone

    private var centerSubTabsZone: some View {
        HStack(spacing: 4) {
            ForEach(navState.activeMode.subTabs) { tab in
                let isSelected = navState.activeSubTab.id == tab.id
                let isHovered = hoveredTabId == tab.id

                Button {
                    withAnimation(.smooth(duration: 0.2)) {
                        navState.selectSubTab(tab)
                    }
                } label: {
                    Text(tab.title)
                        .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                        .foregroundColor(isSelected ? OmniTheme.textPrimary : (isHovered ? OmniTheme.textPrimary : OmniTheme.textSecondary))
                        .lineLimit(1)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(OmniTheme.burgundy.opacity(0.85))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .stroke(OmniTheme.highlight.opacity(0.55), lineWidth: 1.0)
                                    )
                                    .matchedGeometryEffect(id: "activeSubTab", in: tabNamespace)
                            } else if isHovered {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(Color.white.opacity(0.06))
                            }
                        }
                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    withAnimation(.smooth(duration: 0.14)) {
                        hoveredTabId = hovering ? tab.id : (hoveredTabId == tab.id ? nil : hoveredTabId)
                    }
                }
                .pointingHandCursor()
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(OmniTheme.bgDeep.opacity(0.52))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(OmniTheme.borderSubtle, lineWidth: 1.0)
        )
    }

    // MARK: - Right Zone

    private var rightZone: some View {
        let supportsInspector = navState.activeMode.supportsInspector
        let inspectorActive = supportsInspector && navState.isInspectorVisible

        return HStack(spacing: 8) {
            if navState.isStudioWorkspace {
                Button {
                    withAnimation(.smooth(duration: 0.18)) {
                        navState.toggleQuickJump()
                    }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(isSearchHovered ? OmniTheme.highlight : OmniTheme.textSecondary)

                        Text("Search")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(isSearchHovered ? OmniTheme.textPrimary : OmniTheme.textSecondary)

                        Text("⌘K")
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(OmniTheme.textSecondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(OmniTheme.bgDeep.opacity(0.75))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .stroke(OmniTheme.borderSubtle, lineWidth: 0.8)
                            )
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(isSearchHovered ? OmniTheme.burgundy.opacity(0.45) : OmniTheme.bgDeep.opacity(0.48))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(isSearchHovered ? OmniTheme.highlight.opacity(0.45) : OmniTheme.borderSubtle, lineWidth: 1.0)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    withAnimation(.smooth(duration: 0.14)) {
                        isSearchHovered = hovering
                    }
                }
                .pointingHandCursor()
                .help("Quick Jump (⌘K)")
            }

            Button {
                vaultStore.syncExternalFileChanges(silentIfNone: false, force: true)
            } label: {
                OmniIcon(
                    .refresh,
                    size: 13,
                    color: vaultStore.isRefreshingExternalChanges
                        ? OmniTheme.highlight
                        : (isRefreshBtnHovered ? OmniTheme.textPrimary : OmniTheme.textSecondary),
                    hasGlow: vaultStore.isRefreshingExternalChanges
                )
                .frame(width: 32, height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(vaultStore.isRefreshingExternalChanges ? OmniTheme.burgundy.opacity(0.55) : OmniTheme.bgDeep.opacity(0.45))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(
                            vaultStore.isRefreshingExternalChanges || isRefreshBtnHovered
                                ? OmniTheme.highlight.opacity(0.45)
                                : OmniTheme.borderSubtle,
                            lineWidth: 1.0
                        )
                )
                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(.smooth(duration: 0.14)) {
                    isRefreshBtnHovered = hovering
                }
            }
            .pointingHandCursor()
            .help("Refresh external edits from Affinity (⌘R)")

            Button {
                withAnimation(.smooth(duration: 0.25)) {
                    navState.toggleInspector()
                }
            } label: {
                Image(systemName: "sidebar.right")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(
                        inspectorActive
                            ? OmniTheme.highlight
                            : (isInspectorBtnHovered && supportsInspector ? OmniTheme.textPrimary : OmniTheme.textSecondary)
                    )
                    .frame(width: 32, height: 32)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(inspectorActive ? OmniTheme.burgundy.opacity(0.55) : OmniTheme.bgDeep.opacity(0.45))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(
                                inspectorActive
                                    ? OmniTheme.highlight.opacity(0.55)
                                    : OmniTheme.borderSubtle,
                                lineWidth: 1.0
                            )
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!supportsInspector)
            .opacity(supportsInspector ? 1.0 : 0.35)
            .onHover { hovering in
                withAnimation(.smooth(duration: 0.14)) {
                    isInspectorBtnHovered = hovering
                }
            }
            .pointingHandCursor()
            .help(supportsInspector ? "Toggle Inspector (⌘\\)" : "Inspector unavailable in Settings")
        }
    }
}
