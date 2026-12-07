import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - Shared Workspace 2 UI Primitives

public enum W2FileDropHelper {
    public static func handleDrop(
        providers: [NSItemProvider],
        onURLs: @escaping @MainActor ([URL]) -> Void
    ) -> Bool {
        let group = DispatchGroup()
        let lock = NSLock()
        var urls: [URL] = []

        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            group.enter()
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                defer { group.leave() }
                var resolved: URL? = nil
                if let data = item as? Data {
                    resolved = URL(dataRepresentation: data, relativeTo: nil)
                } else if let url = item as? URL {
                    resolved = url
                } else if let str = item as? String {
                    resolved = URL(string: str)
                }
                if let resolved {
                    lock.lock()
                    urls.append(resolved)
                    lock.unlock()
                }
            }
        }

        group.notify(queue: .main) {
            guard !urls.isEmpty else { return }
            Task { @MainActor in
                onURLs(urls)
            }
        }
        return true
    }
}

public struct W2PillBadge: View {
    public let text: String
    public let color: Color
    public var icon: String? = nil

    public init(_ text: String, color: Color = OmniTheme.textSecondary, icon: String? = nil) {
        self.text = text
        self.color = color
        self.icon = icon
    }

    public var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 8.5, weight: .bold))
            }
            Text(text)
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .lineLimit(1)
        }
        .foregroundColor(color)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(Capsule().fill(color.opacity(0.14)))
        .overlay(Capsule().stroke(color.opacity(0.42), lineWidth: 0.7))
        .fixedSize()
    }
}

public struct W2EmptyStateView: View {
    public let icon: OmniIcon.IconType
    public let title: String
    public let message: String
    public let actionTitle: String?
    public let action: (() -> Void)?

    public init(
        icon: OmniIcon.IconType,
        title: String,
        message: String,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.icon = icon
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        VStack(spacing: 12) {
            OmniIcon(icon, size: 28, color: OmniTheme.highlight, hasGlow: true)

            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(OmniTheme.textPrimary)

            Text(message)
                .font(.system(size: 12))
                .foregroundColor(OmniTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)

            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Reusable modal sheet allowing users to pick existing images from the shared project Vault.
public struct W2PickFromVaultSheet: View {
    @ObservedObject var vaultStore: VaultStore
    public let title: String
    public let subtitle: String
    public let excludedAssetIds: Set<String>
    public let onSelectAsset: (VaultAsset) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var searchText: String = ""
    @State private var selectedCharacterFilterId: String? = nil

    public init(
        vaultStore: VaultStore,
        title: String,
        subtitle: String,
        excludedAssetIds: Set<String> = [],
        onSelectAsset: @escaping (VaultAsset) -> Void
    ) {
        self.vaultStore = vaultStore
        self.title = title
        self.subtitle = subtitle
        self.excludedAssetIds = excludedAssetIds
        self.onSelectAsset = onSelectAsset
    }

    private var filteredAssets: [VaultAsset] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return vaultStore.assets.filter { asset in
            if excludedAssetIds.contains(asset.id) { return false }
            if let charId = selectedCharacterFilterId, !asset.containsCharacter(charId) {
                return false
            }
            if !q.isEmpty {
                let hay = "\(asset.filename) \(asset.tags.joined(separator: " ")) \(asset.prompt ?? "")".lowercased()
                return hay.contains(q)
            }
            return true
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                OmniIcon(.vault, size: 15, color: OmniTheme.highlight)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textSecondary)
                }
                Spacer()
                Button("Close") { dismiss() }
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(OmniTheme.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                    .pointingHandCursor()
            }
            .padding(14)

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    OmniIcon(.search, size: 11.5, color: OmniTheme.textMuted)
                    TextField("Search Vault assets by filename, tag, or prompt…", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textPrimary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.75)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                OmniDropdownMenu(
                    selection: $selectedCharacterFilterId,
                    options: [OmniDropdownOption<String?>(nil, label: "All Characters")]
                        + vaultStore.characters.map { OmniDropdownOption<String?>($0.id, label: $0.name) },
                    placeholder: "All Characters",
                    fontSize: 11,
                    fullWidth: false
                )
                .frame(width: 170)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            ScrollView {
                if filteredAssets.isEmpty {
                    W2EmptyStateView(
                        icon: .vault,
                        title: "No Matching Vault Images",
                        message: "Import candidate or reference images directly, or adjust your Vault search filters."
                    )
                    .frame(height: 260)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 190), spacing: 10)], spacing: 10) {
                        ForEach(filteredAssets.prefix(120)) { asset in
                            Button {
                                onSelectAsset(asset)
                                dismiss()
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    ComicPageThumbnailView(
                                        cacheKey: asset.id,
                                        fileURL: asset.fileURL,
                                        maxPixelSize: 320,
                                        cornerRadius: 8
                                    )
                                    .frame(height: 165)

                                    Text(asset.filename)
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundColor(OmniTheme.textPrimary)
                                        .lineLimit(1)

                                    Text("\(asset.width)×\(asset.height)")
                                        .font(.system(size: 9.5, design: .monospaced))
                                        .foregroundColor(OmniTheme.textMuted)
                                }
                                .padding(8)
                                .glassCard(cornerRadius: 10)
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                        }
                    }
                    .padding(14)
                }
            }
        }
        .frame(width: 760, height: 540)
        .background(OmniTheme.obsidian)
        .preferredColorScheme(.dark)
    }
}

// MARK: - Workspace 2 Shell View

public struct Workspace2ShellView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var w2Store: Workspace2Store
    let brandIcon: NSImage?

    @State private var hoveredTab: W2Tab? = nil
    @State private var isProjectHovered: Bool = false
    @State private var isInspectorHovered: Bool = false
    @State private var isRefreshHovered: Bool = false

    public init(
        navState: NavigationState,
        vaultStore: VaultStore,
        w2Store: Workspace2Store,
        brandIcon: NSImage?
    ) {
        self.navState = navState
        self.vaultStore = vaultStore
        self.w2Store = w2Store
        self.brandIcon = brandIcon
    }

    public var body: some View {
        let report = w2Store.diagnosticsReport
        let showInspector = navState.w2ActiveTab.supportsInspector && navState.isW2InspectorVisible

        HStack(spacing: 12) {
            workspace2Rail

            VStack(spacing: 12) {
                workspace2TopBar(report: report)

                HStack(spacing: 12) {
                    mainContent
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    if showInspector {
                        Workspace2InspectorView(
                            navState: navState,
                            vaultStore: vaultStore,
                            w2Store: w2Store,
                            report: report
                        )
                        .frame(width: 320)
                        .frame(maxHeight: .infinity)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.smooth(duration: 0.22), value: showInspector)
        .animation(.smooth(duration: 0.18), value: navState.w2ActiveTab)
    }

    // MARK: - Left Rail

    private var workspace2Rail: some View {
        VStack(spacing: 14) {
            ZStack {
                if let img = brandIcon {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFill()
                } else {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(OmniTheme.redGradient)
                }
            }
            .frame(width: 42, height: 42)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 1.0)
            )
            .help("Workspace 2 · AI-Manga Production Manager")

            RoundedRectangle(cornerRadius: 1)
                .fill(OmniTheme.borderSubtle)
                .frame(width: 28, height: 1)

            VStack(spacing: 8) {
                ForEach(W2Tab.primaryTabs) { tab in
                    railButton(for: tab)
                }
            }

            Spacer(minLength: 12)

            RoundedRectangle(cornerRadius: 1)
                .fill(OmniTheme.borderSubtle)
                .frame(width: 28, height: 1)

            railButton(for: .settings)
        }
        .padding(.vertical, 14)
        .frame(width: 68)
        .frame(maxHeight: .infinity)
        .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.64)
    }

    private func railButton(for tab: W2Tab) -> some View {
        let isActive = navState.w2ActiveTab == tab
        let isHovered = hoveredTab == tab

        return Button {
            navState.selectW2Tab(tab)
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
                    tab.icon,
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
        .onHover { hoveredTab = $0 ? tab : nil }
        .pointingHandCursor()
        .help(tab.keyboardShortcutHint.map { "\(tab.title) (\($0))" } ?? tab.title)
    }

    // MARK: - Top Bar

    private func workspace2TopBar(report: W2DiagnosticsReport) -> some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                HStack(spacing: 5) {
                    Text("W2")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .foregroundColor(OmniTheme.highlight)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(OmniTheme.burgundy.opacity(0.75)))

                    Text(navState.w2ActiveTab.title.uppercased())
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .tracking(1.6)
                        .foregroundColor(OmniTheme.textPrimary)
                }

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
                }
                .buttonStyle(.plain)
                .onHover { isProjectHovered = $0 }
                .pointingHandCursor()
            }

            if navState.w2ActiveTab == .settings {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(StudioMode.settings.subTabs) { subTab in
                            settingsSubTabButton(subTab: subTab)
                        }
                    }
                }
            } else {
                Spacer(minLength: 8)
            }

            HStack(spacing: 8) {
                tMinus14Badge(status: report.tMinus14Status)

                Button {
                    vaultStore.reloadAll()
                    w2Store.reload()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(isRefreshHovered ? OmniTheme.highlight : OmniTheme.textSecondary)
                        .frame(width: 30, height: 30)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.5)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                }
                .buttonStyle(.plain)
                .onHover { isRefreshHovered = $0 }
                .pointingHandCursor()
                .help("Reload Workspace 2 data")

                if navState.w2ActiveTab.supportsInspector {
                    Button {
                        navState.toggleW2Inspector()
                    } label: {
                        Image(systemName: "sidebar.right")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(
                                navState.isW2InspectorVisible
                                    ? OmniTheme.highlight
                                    : (isInspectorHovered ? OmniTheme.textPrimary : OmniTheme.textSecondary)
                            )
                            .frame(width: 30, height: 30)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(navState.isW2InspectorVisible ? OmniTheme.burgundy.opacity(0.45) : OmniTheme.bgDeep.opacity(0.5))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(navState.isW2InspectorVisible ? OmniTheme.highlight.opacity(0.5) : OmniTheme.borderSubtle, lineWidth: 0.8)
                            )
                    }
                    .buttonStyle(.plain)
                    .onHover { isInspectorHovered = $0 }
                    .pointingHandCursor()
                    .help("Toggle Inspector (⌘\\)")
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .frame(height: 52)
        .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.64)
    }

    private func settingsSubTabButton(subTab: StudioSubTab) -> some View {
        let selected = navState.activeSubTab.id == subTab.id
        return Button {
            navState.selectSubTab(subTab)
        } label: {
            Text(subTab.title)
                .font(.system(size: 11, weight: selected ? .semibold : .regular))
                .foregroundColor(selected ? .white : OmniTheme.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    Capsule().fill(selected ? OmniTheme.burgundy.opacity(0.8) : Color.clear)
                )
                .overlay(
                    Capsule().stroke(selected ? OmniTheme.highlight.opacity(0.55) : Color.clear, lineWidth: 0.8)
                )
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    private func tMinus14Badge(status: W2TMinus14Status) -> some View {
        let color: Color = {
            switch status.phase {
            case .unset: return OmniTheme.textMuted
            case .preFreeze: return OmniTheme.statusSuccess
            case .insideFreezeWindow: return OmniTheme.statusWarning
            case .pastDeadline: return OmniTheme.highlight
            }
        }()
        return Button {
            navState.selectW2Tab(.dashboard)
        } label: {
            W2PillBadge(status.headline, color: color, icon: "calendar.badge.clock")
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .help(status.detail)
    }

    // MARK: - Main Canvas Switch

    @ViewBuilder
    private var mainContent: some View {
        if navState.w2ActiveTab == .settings {
            SettingsView(vaultStore: vaultStore, navState: navState)
        } else if vaultStore.selectedProject == nil {
            W2EmptyStateView(
                icon: .projects,
                title: "No Active Project",
                message: "Create or select a project from the project switcher above to start managing your AI-Manga production in Workspace 2.",
                actionTitle: "Open Project Switcher"
            ) {
                navState.toggleProjectSwitcher()
            }
            .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
        } else {
            switch navState.w2ActiveTab {
            case .dashboard:
                Workspace2DashboardView(navState: navState, w2Store: w2Store)
            case .characters:
                Workspace2CharactersView(vaultStore: vaultStore, w2Store: w2Store)
            case .planner:
                Workspace2PlannerView(navState: navState, vaultStore: vaultStore, w2Store: w2Store)
            case .candidates:
                Workspace2CandidatesView(vaultStore: vaultStore, w2Store: w2Store)
            case .qc:
                Workspace2QCPlaceholderView(navState: navState, w2Store: w2Store)
            case .settings:
                SettingsView(vaultStore: vaultStore, navState: navState)
            }
        }
    }
}
