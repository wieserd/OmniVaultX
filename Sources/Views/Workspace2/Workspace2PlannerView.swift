import SwiftUI

public struct Workspace2PlannerView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var w2Store: Workspace2Store

    @State private var showNewSectionPopover: Bool = false
    @State private var newSectionTitle: String = ""
    @State private var newSectionSubtitle: String = ""

    @State private var chapterPopoverSectionId: String? = nil
    @State private var newChapterTitle: String = ""
    @State private var newChapterSummary: String = ""
    @State private var newChapterPreset: W2SpreadScaffold.Preset = .standard12Pages

    @State private var chapterDraft: W2Chapter? = nil
    @State private var pendingDeleteChapter: W2Chapter? = nil
    @State private var pendingDeletePage: W2Page? = nil

    public init(navState: NavigationState, vaultStore: VaultStore, w2Store: Workspace2Store) {
        self.navState = navState
        self.vaultStore = vaultStore
        self.w2Store = w2Store
    }

    public var body: some View {
        HStack(spacing: 12) {
            structureSidebar
                .frame(width: 268)
                .frame(maxHeight: .infinity)

            chapterWorkspace
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { syncChapterDraft() }
        .onChange(of: w2Store.selectedChapterId) { _, _ in syncChapterDraft() }
        .onChange(of: w2Store.chapters) { _, _ in syncChapterDraft() }
        .alert(
            "Delete Chapter?",
            isPresented: Binding(
                get: { pendingDeleteChapter != nil },
                set: { if !$0 { pendingDeleteChapter = nil } }
            ),
            presenting: pendingDeleteChapter
        ) { ch in
            Button("Delete Chapter", role: .destructive) {
                w2Store.deleteChapter(ch)
                pendingDeleteChapter = nil
            }
            Button("Cancel", role: .cancel) { pendingDeleteChapter = nil }
        } message: { ch in
            Text("Delete '\(ch.title)' and all its planned pages & candidates in Workspace 2? Shared Vault assets remain untouched.")
        }
        .alert(
            "Delete Page?",
            isPresented: Binding(
                get: { pendingDeletePage != nil },
                set: { if !$0 { pendingDeletePage = nil } }
            ),
            presenting: pendingDeletePage
        ) { page in
            Button("Delete Page \(page.pageNumber)", role: .destructive) {
                w2Store.deletePage(page)
                pendingDeletePage = nil
            }
            Button("Cancel", role: .cancel) { pendingDeletePage = nil }
        } message: { page in
            Text("Remove Page \(page.pageNumber) and automatically renumber remaining pages & spreads in this chapter?")
        }
    }

    private func syncChapterDraft() {
        chapterDraft = w2Store.selectedChapter
    }

    // MARK: - Left Tree: Sections -> Chapters

    private var structureSidebar: some View {
        let report = w2Store.diagnosticsReport

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("SECTIONS & CHAPTERS")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.1)
                    .foregroundColor(OmniTheme.textSecondary)

                Spacer()

                Button {
                    newSectionTitle = ""
                    newSectionSubtitle = ""
                    showNewSectionPopover = true
                } label: {
                    HStack(spacing: 4) {
                        OmniIcon(.plus, size: 10, color: .white)
                        Text("Section")
                            .font(.system(size: 10.5, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .popover(isPresented: $showNewSectionPopover, arrowEdge: .bottom) {
                    newSectionPopoverContent
                }
            }

            if w2Store.sections.isEmpty {
                W2EmptyStateView(
                    icon: .storyboard,
                    title: "No Sections",
                    message: "Create a Story Arc / Section (e.g. Act I, Volume 1) to organize your chapters."
                )
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(w2Store.sections) { section in
                            let chapters = w2Store.chapters(forSectionId: section.id)

                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(section.title.uppercased())
                                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                                            .foregroundColor(OmniTheme.highlight)
                                        if !section.subtitle.isEmpty {
                                            Text(section.subtitle)
                                                .font(.system(size: 10))
                                                .foregroundColor(OmniTheme.textMuted)
                                                .lineLimit(1)
                                        }
                                    }

                                    Spacer()

                                    Button {
                                        newChapterTitle = "Chapter \(w2Store.chapters.count + 1)"
                                        newChapterSummary = ""
                                        newChapterPreset = .standard12Pages
                                        chapterPopoverSectionId = section.id
                                    } label: {
                                        Image(systemName: "plus.circle.fill")
                                            .font(.system(size: 13))
                                            .foregroundColor(OmniTheme.highlight)
                                    }
                                    .buttonStyle(.plain)
                                    .pointingHandCursor()
                                    .help("Add chapter to \(section.title)")
                                    .popover(
                                        isPresented: Binding(
                                            get: { chapterPopoverSectionId == section.id },
                                            set: { if !$0 { chapterPopoverSectionId = nil } }
                                        ),
                                        arrowEdge: .trailing
                                    ) {
                                        newChapterPopoverContent(sectionId: section.id)
                                    }
                                }

                                if chapters.isEmpty {
                                    Text("No chapters yet — click + to add a 12p/10p chapter.")
                                        .font(.system(size: 10.5))
                                        .foregroundColor(OmniTheme.textMuted)
                                        .padding(.vertical, 4)
                                } else {
                                    ForEach(chapters) { ch in
                                        let isSelected = w2Store.selectedChapter?.id == ch.id
                                        let diag = report.diagnostic(forChapterId: ch.id)
                                        let count = diag?.totalPages ?? 0

                                        Button {
                                            w2Store.selectChapter(ch.id)
                                        } label: {
                                            HStack(spacing: 8) {
                                                Text("CH\(ch.chapterNumber)")
                                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                                    .foregroundColor(isSelected ? OmniTheme.highlight : OmniTheme.textMuted)
                                                    .frame(width: 30, alignment: .leading)

                                                VStack(alignment: .leading, spacing: 2) {
                                                    Text(ch.title)
                                                        .font(.system(size: 11.5, weight: .semibold))
                                                        .foregroundColor(OmniTheme.textPrimary)
                                                        .lineLimit(1)
                                                    Text("\(count)p · \((max(1, count) + 1) / 2) sp · \(ch.status.displayName)")
                                                        .font(.system(size: 9.5, design: .monospaced))
                                                        .foregroundColor(OmniTheme.textMuted)
                                                }

                                                Spacer()

                                                if let sev = diag?.lengthAssessment.severity, sev != .standard {
                                                    Image(systemName: "exclamationmark.triangle.fill")
                                                        .font(.system(size: 10))
                                                        .foregroundColor(sev == .overMax ? OmniTheme.highlight : OmniTheme.statusWarning)
                                                }
                                            }
                                            .padding(8)
                                            .glassCard(cornerRadius: 9, isSelected: isSelected)
                                        }
                                        .buttonStyle(.plain)
                                        .pointingHandCursor()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding(14)
        .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
    }

    private var newSectionPopoverContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("New Story Section")
                .font(.system(size: 12.5, weight: .bold))
                .foregroundColor(OmniTheme.textPrimary)

            TextField("Section title (e.g. Act I · Awakening)", text: $newSectionTitle)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

            TextField("Subtitle or narrative arc note (optional)", text: $newSectionSubtitle)
                .textFieldStyle(.plain)
                .font(.system(size: 11))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

            HStack {
                Spacer()
                Button("Cancel") { showNewSectionPopover = false }
                    .buttonStyle(.plain)
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textSecondary)
                Button("Create Section") {
                    _ = w2Store.createSection(title: newSectionTitle, subtitle: newSectionSubtitle)
                    showNewSectionPopover = false
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
            }
        }
        .padding(12)
        .frame(width: 280)
        .background(OmniTheme.obsidian)
        .preferredColorScheme(.dark)
    }

    private func newChapterPopoverContent(sectionId: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("New Chapter")
                .font(.system(size: 12.5, weight: .bold))
                .foregroundColor(OmniTheme.textPrimary)

            TextField("Chapter title", text: $newChapterTitle)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

            TextField("Story arc summary (optional)", text: $newChapterSummary)
                .textFieldStyle(.plain)
                .font(.system(size: 11))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

            VStack(alignment: .leading, spacing: 4) {
                Text("SPREAD PROGRESSION SCAFFOLD")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
                OmniDropdownMenu(
                    selection: $newChapterPreset,
                    options: W2SpreadScaffold.Preset.allCases.map { ($0, $0.displayName) }
                )
            }

            HStack {
                Spacer()
                Button("Cancel") { chapterPopoverSectionId = nil }
                    .buttonStyle(.plain)
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textSecondary)
                Button("Create Chapter") {
                    _ = w2Store.createChapter(
                        sectionId: sectionId,
                        title: newChapterTitle,
                        targetPageCount: max(1, newChapterPreset.targetPages == 0 ? 12 : newChapterPreset.targetPages),
                        storySummary: newChapterSummary,
                        scaffold: newChapterPreset
                    )
                    chapterPopoverSectionId = nil
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
            }
        }
        .padding(12)
        .frame(width: 300)
        .background(OmniTheme.obsidian)
        .preferredColorScheme(.dark)
    }

    // MARK: - Center Chapter & Spreads Canvas

    @ViewBuilder
    private var chapterWorkspace: some View {
        if let chapter = w2Store.selectedChapter {
            let pages = w2Store.pages(forChapterId: chapter.id)
            let assessment = Workspace2DiagnosticsEngine.assessChapterLength(
                actualPageCount: pages.count,
                targetPageCount: chapter.targetPageCount,
                config: w2Store.projectConfig
            )
            let groupedSpreads = Dictionary(grouping: pages, by: \.spreadNumber)
            let spreadNumbers = groupedSpreads.keys.sorted()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    chapterHeaderCard(chapter: chapter, pagesCount: pages.count, assessment: assessment)

                    if pages.isEmpty {
                        W2EmptyStateView(
                            icon: .storyboard,
                            title: "Chapter Has No Pages",
                            message: "Add pages one by one below, and configure scene variables & 7-block prompts in the right Inspector.",
                            actionTitle: "Add Page 1"
                        ) {
                            _ = w2Store.createPage(chapterId: chapter.id)
                        }
                        .frame(height: 260)
                    } else {
                        ForEach(spreadNumbers, id: \.self) { spreadNum in
                            let spreadPages = (groupedSpreads[spreadNum] ?? []).sorted { $0.pageNumber < $1.pageNumber }
                            let beatTitle = W2SpreadScaffold.sixSpreadBeats.first(where: { $0.spreadNumber == spreadNum })?.label

                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 8) {
                                    Text("SPREAD \(spreadNum)")
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .foregroundColor(OmniTheme.highlight)
                                    if let beatTitle {
                                        W2PillBadge(beatTitle, color: OmniTheme.textSecondary)
                                    }
                                    Text("Pages \(spreadPages.map { "\($0.pageNumber)" }.joined(separator: " & "))")
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .foregroundColor(OmniTheme.textMuted)
                                    Spacer()
                                }

                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 10)], spacing: 10) {
                                    ForEach(spreadPages) { page in
                                        pageCard(page: page, totalInChapter: pages.count)
                                    }
                                }
                            }
                            .padding(12)
                            .glassCard(cornerRadius: 12)
                        }
                    }
                }
                .padding(18)
            }
            .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
        } else {
            W2EmptyStateView(
                icon: .storyboard,
                title: "Select or Create a Chapter",
                message: "Organize your story into Sections and Chapters. Chapters default to 10-12 pages (5-6 spreads) for optimal AI-manga pacing.",
                actionTitle: w2Store.sections.isEmpty ? "Create First Section" : nil
            ) {
                newSectionTitle = "Act I"
                newSectionSubtitle = "Opening chapters"
                _ = w2Store.createSection(title: newSectionTitle, subtitle: newSectionSubtitle)
            }
            .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
        }
    }

    private func chapterHeaderCard(
        chapter: W2Chapter,
        pagesCount: Int,
        assessment: W2ChapterLengthAssessment
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text("CH \(chapter.chapterNumber)")
                    .font(.system(size: 12, weight: .heavy, design: .monospaced))
                    .foregroundColor(OmniTheme.highlight)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.burgundy.opacity(0.6)))

                if var draft = chapterDraft, draft.id == chapter.id {
                    TextField("Chapter title", text: Binding(
                        get: { draft.title },
                        set: { draft.title = $0; chapterDraft = draft }
                    ))
                    .textFieldStyle(.plain)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(OmniTheme.textPrimary)

                    OmniDropdownMenu(
                        selection: Binding(
                            get: { draft.status },
                            set: { draft.status = $0; chapterDraft = draft; w2Store.updateChapter(draft) }
                        ),
                        options: W2ChapterStatus.allCases.map { ($0, $0.displayName) },
                        fullWidth: false
                    )
                    .frame(width: 130)

                    OmniStepper(
                        value: Binding(
                            get: { draft.targetPageCount },
                            set: { draft.targetPageCount = $0; chapterDraft = draft }
                        ),
                        in: 2...36,
                        step: 2,
                        showsValue: true,
                        valueText: "Target \(draft.targetPageCount)p"
                    )

                    Button("Save Chapter") {
                        w2Store.updateChapter(draft)
                        vaultStore.showToast("Saved chapter '\(draft.title)'.")
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.burgundy))
                    .pointingHandCursor()
                }

                Button {
                    _ = w2Store.createPage(chapterId: chapter.id)
                } label: {
                    HStack(spacing: 4) {
                        OmniIcon(.plus, size: 10, color: .white)
                        Text("Page")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Button {
                    pendingDeleteChapter = chapter
                } label: {
                    OmniIcon(.trash, size: 12, color: OmniTheme.crimson)
                        .padding(6)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.6)))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help("Delete chapter")
            }

            if var draft = chapterDraft, draft.id == chapter.id {
                TextField("Chapter story summary / beats…", text: Binding(
                    get: { draft.storySummary },
                    set: { draft.storySummary = $0; chapterDraft = draft }
                ))
                .textFieldStyle(.plain)
                .font(.system(size: 11.5))
                .foregroundColor(OmniTheme.textSecondary)
                .padding(7)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.75)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))

                if let warningMsg = assessment.message {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 11))
                                .foregroundColor(assessment.severity == .overMax ? OmniTheme.highlight : OmniTheme.statusWarning)
                            Text(warningMsg)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(assessment.severity == .overMax ? OmniTheme.highlight : OmniTheme.statusWarning)
                            Spacer()
                        }

                        if assessment.severity == .overMax {
                            TextField("Over-Limit Justification (recommended when exceeding 16p soft guardrail)…", text: Binding(
                                get: { draft.overLimitJustification },
                                set: { draft.overLimitJustification = $0; chapterDraft = draft }
                            ))
                            .textFieldStyle(.plain)
                            .font(.system(size: 11))
                            .foregroundColor(OmniTheme.textPrimary)
                            .padding(7)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.85)))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.8))
                        }
                    }
                    .padding(9)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.burgundy.opacity(0.24)))
                }
            }
        }
        .padding(13)
        .glassCard(cornerRadius: 12)
    }

    private func pageCard(page: W2Page, totalInChapter: Int) -> some View {
        let isSelected = w2Store.selectedPage?.id == page.id
        let warnings = Workspace2DiagnosticsEngine.warnings(for: page)
        let selectedCandidate = w2Store.selectedCandidate(forPage: page)
        let candidateCount = w2Store.candidates(forPageId: page.id).count
        let primaryName = page.primaryCharacterId.flatMap { vaultStore.charactersById[$0]?.name }

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("PAGE \(page.pageNumber)")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .foregroundColor(OmniTheme.textPrimary)

                W2PillBadge(page.imageStatus.displayName, color: statusColor(page.imageStatus))

                if candidateCount > 0 {
                    W2PillBadge("\(candidateCount)v", color: OmniTheme.accentTeal)
                }

                Spacer()

                Button {
                    w2Store.movePage(page, delta: -1)
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(page.pageNumber > 1 ? OmniTheme.textSecondary : OmniTheme.textMuted.opacity(0.3))
                }
                .buttonStyle(.plain)
                .disabled(page.pageNumber <= 1)
                .pointingHandCursor()

                Button {
                    w2Store.movePage(page, delta: 1)
                } label: {
                    Image(systemName: "arrow.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(page.pageNumber < totalInChapter ? OmniTheme.textSecondary : OmniTheme.textMuted.opacity(0.3))
                }
                .buttonStyle(.plain)
                .disabled(page.pageNumber >= totalInChapter)
                .pointingHandCursor()

                Button {
                    pendingDeletePage = page
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 10))
                        .foregroundColor(OmniTheme.crimson.opacity(0.85))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }

            HStack(alignment: .top, spacing: 10) {
                if let cand = selectedCandidate {
                    ComicPageThumbnailView(
                        cacheKey: "w2cand-\(cand.id)",
                        fileURL: cand.fileURL,
                        maxPixelSize: 220,
                        cornerRadius: 7
                    )
                    .frame(width: 58, height: 84)
                } else {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(OmniTheme.bgDeep.opacity(0.7))
                        .frame(width: 58, height: 84)
                        .overlay(
                            Text("P\(page.pageNumber)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                        )
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(page.sceneDescription.isEmpty ? "No scene description yet — select page to edit in Inspector." : page.sceneDescription)
                        .font(.system(size: 11.5, weight: page.sceneDescription.isEmpty ? .regular : .medium))
                        .foregroundColor(page.sceneDescription.isEmpty ? OmniTheme.textMuted : OmniTheme.textPrimary)
                        .lineLimit(2)

                    HStack(spacing: 6) {
                        if let primaryName {
                            W2PillBadge(primaryName, color: OmniTheme.highlight)
                        }
                        if page.transitionCut != .unspecified {
                            W2PillBadge(page.transitionCut.displayName, color: OmniTheme.textSecondary)
                        }
                    }

                    if !warnings.isEmpty {
                        HStack(spacing: 4) {
                            ForEach(warnings.prefix(3)) { w in
                                W2PillBadge(w.badgeLabel, color: w.isElevated ? OmniTheme.statusWarning : OmniTheme.textMuted)
                                    .help(w.detail)
                            }
                        }
                    }
                }
            }

            HStack {
                Button("Copy Prompt") {
                    w2Store.copyPromptToPasteboard(for: page)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(OmniTheme.textSecondary)
                .pointingHandCursor()

                Spacer()

                Button("Candidates →") {
                    w2Store.candidatesChapterFilterId = page.chapterId
                    w2Store.selectPage(page.id)
                    navState.selectW2Tab(.candidates)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(OmniTheme.highlight)
                .pointingHandCursor()
            }
        }
        .padding(10)
        .glassCard(cornerRadius: 10, isSelected: isSelected)
        .contentShape(RoundedRectangle(cornerRadius: 10))
        .onTapGesture {
            w2Store.selectPage(page.id)
            if !navState.isW2InspectorVisible {
                navState.isW2InspectorVisible = true
            }
        }
    }

    private func statusColor(_ status: W2PageImageStatus) -> Color {
        switch status {
        case .noCandidates: return OmniTheme.textMuted
        case .candidatesAvailable: return OmniTheme.accentTeal
        case .selected, .qcPassed: return OmniTheme.statusSuccess
        case .qcFlagged: return OmniTheme.highlight
        }
    }
}
