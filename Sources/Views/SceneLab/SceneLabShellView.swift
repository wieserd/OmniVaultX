import SwiftUI
import AppKit

// MARK: - SceneLab (Workspace 4) Shell View

public struct SceneLabShellView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var slStore: SceneLabStore
    let brandIcon: NSImage?

    @State private var hoveredTab: SLTab? = nil
    @State private var isInspectorHovered: Bool = false
    @State private var isRefreshHovered: Bool = false

    public init(
        navState: NavigationState,
        vaultStore: VaultStore,
        slStore: SceneLabStore,
        brandIcon: NSImage?
    ) {
        self.navState = navState
        self.vaultStore = vaultStore
        self.slStore = slStore
        self.brandIcon = brandIcon
    }

    public var body: some View {
        let showInspector = navState.slActiveTab.supportsInspector
            && navState.isSLInspectorVisible
            && slStore.selectedProject != nil

        HStack(spacing: 12) {
            sceneLabLeftRail

            VStack(spacing: 12) {
                sceneLabTopBar

                HStack(spacing: 12) {
                    mainContent
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    if showInspector {
                        SceneLabElementInspectorView(slStore: slStore)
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
        .animation(.smooth(duration: 0.18), value: navState.slActiveTab)
    }

    // MARK: - Left Icon Rail

    private var sceneLabLeftRail: some View {
        VStack(spacing: 12) {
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
            .help("Workspace 4 · SceneLab Text Story Engine")

            RoundedRectangle(cornerRadius: 1)
                .fill(OmniTheme.borderSubtle)
                .frame(width: 28, height: 1)

            VStack(spacing: 7) {
                ForEach(SLTab.primaryTabs) { tab in
                    railButton(for: tab)
                }
            }

            Spacer(minLength: 12)

            RoundedRectangle(cornerRadius: 1)
                .fill(OmniTheme.borderSubtle)
                .frame(width: 28, height: 1)

            railButton(for: .appSettings)
        }
        .padding(.vertical, 14)
        .frame(width: 68)
        .frame(maxHeight: .infinity)
        .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.64)
    }

    private func railButton(for tab: SLTab) -> some View {
        let isActive = navState.slActiveTab == tab
        let isHovered = hoveredTab == tab

        return Button {
            navState.selectSLTab(tab)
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
        .help(tab.shortcutDigit.map { "\(tab.title) (⌘\($0))" } ?? tab.title)
    }

    // MARK: - Top Bar

    private var sceneLabTopBar: some View {
        let activeCount = slStore.elements.filter { $0.status != .rejected }.count
        let acceptedCount = slStore.elements.filter { $0.status == .accepted || $0.status == .locked }.count
        let outlineCount = slStore.outlineElements.count
        let issueCount = slStore.activeIssueCount

        return HStack(spacing: 12) {
            HStack(spacing: 8) {
                Text("W4 · SCENELAB")
                    .font(.system(size: 10.5, weight: .heavy, design: .monospaced))
                    .foregroundColor(OmniTheme.highlight)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(OmniTheme.burgundy.opacity(0.75)))

                Text(navState.slActiveTab.title.uppercased())
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .tracking(1.4)
                    .foregroundColor(OmniTheme.textPrimary)
            }

            if navState.slActiveTab == .appSettings {
                Rectangle()
                    .fill(OmniTheme.borderSubtle)
                    .frame(width: 1, height: 18)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(StudioMode.settings.subTabs) { subTab in
                            settingsSubTabButton(subTab: subTab)
                        }
                    }
                }
            } else {
                Rectangle()
                    .fill(OmniTheme.borderSubtle)
                    .frame(width: 1, height: 18)

                // SceneLab Project Dropdown
                Menu {
                    if slStore.projects.isEmpty {
                        Text("No SceneLab Projects Yet")
                    } else {
                        ForEach(slStore.projects) { proj in
                            Button {
                                slStore.selectProject(proj)
                            } label: {
                                Text(proj.isArchived ? "\(proj.title) (Archived)" : proj.title)
                            }
                        }
                    }
                    Divider()
                    Button("Manage Projects…") {
                        navState.selectSLTab(.projects)
                    }
                    Button("New Blank Project") {
                        _ = slStore.createProject(title: "Untitled Story \(slStore.projects.count + 1)")
                        navState.selectSLTab(.brainstorm)
                    }
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.projects, size: 12, color: OmniTheme.highlight)
                        Text(slStore.selectedProject?.title ?? "Select Story Project")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(OmniTheme.textPrimary)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(OmniTheme.textSecondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgDeep.opacity(0.5)))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                }
                .menuStyle(.borderlessButton)

                if slStore.selectedProject != nil {
                    Text("\(activeCount) Elements · \(acceptedCount) Accepted · \(outlineCount) Outline · \(issueCount) Logic")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                if slStore.selectedProject != nil {
                    HStack(spacing: 6) {
                        OmniIcon(.search, size: 11, color: OmniTheme.textMuted)
                        TextField("Search story ideas…", text: $slStore.searchQuery)
                            .textFieldStyle(.plain)
                            .font(.system(size: 11.5))
                            .foregroundColor(OmniTheme.textPrimary)
                        if !slStore.searchQuery.isEmpty {
                            Button {
                                slStore.searchQuery = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 11))
                                    .foregroundColor(OmniTheme.textMuted)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .frame(width: 210)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.55)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                    Menu {
                        Button("Export Markdown (.md)…") { slStore.exportCurrentProject(format: "markdown") }
                        Button("Export Plain Text (.txt)…") { slStore.exportCurrentProject(format: "txt") }
                        Button("Export SceneLab JSON (.json)…") { slStore.exportCurrentProject(format: "json") }
                    } label: {
                        HStack(spacing: 5) {
                            OmniIcon(.externalLink, size: 11, color: OmniTheme.textPrimary)
                            Text("Export")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5.5)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.65)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                    }
                    .menuStyle(.borderlessButton)
                }
            }

            Button {
                slStore.reloadAll()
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
            .help("Reload SceneLab data")

            if navState.slActiveTab.supportsInspector && slStore.selectedProject != nil {
                Button {
                    navState.toggleSLInspector()
                } label: {
                    Image(systemName: "sidebar.right")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(
                            navState.isSLInspectorVisible
                                ? OmniTheme.highlight
                                : (isInspectorHovered ? OmniTheme.textPrimary : OmniTheme.textSecondary)
                        )
                        .frame(width: 30, height: 30)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(navState.isSLInspectorVisible ? OmniTheme.burgundy.opacity(0.45) : OmniTheme.bgDeep.opacity(0.5))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(navState.isSLInspectorVisible ? OmniTheme.highlight.opacity(0.5) : OmniTheme.borderSubtle, lineWidth: 0.8)
                        )
                }
                .buttonStyle(.plain)
                .onHover { isInspectorHovered = $0 }
                .pointingHandCursor()
                .help("Toggle Inspector (⌘\\)")
            }
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .frame(height: 52)
        .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.64)
    }

    private func settingsSubTabButton(subTab: StudioSubTab) -> some View {
        let isActive = navState.selectedSubTabs[.settings]?.id == subTab.id
        return Button {
            navState.openSubTab(subTab.id, in: .settings)
        } label: {
            HStack(spacing: 5) {
                OmniIcon(subTab.icon, size: 11, color: isActive ? .white : OmniTheme.textSecondary)
                Text(subTab.title)
                    .font(.system(size: 11, weight: isActive ? .bold : .medium))
                    .foregroundColor(isActive ? .white : OmniTheme.textSecondary)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 7).fill(isActive ? OmniTheme.burgundy.opacity(0.75) : OmniTheme.bgDeep.opacity(0.45)))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(isActive ? OmniTheme.highlight.opacity(0.5) : OmniTheme.borderSubtle, lineWidth: 0.8))
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    // MARK: - Main Content Routing

    @ViewBuilder
    private var mainContent: some View {
        if navState.slActiveTab == .appSettings {
            SettingsView(vaultStore: vaultStore, navState: navState)
        } else if navState.slActiveTab == .projects {
            SceneLabProjectsView(navState: navState, slStore: slStore)
        } else if navState.slActiveTab == .roulette {
            SceneLabRouletteView(navState: navState, slStore: slStore)
        } else if navState.slActiveTab == .pools {
            SceneLabPoolsView(slStore: slStore)
        } else if slStore.selectedProject == nil {
            SceneLabOnboardingEmptyView(navState: navState, slStore: slStore)
        } else {
            switch navState.slActiveTab {
            case .brainstorm:
                SceneLabBrainstormView(navState: navState, slStore: slStore)
            case .outline:
                SceneLabOutlineView(navState: navState, slStore: slStore)
            case .characters:
                SceneLabProfilesView(navState: navState, slStore: slStore, mode: .characters)
            case .settings:
                SceneLabProfilesView(navState: navState, slStore: slStore, mode: .settings)
            case .motifs:
                SceneLabProfilesView(navState: navState, slStore: slStore, mode: .motifs)
            case .logic:
                SceneLabLogicView(navState: navState, slStore: slStore)
            case .projects, .roulette, .pools, .appSettings:
                EmptyView()
            }
        }
    }
}

// MARK: - Welcome / Empty Project State

private struct SceneLabOnboardingEmptyView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var slStore: SceneLabStore

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            OmniIcon(.sparkle, size: 36, color: OmniTheme.highlight, hasGlow: true)

            Text("Welcome to SceneLab")
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(OmniTheme.textPrimary)

            Text("Text-only narrative brainstorming and story logic engine. Start with raw fragments, generate causal continuations or alternatives locally, and organize accepted ideas into a structured outline.")
                .font(.system(size: 12.5))
                .foregroundColor(OmniTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 520)

            HStack(spacing: 12) {
                Button {
                    _ = slStore.createProject(title: "My Story", autoAnalyze: false)
                    navState.selectSLTab(.brainstorm)
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.plus, size: 11, color: .white)
                        Text("New Blank Project")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 15)
                    .padding(.vertical, 8.5)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Button {
                    slStore.loadFactoryExampleProject()
                    navState.selectSLTab(.brainstorm)
                } label: {
                    Text("Load Example (Factory Study)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8.5)
                        .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgCard.opacity(0.75)))
                        .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.borderSubtle, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Button {
                    navState.selectSLTab(.projects)
                } label: {
                    Text("Starter Templates & Import →")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(OmniTheme.highlight)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8.5)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
            Spacer()
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
    }
}

// MARK: - Right Inspector for Selected Element

public struct SceneLabElementInspectorView: View {
    @ObservedObject var slStore: SceneLabStore

    @State private var nameDraft: String = ""
    @State private var descriptionDraft: String = ""
    @State private var notesDraft: String = ""
    @State private var tagsDraft: String = ""
    @State private var sectionDraft: String = ""
    @State private var targetLinkElementId: String = ""
    @State private var targetLinkType: SLRelationshipType = .causes

    public init(slStore: SceneLabStore) {
        self.slStore = slStore
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let element = slStore.selectedElement {
                    elementHeader(element)
                    statusAndTypeControls(element)
                    detailEditors(element)
                    relationshipsPanel(element)
                    quickExpansionPanel(element)
                } else {
                    VStack(spacing: 10) {
                        OmniIcon(.sparkle, size: 22, color: OmniTheme.textMuted)
                        Text("Select an Element or Branch")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(OmniTheme.textPrimary)
                        Text("Click any card in Brainstorm, Outline, Characters, or Motifs to edit its description, tags, branch status, and relationships.")
                            .font(.system(size: 11))
                            .foregroundColor(OmniTheme.textMuted)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 36)
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.60)
        .onAppear { syncDraftsFromSelection() }
        .onChange(of: slStore.selectedElementId) { _, _ in
            syncDraftsFromSelection()
        }
        .onChange(of: slStore.selectedElement) { _, _ in
            syncDraftsFromSelection()
        }
    }

    private func elementHeader(_ element: SLStoryElement) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text("ELEMENT INSPECTOR")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(OmniTheme.textMuted)
                Spacer()
                Text(element.source.badgeLabel.uppercased())
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundColor(Color(hex: element.source.colorHex))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color(hex: element.source.colorHex).opacity(0.16)))
            }

            TextField("Element name", text: $nameDraft)
                .textFieldStyle(.plain)
                .font(.system(size: 13.5, weight: .bold))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.7)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                .onSubmit { commitEdits(for: element) }
        }
    }

    private func statusAndTypeControls(_ element: SLStoryElement) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Menu {
                    ForEach(SLElementType.allCases) { t in
                        Button(t.displayName) {
                            var updated = element
                            updated.type = t
                            slStore.updateElement(updated, markEdited: true, silent: true)
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: element.type.sfSymbol)
                            .font(.system(size: 10))
                        Text(element.type.displayName)
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundColor(Color(hex: element.type.colorHex))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Color(hex: element.type.colorHex).opacity(0.14)))
                }
                .menuStyle(.borderlessButton)

                Menu {
                    ForEach(SLBranchStatus.allCases) { st in
                        Button(st.displayName) {
                            slStore.setElementStatus(element, status: st)
                        }
                    }
                } label: {
                    Text(element.status.displayName)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(Color(hex: element.status.colorHex))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Color(hex: element.status.colorHex).opacity(0.16)))
                }
                .menuStyle(.borderlessButton)

                Spacer()

                Button {
                    slStore.toggleElementInOutline(element)
                } label: {
                    Text(element.isInOutline ? "In Outline ✓" : "+ Outline")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(element.isInOutline ? .white : OmniTheme.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(element.isInOutline ? OmniTheme.burgundy.opacity(0.8) : OmniTheme.bgDeep.opacity(0.65)))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }

            if element.isInOutline {
                HStack(spacing: 6) {
                    Text("Section")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                    TextField("Section name", text: $sectionDraft)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.65)))
                        .onSubmit { commitEdits(for: element) }
                }
            }
        }
    }

    private func detailEditors(_ element: SLStoryElement) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("DESCRIPTION")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
            TextEditor(text: $descriptionDraft)
                .font(.system(size: 11.5))
                .foregroundColor(OmniTheme.textPrimary)
                .scrollContentBackground(.hidden)
                .frame(height: 76)
                .padding(7)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.65)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

            Text("NOTES")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
            TextEditor(text: $notesDraft)
                .font(.system(size: 11))
                .foregroundColor(OmniTheme.textSecondary)
                .scrollContentBackground(.hidden)
                .frame(height: 54)
                .padding(7)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.65)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

            Text("TAGS (COMMA-SEPARATED)")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
            TextField("e.g. motif, tension, act-1", text: $tagsDraft)
                .textFieldStyle(.plain)
                .font(.system(size: 11))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                .onSubmit { commitEdits(for: element) }

            HStack {
                Button("Save Changes") {
                    commitEdits(for: element)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5.5)
                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
                .pointingHandCursor()

                Spacer()

                Button {
                    slStore.deleteElement(element)
                } label: {
                    Text("Delete")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(OmniTheme.crimson)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
        }
    }

    private func relationshipsPanel(_ element: SLStoryElement) -> some View {
        let linked = slStore.relationships(for: element.id)
        let others = slStore.elements.filter { $0.id != element.id && $0.status != .rejected }

        return VStack(alignment: .leading, spacing: 8) {
            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            Text("RELATIONSHIPS (\(linked.count))")
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)

            if linked.isEmpty {
                Text("No links yet. Connect how elements cause, follow, require, or contrast with each other.")
                    .font(.system(size: 10.5))
                    .foregroundColor(OmniTheme.textMuted)
            } else {
                ForEach(linked) { rel in
                    let srcName = slStore.elements.first(where: { $0.id == rel.sourceElementId })?.name ?? "?"
                    let dstName = slStore.elements.first(where: { $0.id == rel.targetElementId })?.name ?? "?"
                    HStack(spacing: 6) {
                        Text("\(srcName) —\(rel.displayRelationName)→ \(dstName)")
                            .font(.system(size: 10.5))
                            .foregroundColor(OmniTheme.textSecondary)
                            .lineLimit(2)
                        Spacer()
                        Button {
                            slStore.deleteRelationship(rel)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 9))
                                .foregroundColor(OmniTheme.textMuted)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.55)))
                }
            }

            if !others.isEmpty {
                HStack(spacing: 6) {
                    Picker("Rel", selection: $targetLinkType) {
                        ForEach(SLRelationshipType.allCases) { rt in
                            Text(rt.displayLabel).tag(rt)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 104)

                    Picker("Target", selection: $targetLinkElementId) {
                        Text("Pick target…").tag("")
                        ForEach(others) { other in
                            Text(other.name).tag(other.id)
                        }
                    }
                    .labelsHidden()

                    Button("Link") {
                        guard !targetLinkElementId.isEmpty else { return }
                        slStore.addRelationship(sourceId: element.id, targetId: targetLinkElementId, type: targetLinkType)
                        targetLinkElementId = ""
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4.5)
                    .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.redGradient))
                    .disabled(targetLinkElementId.isEmpty)
                }
            }
        }
    }

    private func quickExpansionPanel(_ element: SLStoryElement) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            Text("QUICK EXPAND")
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                quickModeButton("Next Steps", mode: .logicalContinuation, element: element)
                quickModeButton("Consequences", mode: .consequences, element: element)
                quickModeButton("Conflict", mode: .conflict, element: element)
                quickModeButton("What If?", mode: .whatIf, element: element)
            }
        }
    }

    private func quickModeButton(_ label: String, mode: SLGenerationMode, element: SLStoryElement) -> some View {
        Button(label) {
            slStore.generateSuggestions(for: element, modeOverride: mode)
        }
        .buttonStyle(.plain)
        .font(.system(size: 10.5, weight: .semibold))
        .foregroundColor(OmniTheme.textPrimary)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
        .pointingHandCursor()
    }

    private func syncDraftsFromSelection() {
        guard let el = slStore.selectedElement else {
            nameDraft = ""
            descriptionDraft = ""
            notesDraft = ""
            tagsDraft = ""
            sectionDraft = ""
            return
        }
        nameDraft = el.name
        descriptionDraft = el.description
        notesDraft = el.notes
        tagsDraft = el.tags.joined(separator: ", ")
        sectionDraft = el.outlineSection
    }

    private func commitEdits(for element: SLStoryElement) {
        var updated = element
        let cleanName = nameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanName.isEmpty {
            updated.name = cleanName
        }
        updated.description = descriptionDraft
        updated.notes = notesDraft
        updated.outlineSection = sectionDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? element.outlineSection
            : sectionDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.tags = tagsDraft
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        slStore.updateElement(updated, markEdited: true, silent: false)
    }
}
