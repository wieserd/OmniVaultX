import SwiftUI

// MARK: - 1. Projects View

public struct SceneLabProjectsView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var slStore: SceneLabStore

    @State private var sortMode: String = "updated"
    @State private var showArchived: Bool = false
    @State private var newProjectTitle: String = ""
    @State private var pendingDelete: SLProject? = nil

    public init(navState: NavigationState, slStore: SceneLabStore) {
        self.navState = navState
        self.slStore = slStore
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header & Actions
            HStack(spacing: 10) {
                Text("SCENELAB PROJECTS (\(visibleProjects.count))")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textPrimary)

                Toggle("Show Archived", isOn: $showArchived)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textSecondary)

                Picker("Sort", selection: $sortMode) {
                    Text("Last Modified").tag("updated")
                    Text("Created Date").tag("created")
                    Text("Title").tag("title")
                }
                .labelsHidden()
                .frame(width: 130)

                Spacer()

                Button("Import (JSON / MD / TXT)…") {
                    slStore.importProjectFromDisk()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.7)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                .pointingHandCursor()

                Button("Load Factory Example") {
                    slStore.loadFactoryExampleProject()
                    navState.selectSLTab(.brainstorm)
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(OmniTheme.highlight)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.burgundy.opacity(0.35)))
                .pointingHandCursor()
            }
            .padding(14)
            .background(OmniTheme.bgDeep.opacity(0.35))

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Project List
                    if visibleProjects.isEmpty {
                        Text("No projects match the current filter. Create one below using any starter template.")
                            .font(.system(size: 12))
                            .foregroundColor(OmniTheme.textMuted)
                            .padding(.vertical, 8)
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 290), spacing: 12)], spacing: 12) {
                            ForEach(visibleProjects) { project in
                                SceneLabProjectCard(
                                    navState: navState,
                                    slStore: slStore,
                                    project: project,
                                    onRequestDelete: { pendingDelete = project }
                                )
                            }
                        }
                    }

                    Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

                    // Starter Templates
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            Text("CREATE PROJECT FROM OPTIONAL STARTER TEMPLATE")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)

                            Spacer()

                            TextField("Optional project title…", text: $newProjectTitle)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5))
                                .foregroundColor(OmniTheme.textPrimary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .frame(width: 220)
                                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.7)))
                                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                        }

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
                            ForEach(SLStarterTemplate.catalog) { tpl in
                                Button {
                                    slStore.createProject(fromTemplate: tpl, customTitle: newProjectTitle)
                                    newProjectTitle = ""
                                    navState.selectSLTab(.brainstorm)
                                } label: {
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(tpl.title)
                                            .font(.system(size: 12.5, weight: .bold))
                                            .foregroundColor(OmniTheme.textPrimary)
                                        Text(tpl.subtitle)
                                            .font(.system(size: 10.5))
                                            .foregroundColor(OmniTheme.textSecondary)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(11)
                                    .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.bgDeep.opacity(0.48)))
                                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                                }
                                .buttonStyle(.plain)
                                .pointingHandCursor()
                            }
                        }
                    }
                }
                .padding(16)
            }
        }
        .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.56)
        .alert(
            "Delete SceneLab Project?",
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            presenting: pendingDelete
        ) { project in
            Button("Delete Project", role: .destructive) {
                pendingDelete = nil
                slStore.deleteProject(project)
            }
            Button("Cancel", role: .cancel) {
                pendingDelete = nil
            }
        } message: { project in
            Text("Deleting '\(project.title)' permanently removes its local brainstorm elements, branches, relationships, and outline inside SceneLab.")
        }
    }

    private var visibleProjects: [SLProject] {
        let query = slStore.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let base = slStore.projects.filter { proj in
            if !showArchived && proj.isArchived { return false }
            if !query.isEmpty {
                let hay = "\(proj.title) \(proj.description) \(proj.genre) \(proj.initialIdeas)".lowercased()
                if !hay.contains(query) { return false }
            }
            return true
        }
        switch sortMode {
        case "created": return base.sorted { $0.createdAt > $1.createdAt }
        case "title": return base.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        default: return base.sorted { $0.updatedAt > $1.updatedAt }
        }
    }
}

private struct SceneLabProjectCard: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var slStore: SceneLabStore
    let project: SLProject
    let onRequestDelete: () -> Void

    @State private var isRenaming: Bool = false
    @State private var titleDraft: String = ""

    var body: some View {
        let isSelected = slStore.selectedProject?.id == project.id

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                if isRenaming {
                    TextField("Title", text: $titleDraft)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)
                        .onSubmit {
                            var updated = project
                            let clean = titleDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !clean.isEmpty { updated.title = clean }
                            slStore.updateProject(updated, silent: true)
                            isRenaming = false
                        }
                } else {
                    Text(project.title)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)
                        .lineLimit(1)
                }

                Spacer()

                if project.isArchived {
                    Text("ARCHIVED")
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                } else if isSelected {
                    Text("ACTIVE")
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.highlight)
                }
            }

            if !project.genre.isEmpty {
                Text(project.genre)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(OmniTheme.highlight)
            }

            let preview = project.initialIdeas.trimmingCharacters(in: .whitespacesAndNewlines)
            Text(preview.isEmpty ? (project.description.isEmpty ? "Blank text workspace." : project.description) : preview)
                .font(.system(size: 11))
                .foregroundColor(OmniTheme.textSecondary)
                .lineLimit(3)

            HStack(spacing: 8) {
                Button("Open Brainstorm") {
                    slStore.selectProject(project)
                    navState.selectSLTab(.brainstorm)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 9)
                .padding(.vertical, 4.5)
                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
                .pointingHandCursor()

                Button(isRenaming ? "Done" : "Rename") {
                    if isRenaming {
                        var updated = project
                        let clean = titleDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !clean.isEmpty { updated.title = clean }
                        slStore.updateProject(updated, silent: true)
                    } else {
                        titleDraft = project.title
                    }
                    isRenaming.toggle()
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(OmniTheme.textSecondary)
                .pointingHandCursor()

                Button("Duplicate") {
                    slStore.duplicateProject(project)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(OmniTheme.textSecondary)
                .pointingHandCursor()

                Button(project.isArchived ? "Unarchive" : "Archive") {
                    slStore.toggleArchiveProject(project)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(OmniTheme.textMuted)
                .pointingHandCursor()

                Spacer()

                Button {
                    onRequestDelete()
                } label: {
                    OmniIcon(.trash, size: 11, color: OmniTheme.crimson)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(isSelected ? OmniTheme.burgundy.opacity(0.28) : OmniTheme.bgDeep.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(isSelected ? OmniTheme.highlight.opacity(0.55) : OmniTheme.borderSubtle, lineWidth: isSelected ? 1.2 : 0.8))
    }
}

// MARK: - 2. Text-Based Outline View

public struct SceneLabOutlineView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var slStore: SceneLabStore

    @State private var newOutlineEntryTitle: String = ""
    @State private var newOutlineSection: String = "Main Sequence"

    public init(navState: NavigationState, slStore: SceneLabStore) {
        self.navState = navState
        self.slStore = slStore
    }

    public var body: some View {
        let items = slStore.outlineElements

        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text("TEXT OUTLINE (\(items.count) ITEMS)")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textPrimary)

                Picker("Organization", selection: $slStore.outlineOrganization) {
                    ForEach(SLOutlineOrganization.allCases) { org in
                        Text(org.rawValue).tag(org)
                    }
                }
                .labelsHidden()
                .frame(width: 150)

                Spacer()

                Button("Export Markdown…") {
                    slStore.exportCurrentProject(format: "markdown")
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.65)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                .pointingHandCursor()

                Button("Send to Story Board…") {
                    slStore.sendOutlineToStoryBoard()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                .pointingHandCursor()
                .disabled(items.isEmpty)
                .opacity(items.isEmpty ? 0.45 : 1.0)
                .help("Creates chapters & beats in your active OmniVaultX Story Board from this outline")
            }
            .padding(14)
            .background(OmniTheme.bgDeep.opacity(0.35))

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            // Quick Add Outline Entry
            HStack(spacing: 8) {
                Picker("Section", selection: $newOutlineSection) {
                    ForEach(slStore.outlineOrganization.defaultSections, id: \.self) { sec in
                        Text(sec).tag(sec)
                    }
                }
                .labelsHidden()
                .frame(width: 170)

                TextField("Add outline entry directly…", text: $newOutlineEntryTitle)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.75)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                    .onSubmit { submitOutlineEntry() }

                Button("Add Entry") {
                    submitOutlineEntry()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.burgundy.opacity(0.85)))
                .pointingHandCursor()
                .disabled(newOutlineEntryTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            if items.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Text("No Outline Items Yet")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)
                    Text("Accept suggestions with '+ Outline' in Brainstorm, toggle '+ Outline' on existing elements, or add sequence entries above.")
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textMuted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 420)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                            outlineItemRow(item: item, index: idx, totalCount: items.count)
                        }
                    }
                    .frame(maxWidth: 820)
                    .frame(maxWidth: .infinity)
                    .padding(16)
                }
            }
        }
        .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.56)
        .onChange(of: slStore.outlineOrganization) { _, nextOrg in
            if let first = nextOrg.defaultSections.first {
                newOutlineSection = first
            }
        }
    }

    private func outlineItemRow(item: SLStoryElement, index: Int, totalCount: Int) -> some View {
        let isSelected = slStore.selectedElementId == item.id

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text("\(index + 1).")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.highlight)
                    .frame(width: 26, alignment: .leading)

                Text(item.outlineSection.uppercased())
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(OmniTheme.bgDeep.opacity(0.7)))

                Text(item.name)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(OmniTheme.textPrimary)

                Spacer()

                Menu {
                    ForEach(slStore.outlineOrganization.defaultSections, id: \.self) { sec in
                        Button(sec) {
                            var updated = item
                            updated.outlineSection = sec
                            slStore.updateElement(updated, silent: true)
                        }
                    }
                } label: {
                    Text("Move Section")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(OmniTheme.textSecondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3.5)
                        .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.bgDeep.opacity(0.65)))
                }
                .menuStyle(.borderlessButton)

                Button {
                    slStore.moveOutlineElement(item, delta: -1)
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(index > 0 ? OmniTheme.textSecondary : OmniTheme.textMuted.opacity(0.35))
                        .padding(4)
                }
                .buttonStyle(.plain)
                .disabled(index == 0)

                Button {
                    slStore.moveOutlineElement(item, delta: 1)
                } label: {
                    Image(systemName: "arrow.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(index < totalCount - 1 ? OmniTheme.textSecondary : OmniTheme.textMuted.opacity(0.35))
                        .padding(4)
                }
                .buttonStyle(.plain)
                .disabled(index >= totalCount - 1)

                Button("Remove") {
                    slStore.toggleElementInOutline(item)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(OmniTheme.textMuted)
                .pointingHandCursor()
            }

            if !item.description.isEmpty {
                Text(item.description)
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textSecondary)
                    .padding(.leading, 34)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(isSelected ? OmniTheme.burgundy.opacity(0.28) : OmniTheme.bgDeep.opacity(0.48)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(isSelected ? OmniTheme.highlight.opacity(0.55) : OmniTheme.borderSubtle, lineWidth: 0.9))
        .contentShape(Rectangle())
        .onTapGesture {
            slStore.selectedElementId = item.id
        }
    }

    private func submitOutlineEntry() {
        let trimmed = newOutlineEntryTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        _ = slStore.addManualElement(
            name: trimmed,
            type: .scene,
            status: .accepted,
            addToOutline: true,
            outlineSection: newOutlineSection
        )
        newOutlineEntryTitle = ""
    }
}

// MARK: - 3. Characters / World & Rules / Motifs Profiles View

public enum SLProfilesViewMode {
    case characters
    case settings
    case motifs
}

public struct SceneLabProfilesView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var slStore: SceneLabStore
    public let mode: SLProfilesViewMode

    @State private var newName: String = ""
    @State private var selectedCreationType: SLElementType = .character

    public init(navState: NavigationState, slStore: SceneLabStore, mode: SLProfilesViewMode) {
        self.navState = navState
        self.slStore = slStore
        self.mode = mode
    }

    public var body: some View {
        let items = matchingElements

        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text(headerTitle)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textPrimary)

                Text("All fields optional")
                    .font(.system(size: 10.5))
                    .foregroundColor(OmniTheme.textMuted)

                Spacer()

                if mode == .settings {
                    Picker("Kind", selection: $selectedCreationType) {
                        Text("Setting").tag(SLElementType.setting)
                        Text("Location").tag(SLElementType.location)
                        Text("Constraint").tag(SLElementType.constraint)
                    }
                    .labelsHidden()
                    .frame(width: 118)
                }

                TextField(placeholderText, text: $newName)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5.5)
                    .frame(width: 240)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.75)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                    .onSubmit { createProfile() }

                Button("Add") {
                    createProfile()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                .pointingHandCursor()
                .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(14)
            .background(OmniTheme.bgDeep.opacity(0.35))

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            if items.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Text("No Entries Yet")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)
                    Text("Entries added here sync directly with Brainstorm and the Story Logic Checker.")
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textMuted)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 340), spacing: 12)], spacing: 12) {
                        ForEach(items) { element in
                            SceneLabProfileCard(navState: navState, slStore: slStore, element: element, mode: mode)
                        }
                    }
                    .padding(16)
                }
            }
        }
        .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.56)
        .onAppear {
            selectedCreationType = defaultCreationType
        }
    }

    private var headerTitle: String {
        switch mode {
        case .characters: return "CHARACTER PROFILES (\(matchingElements.count))"
        case .settings: return "WORLD, LOCATIONS & RULES (\(matchingElements.count))"
        case .motifs: return "MOTIFS & MECHANISMS (\(matchingElements.count))"
        }
    }

    private var placeholderText: String {
        switch mode {
        case .characters: return "New character name or role…"
        case .settings: return "New location, setting, or rule…"
        case .motifs: return "New recurring motif or mechanism…"
        }
    }

    private var defaultCreationType: SLElementType {
        switch mode {
        case .characters: return .character
        case .settings: return .location
        case .motifs: return .motif
        }
    }

    private var matchingElements: [SLStoryElement] {
        let query = slStore.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let allowedTypes: Set<SLElementType> = {
            switch mode {
            case .characters: return [.character]
            case .settings: return [.setting, .location, .constraint]
            case .motifs: return [.motif, .mechanism, .object]
            }
        }()
        return slStore.elements.filter { el in
            el.status != .rejected
                && allowedTypes.contains(el.type)
                && (query.isEmpty || "\(el.name) \(el.description)".lowercased().contains(query))
        }
    }

    private func createProfile() {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let type = mode == .settings ? selectedCreationType : defaultCreationType
        _ = slStore.addManualElement(name: trimmed, type: type, status: .accepted)
        newName = ""
    }
}

private struct SceneLabProfileCard: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var slStore: SceneLabStore
    let element: SLStoryElement
    let mode: SLProfilesViewMode

    @State private var field1Draft: String = ""
    @State private var field2Draft: String = ""
    @State private var field3Draft: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: element.type.sfSymbol)
                    .font(.system(size: 11))
                    .foregroundColor(Color(hex: element.type.colorHex))
                Text(element.name)
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(OmniTheme.textPrimary)
                Spacer()
                Text(element.type.displayName)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(Color(hex: element.type.colorHex))
            }

            if !element.description.isEmpty {
                Text(element.description)
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textSecondary)
                    .lineLimit(2)
            }

            profileFieldRow(label: labels.0, text: $field1Draft)
            profileFieldRow(label: labels.1, text: $field2Draft)
            profileFieldRow(label: labels.2, text: $field3Draft)

            HStack(spacing: 8) {
                Button("Save Profile") {
                    var updated = element
                    updated.setField(keys.0, value: field1Draft)
                    updated.setField(keys.1, value: field2Draft)
                    updated.setField(keys.2, value: field3Draft)
                    slStore.updateElement(updated, markEdited: true, silent: false)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
                .pointingHandCursor()

                Button("Expand in Brainstorm →") {
                    let expandMode: SLGenerationMode = {
                        switch mode {
                        case .characters: return .characterReaction
                        case .settings: return .environmentalReaction
                        case .motifs: return element.type == .mechanism ? .mechanismExpansion : .motifExpansion
                        }
                    }()
                    slStore.generateSuggestions(for: element, modeOverride: expandMode)
                    navState.selectSLTab(.brainstorm)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(OmniTheme.highlight)
                .pointingHandCursor()
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(OmniTheme.bgDeep.opacity(0.5)))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(slStore.selectedElementId == element.id ? OmniTheme.highlight.opacity(0.55) : OmniTheme.borderSubtle, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture { slStore.selectedElementId = element.id }
        .onAppear { loadDrafts() }
        .onChange(of: element) { _, _ in loadDrafts() }
    }

    private var keys: (String, String, String) {
        switch mode {
        case .characters: return ("motivation", "goals", "fears")
        case .settings: return ("environment", "technology", "society")
        case .motifs: return ("variations", "function", "associations")
        }
    }

    private var labels: (String, String, String) {
        switch mode {
        case .characters: return ("Motivation", "Goals", "Fears / Limits")
        case .settings: return ("Environment", "Tech / Rules", "Society / Order")
        case .motifs: return ("Variations", "Story Function", "Associations")
        }
    }

    private func profileFieldRow(label: String, text: Binding<String>) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
                .frame(width: 98, alignment: .leading)
            TextField("Optional…", text: text)
                .textFieldStyle(.plain)
                .font(.system(size: 11))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4.5)
                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.65)))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))
        }
    }

    private func loadDrafts() {
        field1Draft = element.field(keys.0)
        field2Draft = element.field(keys.1)
        field3Draft = element.field(keys.2)
    }
}

// MARK: - 4. Story Logic & Relationships View

public struct SceneLabLogicView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var slStore: SceneLabStore

    @State private var logicSubMode: String = "logic" // logic | continuity | history
    @State private var relSourceId: String = ""
    @State private var relTargetId: String = ""
    @State private var relType: SLRelationshipType = .causes
    @State private var relCustomLabel: String = ""

    public init(navState: NavigationState, slStore: SceneLabStore) {
        self.navState = navState
        self.slStore = slStore
    }

    public var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                Text("STORY LOGIC & CONTINUITY")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textPrimary)

                OmniSegmentedPicker(
                    selection: $logicSubMode,
                    options: [
                        ("logic", "Relationships & Logic"),
                        ("continuity", "Continuity State"),
                        ("history", "History & Favorites (\(slStore.generationHistory.count))")
                    ],
                    fontSize: 11,
                    compact: true
                )
                .frame(width: 440)

                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .obsidianGlassPanel(cornerRadius: 12, fillOpacity: 0.56)

            Group {
                if logicSubMode == "continuity" {
                    continuityView
                } else if logicSubMode == "history" {
                    historyView
                } else {
                    HStack(spacing: 12) {
            // Left: Structured Relationships
            VStack(spacing: 0) {
                HStack {
                    Text("RELATIONSHIPS (\(slStore.relationships.count))")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .tracking(1.2)
                        .foregroundColor(OmniTheme.textPrimary)
                    Spacer()
                }
                .padding(12)
                .background(OmniTheme.bgDeep.opacity(0.32))

                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

                relationshipComposer
                    .padding(12)
                    .background(OmniTheme.bgCard.opacity(0.35))

                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

                if slStore.relationships.isEmpty {
                    VStack(spacing: 8) {
                        Spacer()
                        Text("No Relationships Defined")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(OmniTheme.textPrimary)
                        Text("Analyze initial ideas or link elements above to track causality and dependencies.")
                            .font(.system(size: 11))
                            .foregroundColor(OmniTheme.textMuted)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                        Spacer()
                    }
                } else {
                    ScrollView {
                        LazyVStack(spacing: 7) {
                            ForEach(slStore.relationships) { rel in
                                relationshipRow(rel)
                            }
                        }
                        .padding(12)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.56)

            // Right: Logic Checker Observations
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Text("LOGIC CHECKER (\(slStore.visibleLogicIssues.count))")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .tracking(1.2)
                        .foregroundColor(OmniTheme.textPrimary)

                    Spacer()

                    Toggle("Show Dismissed", isOn: $slStore.showDismissedIssues)
                        .toggleStyle(.checkbox)
                        .font(.system(size: 10.5))
                        .foregroundColor(OmniTheme.textSecondary)

                    if !slStore.dismissedIssueKeys.isEmpty {
                        Button("Reset Dismissed") {
                            slStore.restoreDismissedIssues()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(OmniTheme.highlight)
                        .pointingHandCursor()
                    }
                }
                .padding(12)
                .background(OmniTheme.bgDeep.opacity(0.32))

                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

                if slStore.visibleLogicIssues.isEmpty {
                    VStack(spacing: 8) {
                        Spacer()
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 24))
                            .foregroundColor(OmniTheme.statusSuccess)
                        Text("No Logic Observations")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(OmniTheme.textPrimary)
                        Text("Observations are always optional suggestions, never mandatory locks.")
                            .font(.system(size: 11))
                            .foregroundColor(OmniTheme.textMuted)
                        Spacer()
                    }
                } else {
                    ScrollView {
                        LazyVStack(spacing: 9) {
                            ForEach(slStore.visibleLogicIssues) { issue in
                                logicIssueCard(issue)
                            }
                        }
                        .padding(12)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.56)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var continuityView: some View {
        let snap = slStore.continuitySnapshot
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("CHARACTER STATES & LOCATIONS (\(snap.characterStates.count))")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textPrimary)
                        if snap.characterStates.isEmpty {
                            Text("No character elements tracked yet.")
                                .font(.system(size: 11))
                                .foregroundColor(OmniTheme.textMuted)
                        } else {
                            ForEach(snap.characterStates) { ch in
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(ch.name)
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(OmniTheme.textPrimary)
                                    Text("Location: \(ch.locationName) · Goal: \(ch.goalSummary)")
                                        .font(.system(size: 10.5))
                                        .foregroundColor(OmniTheme.textSecondary)
                                    Text("Knowledge: \(ch.knownNotes)")
                                        .font(.system(size: 10))
                                        .foregroundColor(OmniTheme.textMuted)
                                }
                                .padding(9)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.5)))
                            }
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .obsidianGlassPanel(cornerRadius: 14, fillOpacity: 0.56)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("OBJECTS & MECHANISMS (\(snap.objectStates.count))")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textPrimary)
                        if snap.objectStates.isEmpty {
                            Text("No objects or mechanisms tracked yet.")
                                .font(.system(size: 11))
                                .foregroundColor(OmniTheme.textMuted)
                        } else {
                            ForEach(snap.objectStates) { obj in
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(obj.name)
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(OmniTheme.textPrimary)
                                    Text("Location: \(obj.locationName) · Used/Controlled By: \(obj.ownerOrUser)")
                                        .font(.system(size: 10.5))
                                        .foregroundColor(OmniTheme.textSecondary)
                                }
                                .padding(9)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.5)))
                            }
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .obsidianGlassPanel(cornerRadius: 14, fillOpacity: 0.56)
                }

                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("OPEN CONFLICTS (\(snap.openConflicts.count))")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.crimson)
                        ForEach(snap.openConflicts) { cf in
                            Text("• \(cf.name)")
                                .font(.system(size: 11))
                                .foregroundColor(OmniTheme.textSecondary)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .obsidianGlassPanel(cornerRadius: 14, fillOpacity: 0.56)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("TIMELINE / OUTLINE SEQUENCE (\(snap.timelineElements.count))")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(hex: "#38BDF8"))
                        ForEach(Array(snap.timelineElements.enumerated()), id: \.element.id) { idx, item in
                            Text("\(idx + 1). [\(item.outlineSection)] \(item.name)")
                                .font(.system(size: 11))
                                .foregroundColor(OmniTheme.textSecondary)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .obsidianGlassPanel(cornerRadius: 14, fillOpacity: 0.56)
                }
            }
            .padding(4)
        }
    }

    private var historyView: some View {
        VStack(spacing: 0) {
            HStack {
                Text("GENERATION HISTORY & FAVORITES (\(slStore.generationHistory.count))")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textPrimary)
                Spacer()
                Button("Clear Non-Favorites") {
                    slStore.clearGenerationHistory(keepFavorites: true)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(OmniTheme.crimson)
                .pointingHandCursor()
            }
            .padding(12)
            .background(OmniTheme.bgDeep.opacity(0.32))

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            if slStore.generationHistory.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Text("No Generation History Yet")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)
                    Text("Rolls from Premise Roulette and suggestions from Structure Builder are logged here cleanly for reuse or anti-repetition tracking.")
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textMuted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 420)
                    Spacer()
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(slStore.generationHistory) { rec in
                            HStack(alignment: .top, spacing: 8) {
                                Button {
                                    slStore.toggleHistoryFavorite(rec)
                                } label: {
                                    Image(systemName: rec.isFavorite ? "star.fill" : "star")
                                        .font(.system(size: 11.5))
                                        .foregroundColor(rec.isFavorite ? OmniTheme.statusWarning : OmniTheme.textMuted)
                                }
                                .buttonStyle(.plain)

                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text("\(rec.engineSource) · \(rec.modeName)")
                                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                            .foregroundColor(OmniTheme.highlight)
                                        if let seed = rec.seed {
                                            Text("Seed #\(seed % 100_000)")
                                                .font(.system(size: 9, design: .monospaced))
                                                .foregroundColor(OmniTheme.textMuted)
                                        }
                                    }
                                    Text(rec.outputTitle)
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(OmniTheme.textPrimary)
                                    Text(rec.outputDetail)
                                        .font(.system(size: 11))
                                        .foregroundColor(OmniTheme.textSecondary)
                                        .lineLimit(3)
                                }
                                Spacer()
                            }
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.5)))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))
                        }
                    }
                    .padding(12)
                }
            }
        }
        .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.56)
    }

    private var relationshipComposer: some View {
        let active = slStore.elements.filter { $0.status != .rejected }

        return VStack(spacing: 7) {
            HStack(spacing: 6) {
                Picker("Source", selection: $relSourceId) {
                    Text("Source…").tag("")
                    ForEach(active) { el in Text(el.name).tag(el.id) }
                }
                .labelsHidden()

                Picker("Relation", selection: $relType) {
                    ForEach(SLRelationshipType.allCases) { rt in Text(rt.displayLabel).tag(rt) }
                }
                .labelsHidden()
                .frame(width: 120)

                Picker("Target", selection: $relTargetId) {
                    Text("Target…").tag("")
                    ForEach(active) { el in Text(el.name).tag(el.id) }
                }
                .labelsHidden()
            }

            HStack(spacing: 6) {
                if relType == .custom {
                    TextField("Custom relation verb…", text: $relCustomLabel)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.7)))
                }
                Spacer()
                Button("Add Link") {
                    slStore.addRelationship(
                        sourceId: relSourceId,
                        targetId: relTargetId,
                        type: relType,
                        customLabel: relCustomLabel
                    )
                    relSourceId = ""
                    relTargetId = ""
                    relCustomLabel = ""
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
                .disabled(relSourceId.isEmpty || relTargetId.isEmpty || relSourceId == relTargetId)
            }
        }
    }

    private func relationshipRow(_ rel: SLRelationship) -> some View {
        let src = slStore.elements.first(where: { $0.id == rel.sourceElementId })?.name ?? "?"
        let dst = slStore.elements.first(where: { $0.id == rel.targetElementId })?.name ?? "?"

        return HStack(spacing: 8) {
            Text(src)
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(OmniTheme.textPrimary)
            Text("—\(rel.displayRelationName)→")
                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                .foregroundColor(OmniTheme.highlight)
            Text(dst)
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(OmniTheme.textPrimary)

            Spacer()

            Button {
                slStore.deleteRelationship(rel)
            } label: {
                OmniIcon(.trash, size: 11, color: OmniTheme.textMuted)
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))
    }

    private func logicIssueCard(_ issue: SLLogicIssue) -> some View {
        let tint = issue.isElevated ? OmniTheme.statusWarning : Color(hex: "#38BDF8")

        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Text(issue.type.rawValue.uppercased())
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundColor(tint)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(tint.opacity(0.15)))

                Spacer()

                if !slStore.dismissedIssueKeys.contains(issue.id) {
                    Button("Dismiss") {
                        slStore.dismissLogicIssue(issue)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(OmniTheme.textMuted)
                    .pointingHandCursor()
                }
            }

            Text(issue.title)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(OmniTheme.textPrimary)

            Text(issue.detail)
                .font(.system(size: 11))
                .foregroundColor(OmniTheme.textSecondary)

            VStack(alignment: .leading, spacing: 4) {
                Text("POSSIBLE NEXT STEPS:")
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)

                ForEach(issue.suggestedSteps, id: \.self) { step in
                    HStack(spacing: 6) {
                        Text("• \(step)")
                            .font(.system(size: 10.5))
                            .foregroundColor(OmniTheme.textSecondary)
                        Spacer()
                        Button("+ Branch") {
                            slStore.addSuggestedStepFromIssue(issue, step: step)
                            navState.selectSLTab(.brainstorm)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(OmniTheme.highlight)
                        .pointingHandCursor()
                    }
                }
            }
        }
        .padding(11)
        .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.bgDeep.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(tint.opacity(0.35), lineWidth: 0.9))
        .onTapGesture {
            if let firstId = issue.relatedElementIds.first {
                slStore.selectedElementId = firstId
            }
        }
    }
}
