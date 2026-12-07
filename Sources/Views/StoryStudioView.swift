import SwiftUI
import UniformTypeIdentifiers

public struct StoryStudioView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    public let w3Store: Workspace3Store?

    @State private var pendingApplyTemplate: StoryTemplateDocument? = nil
    @State private var collapsedChapterIds: Set<String> = []
    @State private var preClickAllChaptersCollapsed: Bool? = nil
    @State private var lastChapterHeaderClickAt: Date = .distantPast
    @State private var showNewChapterField: Bool = false
    @State private var newChapterTitle: String = ""
    @State private var addingBeatForChapterId: String? = nil
    @State private var newBeatTitle: String = ""
    @State private var isDropTargeted: Bool = false

    // Bottom Vault Drawer filter state
    @State private var drawerSearch: String = ""
    @State private var drawerUnusedOnly: Bool = true
    @State private var drawerCharacterId: String? = nil
    @State private var drawerFilterTags: Set<String> = []
    @State private var showDrawerTagPicker: Bool = false

    // Smooth beat drag-to-reorder state
    @State private var draggingBeatId: String? = nil
    @State private var draggingBeatChapterId: String? = nil
    @State private var dragBeatStartIndex: Int = 0
    @State private var dragBeatCurrentIndex: Int = 0
    @State private var dragBeatOffsetY: CGFloat = 0
    @State private var measuredBeatRowHeight: CGFloat = 28

    public init(vaultStore: VaultStore, navState: NavigationState, w3Store: Workspace3Store? = nil) {
        self.vaultStore = vaultStore
        self.navState = navState
        self.w3Store = w3Store
    }

    public var body: some View {
        ZStack {
            Group {
                switch navState.activeSubTab.id {
                case "story.overview":
                    StoryOverviewView(vaultStore: vaultStore, navState: navState, w3Store: w3Store)
                case "story.templates":
                    templatesGalleryView
                case "story.chapters":
                    chaptersWorkbenchView
                case "story.board":
                    StoryBoardView(vaultStore: vaultStore, navState: navState, w3Store: w3Store)
                default:
                    WorkspaceCanvasView(navState: navState, vaultStore: vaultStore)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)

            // Isolated hidden sheet hosts to ensure reliable macOS modal transitions
            Color.clear
                .frame(width: 0, height: 0)
                .sheet(item: $vaultStore.blockedTemplateValidation) { state in
                    StoryTemplateBlockedSheet(vaultStore: vaultStore, navState: navState, state: state)
                }
            Color.clear
                .frame(width: 0, height: 0)
                .sheet(item: $vaultStore.disambiguationTemplateValidation) { state in
                    StoryTemplateDisambiguationSheet(vaultStore: vaultStore, navState: navState, state: state)
                }
            Color.clear
                .frame(width: 0, height: 0)
                .sheet(item: $vaultStore.pendingImportedTemplateChoice) { choice in
                    StoryTemplateImportActionSheet(vaultStore: vaultStore, navState: navState, choice: choice)
                }
        }
        .alert(
            "Replace Current Story Chapters?",
            isPresented: Binding(
                get: { pendingApplyTemplate != nil },
                set: { if !$0 { pendingApplyTemplate = nil } }
            ),
            presenting: pendingApplyTemplate
        ) { doc in
            Button("Replace Story", role: .destructive) {
                pendingApplyTemplate = nil
                if vaultStore.requestTemplateAction(doc, action: .replace) {
                    navState.openSubTab("story.chapters", in: .story)
                }
            }
            Button("Cancel", role: .cancel) {
                pendingApplyTemplate = nil
            }
        } message: { doc in
            Text("Replacing with '\(doc.template.name)' will overwrite the existing chapters, beats, beat placements, and story quotas in this project (your Vault images remain untouched).")
        }
    }

    // MARK: - Templates Gallery (`story.templates`)

    private var templatesGalleryView: some View {
        let templates = vaultStore.availableStoryTemplates

        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                OmniIcon(.storyTemplate, size: 14, color: OmniTheme.highlight, hasGlow: true)

                Text("STORY TEMPLATES (\(templates.count))")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1.4)
                    .foregroundColor(OmniTheme.textPrimary)

                Spacer()

                Button {
                    vaultStore.exportCurrentStoryAsTemplateJSON()
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.externalLink, size: 11, color: OmniTheme.textPrimary)
                        Text("Export Story as Template JSON…")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgCard.opacity(0.65)))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Button {
                    vaultStore.importStoryTemplateJSON()
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.plus, size: 11, color: .white)
                        Text("Import JSON Template…")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgDeep.opacity(0.65)))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.highlight.opacity(0.5), lineWidth: 1.0))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 320, maximum: 480), spacing: 14)], spacing: 14) {
                    ForEach(templates) { doc in
                        templateCard(doc)
                    }
                }
                .padding(16)
            }
        }
    }

    private func templateCard(_ doc: StoryTemplateDocument) -> some View {
        let totalBeats = doc.sections.reduce(0) { $0 + max(1, ($1.beats ?? []).count) }
        let pages = doc.template.recommendedPageCount ?? 60
        let isCustom = vaultStore.isCustomTemplate(doc)
        let validation = vaultStore.validateStoryTemplate(doc)
        let requiredCharsCount = doc.requiredCharacterCount
        let totalQuotaCount = doc.totalQuotaRuleCount

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(doc.template.name)
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)
                        .lineLimit(2)

                    Text(doc.template.description)
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textSecondary)
                        .lineLimit(3)
                }

                Spacer(minLength: 6)

                HStack(spacing: 6) {
                    if let category = doc.template.category {
                        Text(category.uppercased())
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.highlight)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(OmniTheme.burgundy.opacity(0.55)))
                    }

                    if isCustom {
                        Button {
                            vaultStore.deleteCustomTemplate(doc)
                        } label: {
                            OmniIcon(.trash, size: 11, color: OmniTheme.textMuted)
                                .frame(width: 22, height: 22)
                                .background(Circle().fill(OmniTheme.bgCard.opacity(0.65)))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .help("Remove imported custom template from gallery")
                    }
                }
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 6)], alignment: .leading, spacing: 6) {
                metaPill("\(doc.sections.count) Chapters")
                metaPill("\(totalBeats) Beats")
                metaPill("\(pages) Pages")

                if requiredCharsCount > 0 {
                    if validation.missingOrInsufficientCount > 0 {
                        statusPill(
                            "\(requiredCharsCount) Cast (\(validation.missingOrInsufficientCount) Missing)",
                            tint: OmniTheme.highlight
                        )
                    } else if validation.ambiguousCharacterCount > 0 {
                        statusPill(
                            "\(requiredCharsCount) Cast (Pick Match)",
                            tint: OmniTheme.statusWarning
                        )
                    } else {
                        statusPill(
                            "\(requiredCharsCount) Cast ✓",
                            tint: OmniTheme.statusSuccess
                        )
                    }
                }

                if totalQuotaCount > 0 {
                    if !validation.tagIssues.isEmpty || !validation.ruleIssues.isEmpty {
                        statusPill(
                            "\(totalQuotaCount) Quotas (Invalid)",
                            tint: OmniTheme.highlight
                        )
                    } else {
                        statusPill(
                            "\(totalQuotaCount) Quotas",
                            tint: Color(hex: "#789BC8")
                        )
                    }
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(doc.sections.sorted { $0.order < $1.order }.prefix(6)) { sec in
                        HStack(spacing: 5) {
                            Circle()
                                .fill(Color(hex: sec.color))
                                .frame(width: 7, height: 7)
                            Text(sec.name)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(OmniTheme.textSecondary)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.6)))
                    }
                }
            }

            let hasExistingStory = !vaultStore.storyChapters.isEmpty || !vaultStore.storyPlacements.isEmpty

            HStack(spacing: 8) {
                Spacer()

                if hasExistingStory {
                    Button {
                        if validation.hasHardErrors {
                            vaultStore.blockedTemplateValidation = PendingTemplateValidationState(
                                document: doc,
                                action: .replace,
                                report: validation
                            )
                        } else {
                            pendingApplyTemplate = doc
                        }
                    } label: {
                        HStack(spacing: 5) {
                            OmniIcon(.refresh, size: 11, color: OmniTheme.statusWarning)
                            Text("Replace")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(OmniTheme.textPrimary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.75)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.statusWarning.opacity(0.55), lineWidth: 1.0))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .help("Replace existing Story structure & quotas with this template")

                    Button {
                        if vaultStore.appendTemplate(doc) {
                            navState.openSubTab("story.chapters", in: .story)
                        }
                    } label: {
                        HStack(spacing: 5) {
                            OmniIcon(.plus, size: 11, color: .white)
                            Text("Append")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.highlight.opacity(0.7), lineWidth: 1.0))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .help("Add this template's chapters, beats & quotas to the bottom of your existing Story")
                } else {
                    Button {
                        if vaultStore.applyTemplate(doc) {
                            navState.openSubTab("story.chapters", in: .story)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            OmniIcon(.check, size: 11, color: .white)
                            Text("Apply to Project")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.highlight.opacity(0.7), lineWidth: 1.0))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(OmniTheme.bgDeep.opacity(0.58)))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(validation.hasHardErrors ? OmniTheme.highlight.opacity(0.5) : OmniTheme.borderSubtle, lineWidth: 1.0)
        )
    }

    private func metaPill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundColor(OmniTheme.textPrimary)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(OmniTheme.bgCard.opacity(0.75)))
            .overlay(Capsule().stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
    }

    private func statusPill(_ text: String, tint: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundColor(tint)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(tint.opacity(0.15)))
            .overlay(Capsule().stroke(tint.opacity(0.45), lineWidth: 0.8))
    }

    // MARK: - Chapters & Beats 2-Pane Workbench + Bottom Vault Drawer (`story.chapters`)

    @ViewBuilder
    private var chaptersWorkbenchView: some View {
        if vaultStore.storyChapters.isEmpty {
            emptyChaptersState
        } else {
            HStack(spacing: 0) {
                chaptersTreePane

                Rectangle()
                    .fill(OmniTheme.borderSubtle)
                    .frame(width: 1)

                VStack(spacing: 0) {
                    beatBoardUpperStage

                    if vaultStore.isStoryVaultDrawerOpen {
                        let drawerCardW = vaultStore.storyDrawerThumbnailSize
                        Rectangle()
                            .fill(OmniTheme.borderSubtle)
                            .frame(height: 1)

                        bottomVaultDrawer
                            .frame(height: max(226, drawerCardW * 1.5 + 114))
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var emptyChaptersState: some View {
        VStack(spacing: 16) {
            Spacer()
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(OmniTheme.burgundy.opacity(0.45))
                    .frame(width: 64, height: 64)
                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 1.0))
                OmniIcon(.storyTemplate, size: 26, color: OmniTheme.highlight, hasGlow: true)
            }
            Text("No Story Chapters Yet")
                .font(.system(size: 19, weight: .semibold, design: .rounded))
                .foregroundColor(OmniTheme.textPrimary)
            Text("Choose a pre-built Story Template (like Industrial Bureaucratic Comedy or 3-Act) or create your first custom Chapter.")
                .font(.system(size: 12.5))
                .foregroundColor(OmniTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 440)

            HStack(spacing: 10) {
                Button {
                    navState.openSubTab("story.templates", in: .story)
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.storyTemplate, size: 12, color: .white)
                        Text("Choose Story Template")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Button {
                    vaultStore.createChapter(title: "Chapter 1")
                } label: {
                    Text("+ Create Chapter 1")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.bgDeep.opacity(0.65)))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Left Tree Pane

    private var chaptersTreePane: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text("CHAPTERS & BEATS")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textSecondary)

                Spacer()

                Button {
                    showNewChapterField.toggle()
                } label: {
                    HStack(spacing: 3) {
                        OmniIcon(.plus, size: 10, color: OmniTheme.highlight)
                        Text("Chapter")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(OmniTheme.highlight)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.6)))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
            .padding(12)

            if showNewChapterField {
                HStack(spacing: 6) {
                    TextField("Chapter title…", text: $newChapterTitle)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.75)))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.9))
                        .onSubmit {
                            submitNewChapter()
                        }
                    Button("Add") {
                        submitNewChapter()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
                    .pointingHandCursor()
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
            }

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(Array(vaultStore.storyChapters.enumerated()), id: \.element.id) { idx, chapter in
                        chapterTreeSection(chapter: chapter, index: idx)
                    }
                }
                .padding(10)
            }
        }
        .frame(width: 272)
        .background(OmniTheme.bgDeep.opacity(0.28))
    }

    private func chapterTreeSection(chapter: StoryChapter, index: Int) -> some View {
        let isCollapsed = collapsedChapterIds.contains(chapter.id)
        let beats = vaultStore.beats(forChapterId: chapter.id)
        let placedTotal = vaultStore.placementCount(forChapterId: chapter.id)
        let isChapterSelected = vaultStore.selectedChapter?.id == chapter.id

        return VStack(spacing: 4) {
            HStack(spacing: 7) {
                HStack(spacing: 7) {
                    Image(systemName: isCollapsed ? "chevron.right" : "chevron.down")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(OmniTheme.textMuted)
                        .frame(width: 12)

                    Circle()
                        .fill(Color(hex: chapter.colorHex))
                        .frame(width: 8, height: 8)

                    Text(chapter.title)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(isChapterSelected ? .white : OmniTheme.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    let chFinished = vaultStore.finishedCount(forChapterId: chapter.id)
                    if placedTotal > 0 && chFinished == placedTotal {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundColor(OmniTheme.statusSuccess)
                    }

                    if navState.isStudioWorkspace, let w3Store {
                        W3ChapterTreeGuardrailBadge(w3Store: w3Store, chapter: chapter, placedCount: placedTotal)
                    }

                    Text("\(placedTotal)/\(chapter.targetPages)p")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(placedTotal > 0 ? OmniTheme.statusSuccess : OmniTheme.textMuted)
                }
                .contentShape(Rectangle())
                .pointingHandCursor()
                .omniHelpOverlay(
                    title: chapter.title,
                    detail: "Click to expand or collapse beats · Double-click to expand or collapse all chapters",
                    systemImage: "list.bullet.indent"
                )
                .onTapGesture(count: 2) {
                    toggleAllChaptersCollapsed()
                }
                .onTapGesture(count: 1) {
                    handleChapterHeaderSingleClick(chapter: chapter, beats: beats)
                }

                Button {
                    addingBeatForChapterId = (addingBeatForChapterId == chapter.id) ? nil : chapter.id
                    newBeatTitle = ""
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(OmniTheme.highlight)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help("Add Beat to Chapter")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 8).fill(isChapterSelected ? OmniTheme.burgundy.opacity(0.32) : OmniTheme.bgDeep.opacity(0.45)))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(isChapterSelected ? OmniTheme.highlight.opacity(0.35) : OmniTheme.borderSubtle, lineWidth: 0.8))

            if addingBeatForChapterId == chapter.id {
                HStack(spacing: 6) {
                    TextField("New Beat title…", text: $newBeatTitle)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.75)))
                        .onSubmit {
                            submitNewBeat(chapterId: chapter.id)
                        }
                    Button("Add") {
                        submitNewBeat(chapterId: chapter.id)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
                }
                .padding(.leading, 18)
            }

            if !isCollapsed {
                let beatOrder = beats.map(\.id)
                VStack(spacing: 3) {
                    ForEach(beats) { beat in
                        beatTreeRow(beat: beat, chapterId: chapter.id, beatOrder: beatOrder)
                    }
                }
                .padding(.leading, 14)
            }
        }
    }

    private func handleChapterHeaderSingleClick(chapter: StoryChapter, beats: [StoryBeat]) {
        let allChapterIds = Set(vaultStore.storyChapters.map(\.id))
        preClickAllChaptersCollapsed = !allChapterIds.isEmpty && allChapterIds.isSubset(of: collapsedChapterIds)
        lastChapterHeaderClickAt = Date()

        if vaultStore.selectedChapter?.id != chapter.id {
            vaultStore.selectedChapterId = chapter.id
            vaultStore.selectedBeatId = beats.first?.id
            vaultStore.selectedPlacementId = nil
        }

        withAnimation(.smooth(duration: 0.16)) {
            if collapsedChapterIds.contains(chapter.id) {
                collapsedChapterIds.remove(chapter.id)
            } else {
                collapsedChapterIds.insert(chapter.id)
            }
        }
    }

    private func toggleAllChaptersCollapsed() {
        let allChapterIds = Set(vaultStore.storyChapters.map(\.id))
        guard !allChapterIds.isEmpty else { return }

        let wasAllCollapsed: Bool
        if Date().timeIntervalSince(lastChapterHeaderClickAt) < 0.6 {
            wasAllCollapsed = preClickAllChaptersCollapsed ?? allChapterIds.isSubset(of: collapsedChapterIds)
        } else {
            wasAllCollapsed = allChapterIds.isSubset(of: collapsedChapterIds)
        }
        preClickAllChaptersCollapsed = nil

        withAnimation(.smooth(duration: 0.18)) {
            if wasAllCollapsed {
                collapsedChapterIds.removeAll()
            } else {
                collapsedChapterIds = allChapterIds
            }
        }
    }

    private func beatTreeRow(beat: StoryBeat, chapterId: String, beatOrder: [String]) -> some View {
        let isBeatActive = vaultStore.selectedBeat?.id == beat.id
        let isDragging = draggingBeatId == beat.id
        let beatCount = vaultStore.placements(forBeatId: beat.id).count
        let bgFill: Color = isDragging
            ? OmniTheme.burgundy.opacity(0.88)
            : (isBeatActive ? OmniTheme.burgundy.opacity(0.65) : Color.clear)
        let strokeColor: Color = isDragging
            ? OmniTheme.highlight
            : (isBeatActive ? OmniTheme.highlight.opacity(0.6) : Color.clear)

        return HStack(spacing: 6) {
            Circle()
                .fill(isDragging || isBeatActive ? OmniTheme.highlight : OmniTheme.textMuted.opacity(0.5))
                .frame(width: 5, height: 5)

            Text(beat.title)
                .font(.system(size: 11.5, weight: (isBeatActive || isDragging) ? .semibold : .regular))
                .foregroundColor((isBeatActive || isDragging) ? .white : OmniTheme.textSecondary)
                .lineLimit(1)

            Spacer()

            if beatCount > 0 {
                let beatFinished = vaultStore.finishedCount(forBeatId: beat.id)
                if beatFinished == beatCount {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 10))
                        .foregroundColor(OmniTheme.statusSuccess)
                }

                Text("\(beatCount)")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor((isBeatActive || isDragging) ? .white : OmniTheme.highlight)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(Capsule().fill((isBeatActive || isDragging) ? OmniTheme.highlight.opacity(0.5) : OmniTheme.bgDeep.opacity(0.65)))
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(beatRowHeightReader)
        .background(RoundedRectangle(cornerRadius: 7).fill(bgFill))
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(strokeColor, lineWidth: isDragging ? 1.3 : 0.9))
        .contentShape(RoundedRectangle(cornerRadius: 7))
        .scaleEffect(isDragging ? 1.02 : 1.0)
        .shadow(color: isDragging ? Color.black.opacity(0.45) : Color.clear, radius: isDragging ? 8 : 0, y: isDragging ? 4 : 0)
        .animation(.easeOut(duration: 0.14), value: isDragging)
        .offset(y: isDragging ? dragBeatOffsetY : 0)
        .zIndex(isDragging ? 10 : 0)
        .animation(isDragging ? nil : .spring(response: 0.24, dampingFraction: 0.84), value: beatOrder)
        .onTapGesture {
            vaultStore.selectedChapterId = chapterId
            vaultStore.selectedBeatId = beat.id
            vaultStore.selectedPlacementId = nil
        }
        .gesture(beatDragGesture(for: beat, inChapterId: chapterId))
        .pointingHandCursor()
    }

    private var beatRowHeightReader: some View {
        GeometryReader { proxy in
            Color.clear
                .onAppear {
                    let h = proxy.size.height
                    if h > 10 && abs(h - measuredBeatRowHeight) > 0.5 {
                        measuredBeatRowHeight = h
                    }
                }
        }
    }

    private func beatDragGesture(for beat: StoryBeat, inChapterId chapterId: String) -> some Gesture {
        let rowStep = measuredBeatRowHeight + 3.0
        return DragGesture(minimumDistance: 5, coordinateSpace: .global)
            .onChanged { value in
                let liveBeats = vaultStore.beats(forChapterId: chapterId)
                guard liveBeats.count > 1 else { return }

                if draggingBeatId == nil {
                    guard let startIdx = liveBeats.firstIndex(where: { $0.id == beat.id }) else { return }
                    draggingBeatId = beat.id
                    draggingBeatChapterId = chapterId
                    dragBeatStartIndex = startIdx
                    dragBeatCurrentIndex = startIdx
                    vaultStore.selectedChapterId = chapterId
                    vaultStore.selectedBeatId = beat.id
                    vaultStore.selectedPlacementId = nil
                }

                guard draggingBeatId == beat.id,
                      draggingBeatChapterId == chapterId else { return }

                let currentBeats = vaultStore.beats(forChapterId: chapterId)
                let targetIdx = min(
                    max(dragBeatStartIndex + Int((value.translation.height / rowStep).rounded()), 0),
                    currentBeats.count - 1
                )
                if targetIdx != dragBeatCurrentIndex {
                    vaultStore.moveBeatInMemory(
                        chapterId: chapterId,
                        fromIndex: dragBeatCurrentIndex,
                        toIndex: targetIdx
                    )
                    dragBeatCurrentIndex = targetIdx
                }

                let slotDelta = CGFloat(dragBeatCurrentIndex - dragBeatStartIndex) * rowStep
                let rawOffset = value.translation.height - slotDelta
                let minY = -CGFloat(dragBeatCurrentIndex) * rowStep - 6
                let maxY = CGFloat(currentBeats.count - 1 - dragBeatCurrentIndex) * rowStep + 6
                dragBeatOffsetY = min(max(rawOffset, minY), maxY)
            }
            .onEnded { _ in
                guard draggingBeatId == beat.id else { return }
                withAnimation(.spring(response: 0.22, dampingFraction: 0.84)) {
                    dragBeatOffsetY = 0
                    draggingBeatId = nil
                    draggingBeatChapterId = nil
                }
                vaultStore.persistBeatOrder(forChapterId: chapterId)
            }
    }

    // MARK: - Upper Stage (Beat Image Board)

    @ViewBuilder
    private var beatBoardUpperStage: some View {
        if let beat = vaultStore.selectedBeat {
            let chapter = vaultStore.storyChapters.first(where: { $0.id == beat.chapterId })
            let placements = vaultStore.placements(forBeatId: beat.id)

            VStack(spacing: 0) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            if let chapter {
                                Text(chapter.title.uppercased())
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(OmniTheme.highlight)
                                Text("›")
                                    .foregroundColor(OmniTheme.textMuted)
                            }
                            Text(beat.title)
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundColor(OmniTheme.textPrimary)
                        }

                        if !beat.description.isEmpty {
                            Text(beat.description)
                                .font(.system(size: 11.5))
                                .foregroundColor(OmniTheme.textSecondary)
                                .lineLimit(2)
                        }
                    }

                    Spacer()

                    HStack(spacing: 5) {
                        Image(systemName: "square.grid.3x3")
                            .font(.system(size: 10))
                            .foregroundColor(OmniTheme.textMuted)
                        Slider(value: $vaultStore.storyBeatThumbnailSize, in: 90...380, step: 10)
                            .frame(width: 82)
                            .tint(OmniTheme.highlight)
                    }
                    .help("Resize Story page previews (\(Int(vaultStore.storyBeatThumbnailSize)) pt)")

                    Button {
                        vaultStore.openFilePickerForBeat(beat)
                    } label: {
                        HStack(spacing: 5) {
                            OmniIcon(.plus, size: 11, color: .white)
                            Text("Drop / Import Files")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.65)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.9))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()

                    Button {
                        withAnimation(.smooth(duration: 0.2)) {
                            vaultStore.isStoryVaultDrawerOpen.toggle()
                        }
                    } label: {
                        HStack(spacing: 5) {
                            OmniIcon(.vault, size: 11, color: vaultStore.isStoryVaultDrawerOpen ? .white : OmniTheme.highlight)
                            Text("Vault Drawer")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundColor(vaultStore.isStoryVaultDrawerOpen ? .white : OmniTheme.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(vaultStore.isStoryVaultDrawerOpen ? OmniTheme.burgundy.opacity(0.8) : OmniTheme.bgDeep.opacity(0.65))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(vaultStore.isStoryVaultDrawerOpen ? OmniTheme.highlight.opacity(0.6) : OmniTheme.borderSubtle, lineWidth: 0.9)
                        )
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

                if navState.isWorkspace3Enhanced, let w3Store {
                    W3BeatHeaderModeStrip(w3Store: w3Store, beat: beat, placedCount: placements.count)
                    Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
                } else if navState.isStudioWorkspace, let w3Store {
                    W1BeatSoftWarningsStrip(w3Store: w3Store, beat: beat)
                }

                if navState.isWorkspace3Enhanced, let w3Store, w3Store.isBeatCandidatesMode {
                    W3BeatCandidatesWorkbenchView(vaultStore: vaultStore, w3Store: w3Store, beat: beat)
                } else {
                    ZStack {
                        if placements.isEmpty {
                            VStack(spacing: 12) {
                                Spacer()
                                if vaultStore.isDroppingToBeat {
                                    ProgressView().tint(OmniTheme.highlight)
                                    Text("Checking Vault duplicates & placing images…")
                                        .font(.system(size: 12.5))
                                        .foregroundColor(OmniTheme.textSecondary)
                                } else {
                                    OmniIcon(.inbox, size: 28, color: isDropTargeted ? OmniTheme.highlight : OmniTheme.textMuted)
                                    Text("Drop images here or click an asset in the Vault Drawer below")
                                        .font(.system(size: 13.5, weight: .medium))
                                        .foregroundColor(OmniTheme.textSecondary)
                                    Text("Existing Vault files are recognized automatically (no duplicates). New files are safely stored in your Managed Vault.")
                                        .font(.system(size: 11))
                                        .foregroundColor(OmniTheme.textMuted)
                                        .multilineTextAlignment(.center)
                                        .frame(maxWidth: 440)
                                }
                                Spacer()
                            }
                            .padding(24)
                        } else {
                            let cardMin = vaultStore.storyBeatThumbnailSize
                            let cardMax = cardMin + min(60, max(24, cardMin * 0.28))
                            let gridSpacing: CGFloat = cardMin < 125 ? 8 : 12

                            ScrollView {
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: cardMin, maximum: cardMax), spacing: gridSpacing)], spacing: gridSpacing) {
                                    ForEach(Array(placements.enumerated()), id: \.element.id) { idx, placement in
                                        if let asset = vaultStore.asset(forId: placement.assetId) {
                                            beatPlacementCard(
                                                placement: placement,
                                                asset: asset,
                                                index: idx,
                                                total: placements.count
                                            )
                                        }
                                    }
                                }
                                .padding(14)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(isDropTargeted ? OmniTheme.highlight : Color.clear, lineWidth: 2.0)
                            .padding(6)
                    )
                    .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                        handleBeatDrop(providers: providers, beat: beat)
                    }
                }
            }
        } else {
            Spacer()
        }
    }

    private func beatPlacementCard(
        placement: StoryPlacement,
        asset: VaultAsset,
        index: Int,
        total: Int
    ) -> some View {
        let isSelected = vaultStore.selectedPlacementId == placement.id
        let useCount = vaultStore.placementCount(forAssetId: asset.id)
        let isCompact = vaultStore.storyBeatThumbnailSize < 125
        let decodeMaxPx: CGFloat = vaultStore.storyBeatThumbnailSize > 240 ? 1080 : 640
        let circleSize: CGFloat = isCompact ? 16 : 20
        let arrowW: CGFloat = isCompact ? 18 : 22
        let arrowH: CGFloat = isCompact ? 18 : 20

        return VStack(alignment: .leading, spacing: isCompact ? 4 : 6) {
            ComicPageThumbnailView(
                cacheKey: asset.id,
                fileURL: asset.fileURL,
                maxPixelSize: decodeMaxPx,
                cornerRadius: 9
            )
            .overlay(alignment: .topLeading) {
                HStack(spacing: isCompact ? 3 : 5) {
                    Text(String(format: "#%02d", index + 1))
                        .font(.system(size: isCompact ? 8 : 9.5, weight: .heavy, design: .monospaced))
                        .foregroundColor(.white)
                        .padding(.horizontal, isCompact ? 4 : 6)
                        .padding(.vertical, isCompact ? 2 : 2.5)
                        .background(Capsule().fill(Color.black.opacity(0.75)))

                    if useCount > 1 {
                        Text("\(useCount)×")
                            .font(.system(size: isCompact ? 8 : 9, weight: .heavy, design: .monospaced))
                            .foregroundColor(.black)
                            .padding(.horizontal, isCompact ? 4 : 5)
                            .padding(.vertical, isCompact ? 1.5 : 2)
                            .background(Capsule().fill(OmniTheme.statusWarning))
                    }

                    if asset.isFinished {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: isCompact ? 11 : 13, weight: .bold))
                            .foregroundColor(OmniTheme.statusSuccess)
                            .background(Circle().fill(Color.black.opacity(0.75)))
                            .help("Finished ✓")
                    }

                    let trimmedNotes = placement.notes.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmedNotes.isEmpty {
                        Image(systemName: "text.bubble.fill")
                            .font(.system(size: isCompact ? 8.5 : 10.5, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: circleSize, height: circleSize)
                            .background(Circle().fill(OmniTheme.highlight.opacity(0.92)))
                            .omniHelpOverlay(
                                title: "Speech Bubbles & Notes",
                                detail: trimmedNotes,
                                systemImage: "text.bubble.fill"
                            )
                    }

                    Spacer()

                    Button {
                        vaultStore.removePlacement(placement)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: isCompact ? 8 : 9, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: circleSize, height: circleSize)
                            .background(Circle().fill(Color.black.opacity(0.75)))
                    }
                    .buttonStyle(.plain)
                    .help("Remove from Beat")
                }
                .padding(isCompact ? 4 : 6)
            }

            Text(asset.filename)
                .font(.system(size: isCompact ? 10 : 11, weight: .semibold))
                .foregroundColor(OmniTheme.textPrimary)
                .lineLimit(1)

            HStack(spacing: isCompact ? 4 : 6) {
                Button {
                    vaultStore.movePlacement(placement, delta: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: isCompact ? 8.5 : 9.5, weight: .bold))
                        .foregroundColor(index > 0 ? OmniTheme.textPrimary : OmniTheme.textMuted.opacity(0.35))
                        .frame(width: arrowW, height: arrowH)
                        .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.bgCard.opacity(0.7)))
                }
                .buttonStyle(.plain)
                .disabled(index == 0)

                Button {
                    vaultStore.movePlacement(placement, delta: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: isCompact ? 8.5 : 9.5, weight: .bold))
                        .foregroundColor(index < total - 1 ? OmniTheme.textPrimary : OmniTheme.textMuted.opacity(0.35))
                        .frame(width: arrowW, height: arrowH)
                        .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.bgCard.opacity(0.7)))
                }
                .buttonStyle(.plain)
                .disabled(index >= total - 1)

                Spacer()

                if !isCompact, let charName = vaultStore.characterName(for: asset.characterId) {
                    Text(charName)
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundColor(OmniTheme.highlight)
                        .lineLimit(1)
                }
            }
        }
        .padding(isCompact ? 5 : 7)
        .background(RoundedRectangle(cornerRadius: 11).fill(isSelected ? OmniTheme.burgundy.opacity(0.45) : OmniTheme.bgDeep.opacity(0.55)))
        .overlay(
            RoundedRectangle(cornerRadius: 11)
                .stroke(
                    isSelected ? OmniTheme.highlight : (asset.isFinished ? OmniTheme.statusSuccess.opacity(0.7) : OmniTheme.borderSubtle),
                    lineWidth: isSelected ? 1.6 : (asset.isFinished ? 1.2 : 1.0)
                )
        )
        .onTapGesture(count: 2) {
            vaultStore.quickLookAsset = asset
        }
        .onTapGesture {
            vaultStore.selectedPlacementId = placement.id
        }
        .onDrag {
            NSItemProvider(object: asset.fileURL as NSURL)
        }
        .contextMenu {
            Button(asset.isFinished ? "Reopen (Unfinished)" : "Mark Finished ✓") {
                vaultStore.toggleAssetFinished(asset)
            }
            Divider()
            Button("Quick Look") {
                vaultStore.quickLookAsset = asset
            }
            Button(vaultStore.externalEditorButtonTitle) {
                vaultStore.editAssetInAffinity(asset)
            }
            Button("Replace Image File…") {
                vaultStore.openReplaceFilePicker(for: asset)
            }
            Button("Reveal in Finder") {
                vaultStore.revealInFinder(asset.fileURL)
            }
            Divider()
            Button("Remove from Beat", role: .destructive) {
                vaultStore.removePlacement(placement)
            }
        }
        .pointingHandCursor()
    }

    // MARK: - Toggleable Bottom Vault Drawer

    private var drawerFilteredAssets: [VaultAsset] {
        let q = drawerSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return vaultStore.assets.filter { asset in
            if drawerUnusedOnly && asset.isInStory { return false }
            if let cid = drawerCharacterId, !asset.containsCharacter(cid) { return false }
            if !drawerFilterTags.isEmpty {
                let tagSet = Set(asset.tags.map { $0.lowercased() })
                for req in drawerFilterTags where !tagSet.contains(req.lowercased()) {
                    return false
                }
            }
            if !q.isEmpty {
                let charName = vaultStore.characterName(for: asset.characterId)?.lowercased() ?? ""
                let coStarHit = asset.secondaryCharacterIds.contains { secId in
                    (vaultStore.characterName(for: secId)?.lowercased() ?? "").contains(q)
                }
                let hit = asset.filename.lowercased().contains(q)
                    || charName.contains(q)
                    || coStarHit
                    || asset.tags.contains { $0.lowercased().contains(q) }
                    || (asset.prompt ?? "").lowercased().contains(q)
                if !hit { return false }
            }
            return true
        }
    }

    private var bottomVaultDrawer: some View {
        let drawerAssets = drawerFilteredAssets
        let currentBeat = vaultStore.selectedBeat
        let currentBeatAssetIds = Set((currentBeat.map { vaultStore.placements(forBeatId: $0.id) } ?? []).map(\.assetId))

        return VStack(spacing: 0) {
            HStack(spacing: 8) {
                OmniIcon(.vault, size: 11, color: OmniTheme.highlight)
                Text("VAULT DRAWER")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(OmniTheme.textSecondary)

                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 10.5))
                        .foregroundColor(OmniTheme.textMuted)
                    TextField("Search Vault…", text: $drawerSearch)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textPrimary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .frame(width: 190)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                Toggle("Unused only", isOn: $drawerUnusedOnly)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(OmniTheme.textSecondary)

                Menu {
                    Button("All Characters") { drawerCharacterId = nil }
                    Divider()
                    ForEach(vaultStore.characters) { char in
                        Button(char.name) { drawerCharacterId = char.id }
                    }
                } label: {
                    Text(vaultStore.characterName(for: drawerCharacterId) ?? "Character")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.6)))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                Button {
                    showDrawerTagPicker.toggle()
                } label: {
                    Text(drawerFilterTags.isEmpty ? "Tags" : "Tags (\(drawerFilterTags.count))")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(drawerFilterTags.isEmpty ? OmniTheme.textPrimary : OmniTheme.highlight)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.6)))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .popover(isPresented: $showDrawerTagPicker) {
                    CategorizedTagPickerView(
                        vaultStore: vaultStore,
                        title: "VAULT DRAWER TAGS",
                        selectedTags: drawerFilterTags,
                        onToggle: { tagName in
                            if let existing = drawerFilterTags.first(where: { $0.caseInsensitiveCompare(tagName) == .orderedSame }) {
                                drawerFilterTags.remove(existing)
                            } else {
                                drawerFilterTags.insert(tagName)
                            }
                        },
                        onCreateCustomTag: nil
                    )
                }

                Spacer()

                HStack(spacing: 4) {
                    Image(systemName: "square.grid.3x3")
                        .font(.system(size: 9.5))
                        .foregroundColor(OmniTheme.textMuted)
                    Slider(value: $vaultStore.storyDrawerThumbnailSize, in: 72...140, step: 8)
                        .frame(width: 64)
                        .tint(OmniTheme.highlight)
                }
                .help("Resize Vault Drawer thumbnails (\(Int(vaultStore.storyDrawerThumbnailSize)) pt)")

                Text("\(drawerAssets.count) images · click to place")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(OmniTheme.bgDeep.opacity(0.35))

            if drawerAssets.isEmpty {
                VStack {
                    Spacer()
                    Text(vaultStore.assets.isEmpty ? "Vault is empty — import images in Triage first." : "No matching Vault images.")
                        .font(.system(size: 12))
                        .foregroundColor(OmniTheme.textMuted)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                let cardW = vaultStore.storyDrawerThumbnailSize
                let cardH = cardW * 1.5
                let drawerDecodePx: CGFloat = cardW > 112 ? 480 : 360
                let isDrawerCompact = cardW < 85

                ScrollView(.horizontal, showsIndicators: true) {
                    LazyHStack(spacing: 10) {
                        ForEach(drawerAssets) { asset in
                            let inCurrentBeat = currentBeatAssetIds.contains(asset.id)
                            let inOtherBeat = !inCurrentBeat && asset.isInStory

                            Button {
                                if let beat = currentBeat {
                                    vaultStore.placeVaultAsset(asset, intoBeat: beat)
                                }
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    ComicPageThumbnailView(
                                        cacheKey: asset.id,
                                        fileURL: asset.fileURL,
                                        maxPixelSize: drawerDecodePx,
                                        cornerRadius: 9
                                    )
                                    .frame(width: cardW, height: cardH)
                                    .overlay(alignment: .topTrailing) {
                                        if inCurrentBeat {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.system(size: isDrawerCompact ? 12 : 14))
                                                .foregroundColor(OmniTheme.statusSuccess)
                                                .background(Circle().fill(Color.black.opacity(0.7)))
                                                .padding(isDrawerCompact ? 3 : 5)
                                        } else if inOtherBeat {
                                            Text("IN STORY")
                                                .font(.system(size: isDrawerCompact ? 6.5 : 8, weight: .heavy, design: .monospaced))
                                                .foregroundColor(.black)
                                                .padding(.horizontal, isDrawerCompact ? 4 : 5)
                                                .padding(.vertical, isDrawerCompact ? 1.5 : 2)
                                                .background(Capsule().fill(OmniTheme.statusWarning))
                                                .padding(isDrawerCompact ? 3 : 5)
                                        }
                                    }

                                    Text(asset.filename)
                                        .font(.system(size: isDrawerCompact ? 9 : 10, weight: .medium))
                                        .foregroundColor(OmniTheme.textPrimary)
                                        .lineLimit(1)
                                        .frame(width: cardW, alignment: .leading)
                                }
                                .padding(6)
                                .background(RoundedRectangle(cornerRadius: 11).fill(OmniTheme.bgDeep.opacity(0.55)))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 11)
                                        .stroke(inCurrentBeat ? OmniTheme.statusSuccess.opacity(0.65) : OmniTheme.borderSubtle, lineWidth: 0.9)
                                )
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }
            }
        }
    }

    // MARK: - Helpers

    private func submitNewChapter() {
        let trimmed = newChapterTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        vaultStore.createChapter(title: trimmed)
        newChapterTitle = ""
        showNewChapterField = false
    }

    private func submitNewBeat(chapterId: String) {
        let trimmed = newBeatTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        vaultStore.createBeat(inChapterId: chapterId, title: trimmed)
        newBeatTitle = ""
        addingBeatForChapterId = nil
    }

    private func handleBeatDrop(providers: [NSItemProvider], beat: StoryBeat) -> Bool {
        let group = DispatchGroup()
        var urls: [URL] = []
        let lock = NSLock()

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
            if !urls.isEmpty {
                vaultStore.dropExternalFiles(urls, ontoBeat: beat)
            }
        }
        return true
    }
}
