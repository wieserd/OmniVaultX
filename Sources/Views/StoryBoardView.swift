import SwiftUI

private let storyBoardColorPalette: [(name: String, hex: String)] = [
    ("Crimson", "#A52338"),
    ("Amber", "#D97706"),
    ("Cobalt", "#2563EB"),
    ("Emerald", "#059669"),
    ("Violet", "#7C3AED"),
    ("Rose", "#DB2777"),
    ("Cyan", "#0891B2"),
    ("Slate", "#64748B")
]

public struct StoryBoardView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    public let w3Store: Workspace3Store?

    @State private var showNewChapterSheetBar: Bool = false
    @State private var newChapterTitle: String = ""
    @State private var newChapterPurpose: String = ""
    @State private var newChapterTargetPages: Int = 10
    @State private var newChapterColorHex: String = "#A52338"
    @State private var pendingDeleteChapter: StoryChapter? = nil

    public init(vaultStore: VaultStore, navState: NavigationState, w3Store: Workspace3Store? = nil) {
        self.vaultStore = vaultStore
        self.navState = navState
        self.w3Store = w3Store
    }

    public var body: some View {
        VStack(spacing: 0) {
            topToolbar

            if showNewChapterSheetBar {
                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
                newChapterComposerBar
            }

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            HStack(spacing: 0) {
                if vaultStore.isStoryScratchpadOpen {
                    StoryBoardScratchpadSidebar(vaultStore: vaultStore)
                    Rectangle().fill(OmniTheme.borderSubtle).frame(width: 1)
                }

                mainWorkspaceContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .alert(
            "Delete Chapter?",
            isPresented: Binding(
                get: { pendingDeleteChapter != nil },
                set: { if !$0 { pendingDeleteChapter = nil } }
            ),
            presenting: pendingDeleteChapter
        ) { chapter in
            Button("Delete Chapter", role: .destructive) {
                pendingDeleteChapter = nil
                vaultStore.deleteChapter(chapter)
            }
            Button("Cancel", role: .cancel) {
                pendingDeleteChapter = nil
            }
        } message: { chapter in
            Text("Removing '\(chapter.title)' will delete its beats and story notes inside this project. Your Vault images remain untouched.")
        }
    }

    // MARK: - Top Toolbar

    private var topToolbar: some View {
        let chapters = vaultStore.storyChapters
        let beats = vaultStore.storyBeats
        let plannedPages = chapters.reduce(0) { $0 + $1.targetPages }
        let beatPages = beats.reduce(0) { $0 + $1.targetPages }

        return HStack(spacing: 12) {
            OmniIcon(.scriptStudio, size: 14, color: OmniTheme.highlight, hasGlow: true)

            VStack(alignment: .leading, spacing: 1) {
                Text("STORY BOARD")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1.4)
                    .foregroundColor(OmniTheme.textPrimary)

                HStack(spacing: 6) {
                    Text("\(chapters.count) Chapters · \(beats.count) Beats · \(plannedPages)p Planned")
                        .font(.system(size: 10.5))
                        .foregroundColor(OmniTheme.textMuted)
                    if !chapters.isEmpty && beatPages != plannedPages {
                        Text("(Beat Sum: \(beatPages)p)")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(OmniTheme.statusWarning)
                    }
                }
            }

            Spacer(minLength: 12)

            OmniSegmentedPicker(
                selection: $vaultStore.storyBoardMode,
                options: StoryBoardViewMode.allCases.map { ($0, $0.rawValue) },
                fontSize: 11,
                compact: true
            )
            .frame(width: 164)

            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    vaultStore.isStoryScratchpadOpen.toggle()
                }
            } label: {
                HStack(spacing: 5) {
                    OmniIcon(.sparkle, size: 11, color: vaultStore.isStoryScratchpadOpen ? OmniTheme.highlight : OmniTheme.textSecondary)
                    Text("Loose Ideas (\(vaultStore.storyScratchpadIdeas.count))")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(vaultStore.isStoryScratchpadOpen ? .white : OmniTheme.textSecondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(vaultStore.isStoryScratchpadOpen ? OmniTheme.burgundy.opacity(0.6) : OmniTheme.bgCard.opacity(0.6))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(vaultStore.isStoryScratchpadOpen ? OmniTheme.highlight.opacity(0.45) : OmniTheme.borderSubtle, lineWidth: 0.9)
                )
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .help("Show or hide the Loose Ideas scratchpad sidebar")

            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    showNewChapterSheetBar.toggle()
                    if showNewChapterSheetBar && newChapterTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        newChapterTitle = "Chapter \(vaultStore.storyChapters.count + 1)"
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    OmniIcon(.plus, size: 10.5, color: .white)
                    Text("Chapter")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .help("Create a new chapter on the Story Board")

            Button {
                vaultStore.exportCurrentStoryAsTemplateJSON()
            } label: {
                HStack(spacing: 5) {
                    OmniIcon(.externalLink, size: 11, color: OmniTheme.textPrimary)
                    Text("Export Template JSON…")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.65)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .disabled(chapters.isEmpty)
            .opacity(chapters.isEmpty ? 0.45 : 1.0)
            .help("Export the current story outline as a reusable JSON template")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .background(OmniTheme.bgDeep.opacity(0.35))
    }

    // MARK: - Inline New Chapter Composer

    private var newChapterComposerBar: some View {
        HStack(spacing: 10) {
            Menu {
                ForEach(storyBoardColorPalette, id: \.hex) { swatch in
                    Button {
                        newChapterColorHex = swatch.hex
                    } label: {
                        Text(swatch.name)
                    }
                }
            } label: {
                Circle()
                    .fill(Color(hex: newChapterColorHex))
                    .frame(width: 14, height: 14)
                    .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 1))
            }
            .menuStyle(.borderlessButton)
            .frame(width: 24)
            .help("Choose chapter color")

            TextField("Chapter title…", text: $newChapterTitle)
                .textFieldStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(width: 220)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.75)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                .onSubmit {
                    submitNewChapter()
                }

            TextField("Short chapter goal or arc purpose (optional)…", text: $newChapterPurpose)
                .textFieldStyle(.plain)
                .font(.system(size: 11.5))
                .foregroundColor(OmniTheme.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.75)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                .onSubmit {
                    submitNewChapter()
                }

            HStack(spacing: 4) {
                Text("Target")
                    .font(.system(size: 10.5))
                    .foregroundColor(OmniTheme.textMuted)
                Stepper(
                    "\(newChapterTargetPages)p",
                    value: $newChapterTargetPages,
                    in: 1...120
                )
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundColor(OmniTheme.textPrimary)
            }

            Button("Create Chapter") {
                submitNewChapter()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
            .pointingHandCursor()
            .disabled(newChapterTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            Button {
                showNewChapterSheetBar = false
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(OmniTheme.textMuted)
                    .padding(6)
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(OmniTheme.bgCard.opacity(0.45))
    }

    // MARK: - Main Workspace Switcher

    @ViewBuilder
    private var mainWorkspaceContent: some View {
        if vaultStore.storyChapters.isEmpty {
            emptyStoryBoardState
        } else {
            switch vaultStore.storyBoardMode {
            case .board:
                boardColumnsCanvas
            case .outline:
                outlineWritingCanvas
            }
        }
    }

    private var emptyStoryBoardState: some View {
        VStack(spacing: 16) {
            Spacer()
            OmniIcon(.scriptStudio, size: 36, color: OmniTheme.highlight, hasGlow: true)

            Text("Start Your Story From Scratch")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(OmniTheme.textPrimary)

            Text("Build chapters and beats using story notes, dialogue ideas, and page counts before generating or importing any artwork. Keep unplaced scenes in Loose Ideas on the left.")
                .font(.system(size: 12.5))
                .foregroundColor(OmniTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 460)

            HStack(spacing: 12) {
                Button {
                    vaultStore.createStoryBoardChapter(
                        title: "Chapter 1",
                        purpose: "",
                        targetPages: 10,
                        colorHex: "#A52338",
                        includeStarterBeat: false
                    )
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.plus, size: 11, color: .white)
                        Text("Create First Chapter")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Button {
                    navState.openSubTab("story.templates", in: .story)
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.storyTemplate, size: 12, color: OmniTheme.textPrimary)
                        Text("Browse Templates →")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgCard.opacity(0.7)))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.borderSubtle, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
            Spacer()
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Board Mode

    private var boardColumnsCanvas: some View {
        ScrollView([.horizontal, .vertical], showsIndicators: true) {
            HStack(alignment: .top, spacing: 14) {
                ForEach(Array(vaultStore.storyChapters.enumerated()), id: \.element.id) { index, chapter in
                    StoryBoardColumnCard(
                        vaultStore: vaultStore,
                        navState: navState,
                        w3Store: w3Store,
                        chapter: chapter,
                        chapterIndex: index,
                        totalChapters: vaultStore.storyChapters.count,
                        onRequestDelete: { pendingDeleteChapter = chapter }
                    )
                }

                addChapterColumnPlaceholder
            }
            .padding(16)
        }
    }

    private var addChapterColumnPlaceholder: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.16)) {
                showNewChapterSheetBar = true
                newChapterTitle = "Chapter \(vaultStore.storyChapters.count + 1)"
            }
        } label: {
            VStack(spacing: 8) {
                OmniIcon(.plus, size: 18, color: OmniTheme.highlight)
                Text("New Chapter")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(OmniTheme.textPrimary)
                Text("Add a chapter column to the board")
                    .font(.system(size: 10.5))
                    .foregroundColor(OmniTheme.textMuted)
                    .multilineTextAlignment(.center)
            }
            .frame(width: 220, height: 150)
            .background(RoundedRectangle(cornerRadius: 12).fill(OmniTheme.bgDeep.opacity(0.32)))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1.1, dash: [5, 4]))
                    .foregroundColor(OmniTheme.borderSubtle)
            )
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    // MARK: - Outline Mode

    private var outlineWritingCanvas: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(Array(vaultStore.storyChapters.enumerated()), id: \.element.id) { index, chapter in
                    StoryBoardOutlineChapterCard(
                        vaultStore: vaultStore,
                        navState: navState,
                        w3Store: w3Store,
                        chapter: chapter,
                        chapterIndex: index,
                        totalChapters: vaultStore.storyChapters.count,
                        onRequestDelete: { pendingDeleteChapter = chapter }
                    )
                }

                Button {
                    vaultStore.createStoryBoardChapter(
                        title: "Chapter \(vaultStore.storyChapters.count + 1)",
                        includeStarterBeat: false
                    )
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.plus, size: 11, color: OmniTheme.highlight)
                        Text("Add New Chapter")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(OmniTheme.textPrimary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.bgCard.opacity(0.45)))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                            .foregroundColor(OmniTheme.borderSubtle)
                    )
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
            .frame(maxWidth: 860)
            .frame(maxWidth: .infinity)
            .padding(20)
        }
    }

    private func submitNewChapter() {
        let trimmed = newChapterTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        vaultStore.createStoryBoardChapter(
            title: trimmed,
            purpose: newChapterPurpose.trimmingCharacters(in: .whitespacesAndNewlines),
            targetPages: newChapterTargetPages,
            colorHex: newChapterColorHex,
            includeStarterBeat: false
        )
        newChapterTitle = ""
        newChapterPurpose = ""
        newChapterTargetPages = 10
        showNewChapterSheetBar = false
    }
}

// MARK: - Loose Ideas Scratchpad Sidebar

private struct StoryBoardScratchpadSidebar: View {
    @ObservedObject var vaultStore: VaultStore

    @State private var newIdeaTitle: String = ""
    @State private var newIdeaNotes: String = ""
    @State private var newIdeaPages: Int = 2

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                OmniIcon(.sparkle, size: 12, color: OmniTheme.highlight)
                Text("LOOSE IDEAS")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(OmniTheme.textPrimary)

                Text("\(vaultStore.storyScratchpadIdeas.count)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(OmniTheme.bgDeep.opacity(0.8)))

                Spacer()

                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        vaultStore.isStoryScratchpadOpen = false
                    }
                } label: {
                    Image(systemName: "sidebar.left")
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textMuted)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help("Hide Loose Ideas sidebar")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)

            VStack(alignment: .leading, spacing: 6) {
                TextField("Scene, beat, or dialogue idea…", text: $newIdeaTitle)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.75)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                    .onSubmit { submitIdea() }

                TextField("Notes (optional)…", text: $newIdeaNotes, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textSecondary)
                    .lineLimit(1...4)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.55)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle.opacity(0.75), lineWidth: 0.8))

                HStack(spacing: 8) {
                    Stepper("Est. \(newIdeaPages)p", value: $newIdeaPages, in: 1...40)
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(OmniTheme.textSecondary)

                    Spacer()

                    Button("Add Idea") {
                        submitIdea()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
                    .pointingHandCursor()
                    .disabled(newIdeaTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .opacity(newIdeaTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.45 : 1.0)
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 10)

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            if vaultStore.storyScratchpadIdeas.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Text("No Loose Ideas Yet")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(OmniTheme.textSecondary)
                    Text("Jot unplaced scenes, dialogue hooks, or twists here. Promote any idea into a chapter beat in one click.")
                        .font(.system(size: 10.5))
                        .foregroundColor(OmniTheme.textMuted)
                        .multilineTextAlignment(.center)
                    Spacer()
                }
                .padding(16)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(vaultStore.storyScratchpadIdeas) { idea in
                            StoryBoardIdeaCard(vaultStore: vaultStore, idea: idea)
                        }
                    }
                    .padding(10)
                }
            }
        }
        .frame(width: 288)
        .background(OmniTheme.bgDeep.opacity(0.32))
    }

    private func submitIdea() {
        let trimmed = newIdeaTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        vaultStore.createScratchpadIdea(title: trimmed, notes: newIdeaNotes, estimatedPages: newIdeaPages)
        newIdeaTitle = ""
        newIdeaNotes = ""
        newIdeaPages = 2
    }
}

private struct StoryBoardIdeaCard: View {
    @ObservedObject var vaultStore: VaultStore
    let idea: StoryScratchpadIdea

    @State private var titleDraft: String
    @State private var notesDraft: String
    @State private var pagesDraft: Int
    @State private var isExpanded: Bool = false
    @FocusState private var isTitleFocused: Bool

    init(vaultStore: VaultStore, idea: StoryScratchpadIdea) {
        self.vaultStore = vaultStore
        self.idea = idea
        _titleDraft = State(initialValue: idea.title)
        _notesDraft = State(initialValue: idea.notes)
        _pagesDraft = State(initialValue: idea.estimatedPages)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                TextField("Idea title", text: $titleDraft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(OmniTheme.textPrimary)
                    .focused($isTitleFocused)
                    .onSubmit { commitChanges() }

                Text("\(pagesDraft)p")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.highlight)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(OmniTheme.burgundy.opacity(0.45)))

                Button {
                    withAnimation(.easeInOut(duration: 0.14)) {
                        isExpanded.toggle()
                    }
                    if !isExpanded { commitChanges() }
                } label: {
                    Image(systemName: isExpanded ? "chevron.up" : "pencil")
                        .font(.system(size: 9.5))
                        .foregroundColor(OmniTheme.textMuted)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help(isExpanded ? "Collapse & Save" : "Edit idea notes")
            }

            if isExpanded {
                TextEditor(text: $notesDraft)
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textSecondary)
                    .scrollContentBackground(.hidden)
                    .frame(height: 68)
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.75)))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                HStack(spacing: 6) {
                    Stepper("\(pagesDraft)p", value: $pagesDraft, in: 1...40)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(OmniTheme.textSecondary)
                        .onChange(of: pagesDraft) { _, _ in commitChanges() }

                    Spacer()

                    Button("Save") {
                        commitChanges()
                        isExpanded = false
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.redGradient))
                    .pointingHandCursor()
                }
            } else if !idea.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(idea.notes)
                    .font(.system(size: 10.5))
                    .foregroundColor(OmniTheme.textSecondary)
                    .lineLimit(3)
            }

            HStack(spacing: 6) {
                Menu {
                    if vaultStore.storyChapters.isEmpty {
                        Text("Create a chapter first")
                    } else {
                        ForEach(Array(vaultStore.storyChapters.enumerated()), id: \.element.id) { idx, ch in
                            Button("Ch \(idx + 1): \(ch.title)") {
                                commitChanges()
                                vaultStore.promoteScratchpadIdea(idea, toChapterId: ch.id)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.right.circle.fill")
                            .font(.system(size: 10))
                        Text("Promote to Chapter")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundColor(vaultStore.storyChapters.isEmpty ? OmniTheme.textMuted : OmniTheme.textPrimary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.75)))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))
                }
                .menuStyle(.borderlessButton)
                .disabled(vaultStore.storyChapters.isEmpty)

                Spacer()

                Button {
                    vaultStore.deleteScratchpadIdea(idea)
                } label: {
                    OmniIcon(.trash, size: 11, color: OmniTheme.textMuted)
                        .padding(4)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help("Delete idea")
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgCard.opacity(0.72)))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
        .onChange(of: isTitleFocused) { _, focused in
            if !focused { commitChanges() }
        }
        .onChange(of: idea) { _, latest in
            titleDraft = latest.title
            notesDraft = latest.notes
            pagesDraft = latest.estimatedPages
        }
        .onDisappear {
            commitChanges()
        }
    }

    private func commitChanges() {
        let cleanTitle = titleDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = cleanTitle.isEmpty ? idea.title : cleanTitle
        let clampedPages = max(1, pagesDraft)
        guard finalTitle != idea.title || notesDraft != idea.notes || clampedPages != idea.estimatedPages else {
            return
        }
        var updated = idea
        updated.title = finalTitle
        updated.notes = notesDraft
        updated.estimatedPages = clampedPages
        vaultStore.updateScratchpadIdea(updated, silent: true)
    }
}

// MARK: - Board Mode Chapter Column

private struct StoryBoardColumnCard: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    let w3Store: Workspace3Store?
    let chapter: StoryChapter
    let chapterIndex: Int
    let totalChapters: Int
    let onRequestDelete: () -> Void

    @State private var titleDraft: String
    @State private var purposeDraft: String
    @State private var dialogueDraft: String
    @State private var targetPagesDraft: Int
    @State private var isEditingChapterNotes: Bool = false
    @State private var newBeatTitle: String = ""
    @State private var newBeatPages: Int = 2
    @FocusState private var isTitleFocused: Bool

    init(
        vaultStore: VaultStore,
        navState: NavigationState,
        w3Store: Workspace3Store?,
        chapter: StoryChapter,
        chapterIndex: Int,
        totalChapters: Int,
        onRequestDelete: @escaping () -> Void
    ) {
        self.vaultStore = vaultStore
        self.navState = navState
        self.w3Store = w3Store
        self.chapter = chapter
        self.chapterIndex = chapterIndex
        self.totalChapters = totalChapters
        self.onRequestDelete = onRequestDelete
        _titleDraft = State(initialValue: chapter.title)
        _purposeDraft = State(initialValue: chapter.purpose)
        _dialogueDraft = State(initialValue: chapter.dialogueIdeas)
        _targetPagesDraft = State(initialValue: chapter.targetPages)
    }

    var body: some View {
        let beats = vaultStore.beats(forChapterId: chapter.id)
        let beatPagesSum = beats.reduce(0) { $0 + $1.targetPages }
        let placedTotal = vaultStore.placementCount(forChapterId: chapter.id)
        let isSelectedChapter = vaultStore.selectedChapterId == chapter.id

        VStack(alignment: .leading, spacing: 0) {
            // Column Header
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Menu {
                        ForEach(storyBoardColorPalette, id: \.hex) { swatch in
                            Button(swatch.name) {
                                var updated = chapter
                                updated.colorHex = swatch.hex
                                vaultStore.updateChapter(updated, silent: true)
                            }
                        }
                    } label: {
                        Circle()
                            .fill(Color(hex: chapter.colorHex))
                            .frame(width: 11, height: 11)
                            .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 0.8))
                    }
                    .menuStyle(.borderlessButton)
                    .frame(width: 16)
                    .help("Change chapter color")

                    Text("CH \(chapterIndex + 1)")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)

                    TextField("Chapter title", text: $titleDraft)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)
                        .focused($isTitleFocused)
                        .onSubmit { commitChapterDraft() }

                    if navState.isStudioWorkspace, let w3Store {
                        W3ChapterTreeGuardrailBadge(w3Store: w3Store, chapter: chapter, placedCount: placedTotal)
                    }
                }

                // Controls Row
                HStack(spacing: 6) {
                    Button {
                        vaultStore.moveChapter(chapter, delta: -1)
                    } label: {
                        Image(systemName: "arrow.left")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(chapterIndex > 0 ? OmniTheme.textSecondary : OmniTheme.textMuted.opacity(0.4))
                            .padding(4)
                            .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.bgDeep.opacity(0.6)))
                    }
                    .buttonStyle(.plain)
                    .disabled(chapterIndex == 0)
                    .help("Move chapter left")

                    Button {
                        vaultStore.moveChapter(chapter, delta: 1)
                    } label: {
                        Image(systemName: "arrow.right")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(chapterIndex < totalChapters - 1 ? OmniTheme.textSecondary : OmniTheme.textMuted.opacity(0.4))
                            .padding(4)
                            .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.bgDeep.opacity(0.6)))
                    }
                    .buttonStyle(.plain)
                    .disabled(chapterIndex >= totalChapters - 1)
                    .help("Move chapter right")

                    Button {
                        withAnimation(.easeInOut(duration: 0.14)) {
                            isEditingChapterNotes.toggle()
                        }
                        if !isEditingChapterNotes { commitChapterDraft() }
                    } label: {
                        Text(isEditingChapterNotes ? "Done Notes" : "Notes & Dialogue")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(isEditingChapterNotes ? .white : OmniTheme.textSecondary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3.5)
                            .background(RoundedRectangle(cornerRadius: 5).fill(isEditingChapterNotes ? OmniTheme.burgundy.opacity(0.7) : OmniTheme.bgDeep.opacity(0.6)))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()

                    Spacer()

                    if placedTotal > 0 {
                        Text("\(placedTotal) imgs")
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundColor(OmniTheme.statusSuccess)
                    }

                    Button {
                        onRequestDelete()
                    } label: {
                        OmniIcon(.trash, size: 11, color: OmniTheme.textMuted)
                            .padding(4)
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .help("Delete chapter")
                }

                // Target & Beat-Sum Pacing Row
                HStack(spacing: 6) {
                    Stepper("Target \(targetPagesDraft)p", value: $targetPagesDraft, in: 1...120)
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(OmniTheme.textSecondary)
                        .onChange(of: targetPagesDraft) { _, _ in commitChapterDraft() }

                    Spacer()

                    Text("Beats: \(beatPagesSum)p")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(beatPagesSum == targetPagesDraft ? OmniTheme.statusSuccess : OmniTheme.textSecondary)

                    if beatPagesSum > 0 && beatPagesSum != targetPagesDraft {
                        Button("Sync") {
                            vaultStore.syncChapterTargetToBeatSum(chapter)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(OmniTheme.highlight)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2.5)
                        .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.burgundy.opacity(0.35)))
                        .pointingHandCursor()
                        .help("Set chapter target pages to match the sum of its beats (\(beatPagesSum)p)")
                    }
                }

                if isEditingChapterNotes {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("CHAPTER PURPOSE / ARC")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)
                        TextEditor(text: $purposeDraft)
                            .font(.system(size: 11))
                            .foregroundColor(OmniTheme.textPrimary)
                            .scrollContentBackground(.hidden)
                            .frame(height: 54)
                            .padding(5)
                            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.75)))
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))

                        Text("DIALOGUE IDEAS")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)
                        TextEditor(text: $dialogueDraft)
                            .font(.system(size: 11))
                            .foregroundColor(OmniTheme.textPrimary)
                            .scrollContentBackground(.hidden)
                            .frame(height: 54)
                            .padding(5)
                            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.75)))
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))

                        Button("Save Chapter Notes") {
                            commitChapterDraft()
                            isEditingChapterNotes = false
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.redGradient))
                        .pointingHandCursor()
                    }
                    .padding(.top, 2)
                } else if !chapter.purpose.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(chapter.purpose)
                        .font(.system(size: 10.5))
                        .foregroundColor(OmniTheme.textSecondary)
                        .lineLimit(2)
                }
            }
            .padding(12)
            .background(OmniTheme.bgCard.opacity(0.75))
            .contentShape(Rectangle())
            .onTapGesture {
                vaultStore.selectedChapterId = chapter.id
                if let currentBeat = vaultStore.selectedBeat, currentBeat.chapterId != chapter.id {
                    vaultStore.selectedBeatId = beats.first?.id
                }
                vaultStore.selectedPlacementId = nil
            }

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            // Beat Cards List
            VStack(spacing: 8) {
                if beats.isEmpty {
                    Text("No beats yet. Add your first scene beat below or promote one from Loose Ideas.")
                        .font(.system(size: 10.5))
                        .foregroundColor(OmniTheme.textMuted)
                        .multilineTextAlignment(.center)
                        .padding(.vertical, 14)
                        .padding(.horizontal, 8)
                } else {
                    ForEach(Array(beats.enumerated()), id: \.element.id) { idx, beat in
                        StoryBoardBeatCard(
                            vaultStore: vaultStore,
                            navState: navState,
                            beat: beat,
                            beatIndex: idx,
                            totalBeatsInChapter: beats.count
                        )
                    }
                }
            }
            .padding(10)

            Rectangle().fill(OmniTheme.borderSubtle.opacity(0.7)).frame(height: 1)

            // Quick Add Beat Footer
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    TextField("Add beat title…", text: $newBeatTitle)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.75)))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))
                        .onSubmit { submitBeat() }

                    Stepper("\(newBeatPages)p", value: $newBeatPages, in: 1...40)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(OmniTheme.textSecondary)
                        .fixedSize()
                }

                Button {
                    submitBeat()
                } label: {
                    HStack(spacing: 4) {
                        OmniIcon(.plus, size: 10, color: .white)
                        Text("Add Beat")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .disabled(newBeatTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(newBeatTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.45 : 1.0)
            }
            .padding(10)
            .background(OmniTheme.bgDeep.opacity(0.42))
        }
        .frame(width: 316)
        .background(RoundedRectangle(cornerRadius: 12).fill(OmniTheme.bgDeep.opacity(0.55)))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isSelectedChapter ? Color(hex: chapter.colorHex).opacity(0.65) : OmniTheme.borderSubtle, lineWidth: isSelectedChapter ? 1.4 : 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .onChange(of: isTitleFocused) { _, focused in
            if !focused { commitChapterDraft() }
        }
        .onChange(of: chapter) { _, latest in
            titleDraft = latest.title
            purposeDraft = latest.purpose
            dialogueDraft = latest.dialogueIdeas
            targetPagesDraft = latest.targetPages
        }
        .onDisappear {
            commitChapterDraft()
        }
    }

    private func submitBeat() {
        let trimmed = newBeatTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        vaultStore.createStoryBoardBeat(
            inChapterId: chapter.id,
            title: trimmed,
            targetPages: newBeatPages
        )
        newBeatTitle = ""
        newBeatPages = 2
    }

    private func commitChapterDraft() {
        let cleanTitle = titleDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = cleanTitle.isEmpty ? chapter.title : cleanTitle
        let clampedPages = max(1, targetPagesDraft)
        guard finalTitle != chapter.title
                || purposeDraft != chapter.purpose
                || dialogueDraft != chapter.dialogueIdeas
                || clampedPages != chapter.targetPages else {
            return
        }
        var updated = chapter
        updated.title = finalTitle
        updated.purpose = purposeDraft
        updated.dialogueIdeas = dialogueDraft
        updated.targetPages = clampedPages
        vaultStore.updateChapter(updated, silent: true)
    }
}

// MARK: - Board Mode Beat Card

private struct StoryBoardBeatCard: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    let beat: StoryBeat
    let beatIndex: Int
    let totalBeatsInChapter: Int

    @State private var titleDraft: String
    @State private var descriptionDraft: String
    @State private var pagesDraft: Int
    @State private var isEditing: Bool = false
    @FocusState private var isTitleFocused: Bool

    init(
        vaultStore: VaultStore,
        navState: NavigationState,
        beat: StoryBeat,
        beatIndex: Int,
        totalBeatsInChapter: Int
    ) {
        self.vaultStore = vaultStore
        self.navState = navState
        self.beat = beat
        self.beatIndex = beatIndex
        self.totalBeatsInChapter = totalBeatsInChapter
        _titleDraft = State(initialValue: beat.title)
        _descriptionDraft = State(initialValue: beat.description)
        _pagesDraft = State(initialValue: beat.targetPages)
    }

    var body: some View {
        let isSelected = vaultStore.selectedBeatId == beat.id
        let otherChapters = vaultStore.storyChapters.filter { $0.id != beat.chapterId }

        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Text("B\(beatIndex + 1)")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(isSelected ? OmniTheme.highlight : OmniTheme.textMuted)

                TextField("Beat title", text: $titleDraft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(OmniTheme.textPrimary)
                    .focused($isTitleFocused)
                    .onSubmit { commitBeatDraft() }

                Text("\(pagesDraft)p")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(OmniTheme.bgDeep.opacity(0.85)))

                Button {
                    withAnimation(.easeInOut(duration: 0.14)) {
                        isEditing.toggle()
                    }
                    if !isEditing { commitBeatDraft() }
                } label: {
                    Image(systemName: isEditing ? "chevron.up" : "pencil")
                        .font(.system(size: 9.5))
                        .foregroundColor(OmniTheme.textMuted)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help(isEditing ? "Collapse editor" : "Edit beat notes & page count")
            }

            if isEditing {
                TextEditor(text: $descriptionDraft)
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textSecondary)
                    .scrollContentBackground(.hidden)
                    .frame(height: 76)
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.75)))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))

                HStack(spacing: 8) {
                    Stepper("Pages: \(pagesDraft)p", value: $pagesDraft, in: 1...60)
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(OmniTheme.textSecondary)
                        .onChange(of: pagesDraft) { _, _ in commitBeatDraft() }

                    Spacer()

                    Button("Save") {
                        commitBeatDraft()
                        isEditing = false
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.redGradient))
                    .pointingHandCursor()
                }
            } else {
                let cleanDesc = beat.description.trimmingCharacters(in: .whitespacesAndNewlines)
                Text(cleanDesc.isEmpty ? "No story notes yet — click pencil to jot scene details." : cleanDesc)
                    .font(.system(size: 10.5))
                    .foregroundColor(cleanDesc.isEmpty ? OmniTheme.textMuted.opacity(0.8) : OmniTheme.textSecondary)
                    .lineLimit(3)
            }

            // Card Footer Controls
            HStack(spacing: 6) {
                Button {
                    vaultStore.moveBeat(beat, delta: -1)
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(beatIndex > 0 ? OmniTheme.textSecondary : OmniTheme.textMuted.opacity(0.35))
                        .padding(3.5)
                        .background(RoundedRectangle(cornerRadius: 4).fill(OmniTheme.bgDeep.opacity(0.6)))
                }
                .buttonStyle(.plain)
                .disabled(beatIndex == 0)
                .help("Move beat up")

                Button {
                    vaultStore.moveBeat(beat, delta: 1)
                } label: {
                    Image(systemName: "arrow.down")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(beatIndex < totalBeatsInChapter - 1 ? OmniTheme.textSecondary : OmniTheme.textMuted.opacity(0.35))
                        .padding(3.5)
                        .background(RoundedRectangle(cornerRadius: 4).fill(OmniTheme.bgDeep.opacity(0.6)))
                }
                .buttonStyle(.plain)
                .disabled(beatIndex >= totalBeatsInChapter - 1)
                .help("Move beat down")

                if !otherChapters.isEmpty {
                    Menu {
                        ForEach(otherChapters) { targetCh in
                            Button(targetCh.title) {
                                commitBeatDraft()
                                vaultStore.moveBeat(beat, toChapterId: targetCh.id)
                            }
                        }
                    } label: {
                        Text("Move…")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textSecondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 4).fill(OmniTheme.bgDeep.opacity(0.6)))
                    }
                    .menuStyle(.borderlessButton)
                    .help("Move beat to another chapter")
                }

                Spacer()

                Button("Chapters →") {
                    commitBeatDraft()
                    vaultStore.selectedChapterId = beat.chapterId
                    vaultStore.selectedBeatId = beat.id
                    vaultStore.selectedPlacementId = nil
                    navState.openSubTab("story.chapters", in: .story)
                }
                .buttonStyle(.plain)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundColor(OmniTheme.highlight)
                .pointingHandCursor()
                .help("Open this beat in the Chapters image workspace")

                Button {
                    vaultStore.deleteBeat(beat)
                } label: {
                    OmniIcon(.trash, size: 10.5, color: OmniTheme.textMuted)
                        .padding(3)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help("Delete beat")
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 9).fill(isSelected ? OmniTheme.burgundy.opacity(0.32) : OmniTheme.bgCard.opacity(0.72)))
        .overlay(
            RoundedRectangle(cornerRadius: 9)
                .stroke(isSelected ? OmniTheme.highlight.opacity(0.6) : OmniTheme.borderSubtle, lineWidth: isSelected ? 1.2 : 0.8)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            vaultStore.selectedChapterId = beat.chapterId
            vaultStore.selectedBeatId = beat.id
            vaultStore.selectedPlacementId = nil
        }
        .onChange(of: isTitleFocused) { _, focused in
            if !focused { commitBeatDraft() }
        }
        .onChange(of: beat) { _, latest in
            titleDraft = latest.title
            descriptionDraft = latest.description
            pagesDraft = latest.targetPages
        }
        .onDisappear {
            commitBeatDraft()
        }
    }

    private func commitBeatDraft() {
        let cleanTitle = titleDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = cleanTitle.isEmpty ? beat.title : cleanTitle
        let clampedPages = max(1, pagesDraft)
        guard finalTitle != beat.title
                || descriptionDraft != beat.description
                || clampedPages != beat.targetPages else {
            return
        }
        var updated = beat
        updated.title = finalTitle
        updated.description = descriptionDraft
        updated.targetPages = clampedPages
        vaultStore.updateBeat(updated, silent: true)
    }
}

// MARK: - Outline Mode Chapter & Beat Editors

private struct StoryBoardOutlineChapterCard: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    let w3Store: Workspace3Store?
    let chapter: StoryChapter
    let chapterIndex: Int
    let totalChapters: Int
    let onRequestDelete: () -> Void

    @State private var titleDraft: String
    @State private var purposeDraft: String
    @State private var dialogueDraft: String
    @State private var targetPagesDraft: Int
    @State private var newBeatTitle: String = ""
    @State private var newBeatPages: Int = 2
    @FocusState private var isFieldFocused: Bool

    init(
        vaultStore: VaultStore,
        navState: NavigationState,
        w3Store: Workspace3Store?,
        chapter: StoryChapter,
        chapterIndex: Int,
        totalChapters: Int,
        onRequestDelete: @escaping () -> Void
    ) {
        self.vaultStore = vaultStore
        self.navState = navState
        self.w3Store = w3Store
        self.chapter = chapter
        self.chapterIndex = chapterIndex
        self.totalChapters = totalChapters
        self.onRequestDelete = onRequestDelete
        _titleDraft = State(initialValue: chapter.title)
        _purposeDraft = State(initialValue: chapter.purpose)
        _dialogueDraft = State(initialValue: chapter.dialogueIdeas)
        _targetPagesDraft = State(initialValue: chapter.targetPages)
    }

    var body: some View {
        let beats = vaultStore.beats(forChapterId: chapter.id)
        let beatPagesSum = beats.reduce(0) { $0 + $1.targetPages }
        let placedTotal = vaultStore.placementCount(forChapterId: chapter.id)

        VStack(alignment: .leading, spacing: 12) {
            // Chapter Document Header
            HStack(spacing: 10) {
                Menu {
                    ForEach(storyBoardColorPalette, id: \.hex) { swatch in
                        Button(swatch.name) {
                            var updated = chapter
                            updated.colorHex = swatch.hex
                            vaultStore.updateChapter(updated, silent: true)
                        }
                    }
                } label: {
                    Circle()
                        .fill(Color(hex: chapter.colorHex))
                        .frame(width: 12, height: 12)
                        .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 0.9))
                }
                .menuStyle(.borderlessButton)
                .frame(width: 18)

                Text("CHAPTER \(chapterIndex + 1)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)

                TextField("Chapter title", text: $titleDraft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(OmniTheme.textPrimary)
                    .focused($isFieldFocused)
                    .onSubmit { commitChapterDraft() }

                if navState.isStudioWorkspace, let w3Store {
                    W3ChapterTreeGuardrailBadge(w3Store: w3Store, chapter: chapter, placedCount: placedTotal)
                }

                Spacer()

                Stepper("Target: \(targetPagesDraft)p", value: $targetPagesDraft, in: 1...120)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(OmniTheme.textSecondary)
                    .onChange(of: targetPagesDraft) { _, _ in commitChapterDraft() }

                Text("Beats: \(beatPagesSum)p")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundColor(beatPagesSum == targetPagesDraft ? OmniTheme.statusSuccess : OmniTheme.textSecondary)

                if beatPagesSum > 0 && beatPagesSum != targetPagesDraft {
                    Button("Sync Target") {
                        vaultStore.syncChapterTargetToBeatSum(chapter)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(OmniTheme.highlight)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.burgundy.opacity(0.35)))
                    .pointingHandCursor()
                }

                Button {
                    vaultStore.moveChapter(chapter, delta: -1)
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(chapterIndex > 0 ? OmniTheme.textSecondary : OmniTheme.textMuted.opacity(0.35))
                        .padding(5)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.65)))
                }
                .buttonStyle(.plain)
                .disabled(chapterIndex == 0)

                Button {
                    vaultStore.moveChapter(chapter, delta: 1)
                } label: {
                    Image(systemName: "arrow.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(chapterIndex < totalChapters - 1 ? OmniTheme.textSecondary : OmniTheme.textMuted.opacity(0.35))
                        .padding(5)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.65)))
                }
                .buttonStyle(.plain)
                .disabled(chapterIndex >= totalChapters - 1)

                Button {
                    onRequestDelete()
                } label: {
                    OmniIcon(.trash, size: 12, color: OmniTheme.textMuted)
                        .padding(5)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }

            // Chapter Purpose & Dialogue Notes Editors
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("CHAPTER PURPOSE / ARC GOAL")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                    TextEditor(text: $purposeDraft)
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textPrimary)
                        .scrollContentBackground(.hidden)
                        .frame(height: 68)
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.65)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("DIALOGUE IDEAS & KEY LINES")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                    TextEditor(text: $dialogueDraft)
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textPrimary)
                        .scrollContentBackground(.hidden)
                        .frame(height: 68)
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.65)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                }
            }

            if purposeDraft != chapter.purpose || dialogueDraft != chapter.dialogueIdeas || titleDraft != chapter.title {
                HStack {
                    Spacer()
                    Button("Save Chapter Notes") {
                        commitChapterDraft()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
                    .pointingHandCursor()
                }
            }

            Rectangle().fill(OmniTheme.borderSubtle.opacity(0.75)).frame(height: 1)

            // Beats Outline List
            VStack(spacing: 10) {
                if beats.isEmpty {
                    Text("No beats in this chapter yet.")
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textMuted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ForEach(Array(beats.enumerated()), id: \.element.id) { idx, beat in
                        StoryBoardOutlineBeatRow(
                            vaultStore: vaultStore,
                            navState: navState,
                            beat: beat,
                            beatIndex: idx,
                            totalBeatsInChapter: beats.count
                        )
                    }
                }
            }

            // Inline Add Beat Row
            HStack(spacing: 8) {
                TextField("Add a new beat to \(chapter.title)…", text: $newBeatTitle)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.7)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                    .onSubmit { submitBeat() }

                Stepper("\(newBeatPages)p", value: $newBeatPages, in: 1...40)
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(OmniTheme.textSecondary)

                Button {
                    submitBeat()
                } label: {
                    HStack(spacing: 4) {
                        OmniIcon(.plus, size: 10, color: .white)
                        Text("Add Beat")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .disabled(newBeatTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(newBeatTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.45 : 1.0)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14).fill(OmniTheme.bgCard.opacity(0.55)))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(vaultStore.selectedChapterId == chapter.id ? Color(hex: chapter.colorHex).opacity(0.55) : OmniTheme.borderSubtle, lineWidth: 1)
        )
        .onChange(of: isFieldFocused) { _, focused in
            if !focused { commitChapterDraft() }
        }
        .onChange(of: chapter) { _, latest in
            titleDraft = latest.title
            purposeDraft = latest.purpose
            dialogueDraft = latest.dialogueIdeas
            targetPagesDraft = latest.targetPages
        }
        .onDisappear {
            commitChapterDraft()
        }
    }

    private func submitBeat() {
        let trimmed = newBeatTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        vaultStore.createStoryBoardBeat(
            inChapterId: chapter.id,
            title: trimmed,
            targetPages: newBeatPages
        )
        newBeatTitle = ""
        newBeatPages = 2
    }

    private func commitChapterDraft() {
        let cleanTitle = titleDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = cleanTitle.isEmpty ? chapter.title : cleanTitle
        let clampedPages = max(1, targetPagesDraft)
        guard finalTitle != chapter.title
                || purposeDraft != chapter.purpose
                || dialogueDraft != chapter.dialogueIdeas
                || clampedPages != chapter.targetPages else {
            return
        }
        var updated = chapter
        updated.title = finalTitle
        updated.purpose = purposeDraft
        updated.dialogueIdeas = dialogueDraft
        updated.targetPages = clampedPages
        vaultStore.updateChapter(updated, silent: true)
    }
}

private struct StoryBoardOutlineBeatRow: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    let beat: StoryBeat
    let beatIndex: Int
    let totalBeatsInChapter: Int

    @State private var titleDraft: String
    @State private var descriptionDraft: String
    @State private var pagesDraft: Int
    @FocusState private var isTitleFocused: Bool

    init(
        vaultStore: VaultStore,
        navState: NavigationState,
        beat: StoryBeat,
        beatIndex: Int,
        totalBeatsInChapter: Int
    ) {
        self.vaultStore = vaultStore
        self.navState = navState
        self.beat = beat
        self.beatIndex = beatIndex
        self.totalBeatsInChapter = totalBeatsInChapter
        _titleDraft = State(initialValue: beat.title)
        _descriptionDraft = State(initialValue: beat.description)
        _pagesDraft = State(initialValue: beat.targetPages)
    }

    var body: some View {
        let isSelected = vaultStore.selectedBeatId == beat.id
        let otherChapters = vaultStore.storyChapters.filter { $0.id != beat.chapterId }

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("Beat \(beatIndex + 1)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(isSelected ? OmniTheme.highlight : OmniTheme.textMuted)
                    .frame(width: 48, alignment: .leading)

                TextField("Beat title", text: $titleDraft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(OmniTheme.textPrimary)
                    .focused($isTitleFocused)
                    .onSubmit { commitBeatDraft() }

                Stepper("\(pagesDraft)p", value: $pagesDraft, in: 1...60)
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(OmniTheme.textSecondary)
                    .onChange(of: pagesDraft) { _, _ in commitBeatDraft() }

                Button {
                    vaultStore.moveBeat(beat, delta: -1)
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(beatIndex > 0 ? OmniTheme.textSecondary : OmniTheme.textMuted.opacity(0.35))
                        .padding(4)
                        .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.bgDeep.opacity(0.65)))
                }
                .buttonStyle(.plain)
                .disabled(beatIndex == 0)

                Button {
                    vaultStore.moveBeat(beat, delta: 1)
                } label: {
                    Image(systemName: "arrow.down")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(beatIndex < totalBeatsInChapter - 1 ? OmniTheme.textSecondary : OmniTheme.textMuted.opacity(0.35))
                        .padding(4)
                        .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.bgDeep.opacity(0.65)))
                }
                .buttonStyle(.plain)
                .disabled(beatIndex >= totalBeatsInChapter - 1)

                if !otherChapters.isEmpty {
                    Menu {
                        ForEach(otherChapters) { targetCh in
                            Button(targetCh.title) {
                                commitBeatDraft()
                                vaultStore.moveBeat(beat, toChapterId: targetCh.id)
                            }
                        }
                    } label: {
                        Text("Move to Chapter…")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(OmniTheme.textSecondary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.bgDeep.opacity(0.65)))
                    }
                    .menuStyle(.borderlessButton)
                }

                Button("Chapters →") {
                    commitBeatDraft()
                    vaultStore.selectedChapterId = beat.chapterId
                    vaultStore.selectedBeatId = beat.id
                    vaultStore.selectedPlacementId = nil
                    navState.openSubTab("story.chapters", in: .story)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(OmniTheme.highlight)
                .pointingHandCursor()

                Button {
                    vaultStore.deleteBeat(beat)
                } label: {
                    OmniIcon(.trash, size: 11, color: OmniTheme.textMuted)
                        .padding(4)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("SCENE NOTES & BEAT SUMMARY")
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)

                TextEditor(text: $descriptionDraft)
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textSecondary)
                    .scrollContentBackground(.hidden)
                    .frame(height: 64)
                    .padding(7)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))
            }

            if descriptionDraft != beat.description || titleDraft != beat.title {
                HStack {
                    Spacer()
                    Button("Save Beat Notes") {
                        commitBeatDraft()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.redGradient))
                    .pointingHandCursor()
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(isSelected ? OmniTheme.burgundy.opacity(0.24) : OmniTheme.bgDeep.opacity(0.45)))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(isSelected ? OmniTheme.highlight.opacity(0.55) : OmniTheme.borderSubtle.opacity(0.85), lineWidth: isSelected ? 1.1 : 0.8)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            vaultStore.selectedChapterId = beat.chapterId
            vaultStore.selectedBeatId = beat.id
            vaultStore.selectedPlacementId = nil
        }
        .onChange(of: isTitleFocused) { _, focused in
            if !focused { commitBeatDraft() }
        }
        .onChange(of: beat) { _, latest in
            titleDraft = latest.title
            descriptionDraft = latest.description
            pagesDraft = latest.targetPages
        }
        .onDisappear {
            commitBeatDraft()
        }
    }

    private func commitBeatDraft() {
        let cleanTitle = titleDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = cleanTitle.isEmpty ? beat.title : cleanTitle
        let clampedPages = max(1, pagesDraft)
        guard finalTitle != beat.title
                || descriptionDraft != beat.description
                || clampedPages != beat.targetPages else {
            return
        }
        var updated = beat
        updated.title = finalTitle
        updated.description = descriptionDraft
        updated.targetPages = clampedPages
        vaultStore.updateBeat(updated, silent: true)
    }
}
