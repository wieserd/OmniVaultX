import SwiftUI

public struct FinishStudioView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState

    @AppStorage("omnivaultx.pagesLedgerViewMode") private var viewMode: PagesLedgerViewMode = .table
    @State private var collapsedChapterIds: Set<String> = []

    private enum PagesLedgerViewMode: String, CaseIterable {
        case table
        case grid
    }

    private static let speechBubbleBlue = Color(red: 0.30, green: 0.68, blue: 1.0)

    public init(vaultStore: VaultStore, navState: NavigationState) {
        self.vaultStore = vaultStore
        self.navState = navState
    }

    public var body: some View {
        Group {
            if navState.activeSubTab.id == "finish.affinity" {
                affinitySyncTab
            } else {
                ledgerTab
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
    }

    // MARK: - Pages Status Ledger (`finish.workbench`)

    private var ledgerTab: some View {
        let report = vaultStore.preFlightReport
        let allPages = vaultStore.orderedStoryPages
        let chapterScopedPages = applyChapterScope(to: allPages)
        let filteredPages = applyStatusFilter(to: chapterScopedPages)
        let groupedByChapter = Dictionary(grouping: filteredPages, by: \.chapter.id)
        let scopedTargetPages = scopedTargetPageCount(report: report)
        let placementOrderByBeat = Dictionary(
            grouping: vaultStore.storyPlacements,
            by: \.beatId
        ).mapValues { list in
            list.sorted {
                if $0.sortOrder != $1.sortOrder { return $0.sortOrder < $1.sortOrder }
                return $0.createdAt < $1.createdAt
            }.map(\.id)
        }

        return VStack(spacing: 0) {
            workbenchTopBar(
                report: report,
                scopedPages: chapterScopedPages,
                scopedTargetPages: scopedTargetPages,
                shownCount: filteredPages.count
            )

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            if vaultStore.storyChapters.isEmpty {
                emptyStoryState
            } else if allPages.isEmpty {
                emptyPlacedPagesState
            } else if filteredPages.isEmpty {
                noFilterMatchesState
            } else {
                ScrollView {
                    LazyVStack(spacing: 14) {
                        ForEach(report.chapterSummaries) { summary in
                            if let chapterPages = groupedByChapter[summary.chapter.id], !chapterPages.isEmpty {
                                chapterLedgerSection(
                                    summary: summary,
                                    pages: chapterPages,
                                    placementOrderByBeat: placementOrderByBeat
                                )
                            }
                        }
                    }
                    .padding(16)
                }
            }
        }
    }

    private func applyChapterScope(to pages: [StoryPageEntry]) -> [StoryPageEntry] {
        guard let cid = vaultStore.finishFilterChapterId else { return pages }
        return pages.filter { $0.chapter.id == cid }
    }

    private func applyStatusFilter(to pages: [StoryPageEntry]) -> [StoryPageEntry] {
        pages.filter { matches($0, mode: vaultStore.finishFilterMode) }
    }

    private func matches(_ entry: StoryPageEntry, mode: FinishFilterMode) -> Bool {
        switch mode {
        case .all:
            return true
        case .incomplete:
            return !entry.isFullyComplete
        case .complete:
            return entry.isFullyComplete
        case .open:
            return entry.asset.workflowStage == nil
        case .rework:
            return entry.asset.workflowStage == .rework
        case .upscaling:
            return entry.asset.workflowStage == .upscaling
        case .finished:
            return entry.isArtReady
        case .unfinished:
            return !entry.isArtReady
        case .bubblesOpen:
            return !entry.isSpeechBubbleDone
        case .bubblesDone:
            return entry.isSpeechBubbleDone
        }
    }

    private func scopedTargetPageCount(report: PreFlightReport) -> Int {
        if let cid = vaultStore.finishFilterChapterId,
           let ch = report.chapterSummaries.first(where: { $0.chapter.id == cid }) {
            return max(ch.chapter.targetPages, ch.totalPlaced)
        }
        return report.chapterSummaries.reduce(0) { $0 + max($1.chapter.targetPages, $1.totalPlaced) }
    }

    private func workbenchTopBar(
        report: PreFlightReport,
        scopedPages: [StoryPageEntry],
        scopedTargetPages: Int,
        shownCount: Int
    ) -> some View {
        let scopedTotal = scopedPages.count
        let scopedComplete = scopedPages.filter(\.isFullyComplete).count
        let completeRatio = scopedTotal == 0 ? 0.0 : Double(scopedComplete) / Double(scopedTotal)
        let completePct = Int((completeRatio * 100.0).rounded())

        let chapterOptions: [OmniDropdownOption<String?>] =
            [OmniDropdownOption<String?>(nil, label: "All Chapters")]
            + vaultStore.storyChapters.enumerated().map { idx, ch in
                OmniDropdownOption<String?>(ch.id, label: String(format: "%02d · %@", idx + 1, ch.title))
            }

        let overallFilters: [FinishFilterMode] = [.all, .incomplete, .complete]
        let artFilters: [FinishFilterMode] = [.open, .rework, .upscaling, .finished]
        let bubbleFilters: [FinishFilterMode] = [.bubblesOpen, .bubblesDone]

        return VStack(spacing: 10) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text("PAGE STATUS LEDGER")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .tracking(1.4)
                            .foregroundColor(OmniTheme.textPrimary)

                        kpiPill(
                            text: "\(scopedTotal) / \(scopedTargetPages) Placed",
                            tint: scopedTotal >= scopedTargetPages && scopedTargetPages > 0
                                ? OmniTheme.statusSuccess
                                : OmniTheme.textSecondary
                        )

                        kpiPill(
                            text: "✓ \(scopedComplete)/\(scopedTotal) (\(completePct)%)",
                            tint: scopedTotal > 0 && scopedComplete == scopedTotal
                                ? OmniTheme.statusSuccess
                                : OmniTheme.highlight
                        )
                    }

                    OmniProgressBar(progress: completeRatio, height: 5)
                        .frame(maxWidth: 380)
                }

                Spacer()

                Button {
                    vaultStore.syncExternalFileChanges(silentIfNone: false, force: true)
                } label: {
                    HStack(spacing: 5) {
                        OmniIcon(.refresh, size: 11, color: OmniTheme.highlight)
                        Text("Refresh Files (⌘R)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                OmniSegmentedPicker(
                    selection: $viewMode,
                    options: [(.table, "Table"), (.grid, "Grid")],
                    fontSize: 10.5,
                    compact: true
                )
                .frame(width: 124)
            }

            HStack(spacing: 10) {
                OmniDropdownMenu(
                    selection: $vaultStore.finishFilterChapterId,
                    options: chapterOptions,
                    fontSize: 11
                )
                .frame(width: 190)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(overallFilters) { mode in
                            filterPill(mode, in: scopedPages)
                        }

                        filterDivider

                        ForEach(artFilters) { mode in
                            filterPill(mode, in: scopedPages)
                        }

                        filterDivider

                        ForEach(bubbleFilters) { mode in
                            filterPill(mode, in: scopedPages)
                        }

                        if vaultStore.finishFilterMode == .unfinished {
                            filterDivider

                            let unfinishedCount = scopedPages.reduce(0) { $0 + (matches($1, mode: .unfinished) ? 1 : 0) }
                            Button {
                                vaultStore.finishFilterMode = .all
                            } label: {
                                HStack(spacing: 4) {
                                    Text("Art Unfinished (\(unfinishedCount))")
                                    Image(systemName: "xmark")
                                        .font(.system(size: 8.5, weight: .bold))
                                }
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.burgundy.opacity(0.88)))
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                        }
                    }
                    .padding(2)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgDeep.opacity(0.55)))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                }

                Text("Showing \(shownCount) / \(scopedTotal) Pages")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var filterDivider: some View {
        Rectangle()
            .fill(OmniTheme.borderSubtle)
            .frame(width: 1, height: 14)
            .padding(.horizontal, 2)
    }

    private func filterPill(_ mode: FinishFilterMode, in scopedPages: [StoryPageEntry]) -> some View {
        let count = scopedPages.reduce(0) { $0 + (matches($1, mode: mode) ? 1 : 0) }
        let active = vaultStore.finishFilterMode == mode
        let tint = filterPillTint(for: mode)

        return Button {
            vaultStore.finishFilterMode = mode
        } label: {
            Text("\(mode.label) (\(count))")
                .font(.system(size: 10.5, weight: active ? .bold : .medium))
                .foregroundColor(active ? .white : (count > 0 || mode == .all ? OmniTheme.textSecondary : OmniTheme.textMuted))
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(active ? tint : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    private func kpiPill(text: String, tint: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundColor(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(OmniTheme.bgDeep.opacity(0.75)))
            .overlay(Capsule().stroke(tint.opacity(0.38), lineWidth: 0.8))
    }

    private func filterPillTint(for mode: FinishFilterMode) -> Color {
        switch mode {
        case .complete, .finished:
            return OmniTheme.statusSuccess.opacity(0.78)
        case .bubblesDone, .bubblesOpen:
            return Self.speechBubbleBlue.opacity(0.75)
        case .rework:
            return OmniTheme.statusWarning.opacity(0.78)
        default:
            return OmniTheme.burgundy.opacity(0.88)
        }
    }

    private func chapterLedgerSection(
        summary: PreFlightChapterSummary,
        pages: [StoryPageEntry],
        placementOrderByBeat: [String: [String]]
    ) -> some View {
        let isCollapsed = collapsedChapterIds.contains(summary.chapter.id)
        let allArtReady = summary.totalPlaced > 0 && summary.finishedCount == summary.totalPlaced
        let allBubblesDone = summary.totalPlaced > 0 && summary.speechBubblesDoneCount == summary.totalPlaced
        let hasUpToDatePDF = summary.isPdfReady && !summary.isChapterPdfOutdated
        let effectiveBubbles = (hasUpToDatePDF && summary.speechBubblesDoneCount < summary.totalPlaced)
            ? summary.totalPlaced
            : summary.speechBubblesDoneCount
        let chapterComplete = summary.totalPlaced > 0 && allArtReady && (allBubblesDone || hasUpToDatePDF)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 9) {
                Button {
                    withAnimation(.smooth(duration: 0.16)) {
                        if isCollapsed {
                            collapsedChapterIds.remove(summary.chapter.id)
                        } else {
                            collapsedChapterIds.insert(summary.chapter.id)
                        }
                    }
                } label: {
                    HStack(spacing: 9) {
                        Image(systemName: isCollapsed ? "chevron.right" : "chevron.down")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(OmniTheme.textMuted)
                            .frame(width: 14)

                        Circle()
                            .fill(Color(hex: summary.chapter.colorHex))
                            .frame(width: 9, height: 9)

                        Text(String(format: "%02d · %@", summary.chapterIndex + 1, summary.chapter.title))
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(OmniTheme.textPrimary)

                        Text("\(summary.totalPlaced)/\(summary.chapter.targetPages)p")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)

                        // Art badge
                        HStack(spacing: 4) {
                            Image(systemName: "paintbrush.fill")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundColor(OmniTheme.statusSuccess)
                            Text("\(summary.finishedCount)/\(summary.totalPlaced)")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(allArtReady ? OmniTheme.statusSuccess : OmniTheme.textSecondary)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(allArtReady ? OmniTheme.statusSuccess.opacity(0.14) : OmniTheme.bgCard.opacity(0.65)))

                        // Speech Bubbles badge
                        HStack(spacing: 4) {
                            Image(systemName: "text.bubble.fill")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundColor(Self.speechBubbleBlue)
                            Text("\(effectiveBubbles)/\(summary.totalPlaced)")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(allBubblesDone || hasUpToDatePDF ? Self.speechBubbleBlue : OmniTheme.textSecondary)
                            if hasUpToDatePDF {
                                Text("PDF")
                                    .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                                    .foregroundColor(OmniTheme.statusSuccess)
                            }
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill((allBubblesDone || hasUpToDatePDF) ? Self.speechBubbleBlue.opacity(0.14) : OmniTheme.bgCard.opacity(0.65)))

                        // Complete badge
                        Text("✓ \(summary.fullyCompleteCount)/\(summary.totalPlaced)")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(chapterComplete ? OmniTheme.statusSuccess : OmniTheme.textSecondary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(chapterComplete ? OmniTheme.statusSuccess.opacity(0.16) : OmniTheme.bgCard.opacity(0.65)))

                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Menu {
                    Button {
                        vaultStore.markChapterFinished(summary.chapter, finished: !allArtReady)
                    } label: {
                        Label(
                            allArtReady ? "Reopen All Art" : "Mark All Art Ready ✓",
                            systemImage: allArtReady ? "arrow.uturn.backward" : "paintbrush.fill"
                        )
                    }

                    Button {
                        vaultStore.setChapterSpeechBubbles(summary.chapter, done: !allBubblesDone)
                    } label: {
                        Label(
                            allBubblesDone ? "Clear All Bubbles" : "Mark All Bubbles Done ✓",
                            systemImage: allBubblesDone ? "arrow.uturn.backward" : "text.bubble.fill"
                        )
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(OmniTheme.textSecondary)
                        .frame(width: 28, height: 24)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.65)))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .pointingHandCursor()
            }

            if !isCollapsed {
                if viewMode == .table {
                    VStack(spacing: 0) {
                        ledgerTableHeader
                        Rectangle().fill(OmniTheme.borderSubtle.opacity(0.7)).frame(height: 1)

                        ForEach(Array(pages.enumerated()), id: \.element.id) { idx, entry in
                            let beatIds = placementOrderByBeat[entry.beat.id] ?? [entry.placement.id]
                            let beatPos = beatIds.firstIndex(of: entry.placement.id) ?? 0
                            let canMoveUp = beatPos > 0
                            let canMoveDown = beatPos < beatIds.count - 1

                            LedgerPageRowView(
                                entry: entry,
                                isSelected: vaultStore.selectedFinishPage?.id == entry.id,
                                isAlternateRow: idx % 2 == 1,
                                characterName: vaultStore.characterName(for: entry.asset.characterId),
                                editorTitle: vaultStore.externalEditorButtonTitle,
                                canMoveUp: canMoveUp,
                                canMoveDown: canMoveDown,
                                speechBubbleBlue: Self.speechBubbleBlue,
                                onSelect: { vaultStore.selectedFinishPlacementId = entry.id },
                                onQuickLook: {
                                    vaultStore.selectedFinishPlacementId = entry.id
                                    vaultStore.quickLookAsset = entry.asset
                                },
                                onSetStage: { stage in
                                    vaultStore.selectedFinishPlacementId = entry.id
                                    vaultStore.setWorkflowStage(stage, forAssetIds: [entry.asset.id])
                                },
                                onToggleBubbles: {
                                    vaultStore.selectedFinishPlacementId = entry.id
                                    vaultStore.togglePlacementSpeechBubbleDone(entry.placement)
                                },
                                onMoveUp: {
                                    vaultStore.selectedFinishPlacementId = entry.id
                                    vaultStore.movePlacement(entry.placement, delta: -1)
                                },
                                onMoveDown: {
                                    vaultStore.selectedFinishPlacementId = entry.id
                                    vaultStore.movePlacement(entry.placement, delta: 1)
                                },
                                onEditInAffinity: {
                                    vaultStore.selectedFinishPlacementId = entry.id
                                    vaultStore.editAssetInAffinity(entry.asset)
                                },
                                onReplaceFile: {
                                    vaultStore.selectedFinishPlacementId = entry.id
                                    vaultStore.openReplaceFilePicker(for: entry.asset)
                                },
                                onReveal: {
                                    vaultStore.revealInFinder(entry.asset.fileURL)
                                },
                                onShowInStory: {
                                    vaultStore.selectedChapterId = entry.chapter.id
                                    vaultStore.selectedBeatId = entry.beat.id
                                    vaultStore.selectedPlacementId = entry.placement.id
                                    navState.openSubTab("story.chapters", in: .story)
                                },
                                onShowInVault: {
                                    vaultStore.clearVaultFilters()
                                    vaultStore.selectVaultAsset(entry.asset)
                                    navState.openSubTab("vault.assets", in: .vault)
                                }
                            )

                            if idx < pages.count - 1 {
                                Rectangle().fill(OmniTheme.borderSubtle.opacity(0.35)).frame(height: 1)
                            }
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(OmniTheme.borderSubtle.opacity(0.85), lineWidth: 0.9)
                    )
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 175, maximum: 225), spacing: 12)], spacing: 12) {
                        ForEach(pages) { entry in
                            let beatIds = placementOrderByBeat[entry.beat.id] ?? [entry.placement.id]
                            let beatPos = beatIds.firstIndex(of: entry.placement.id) ?? 0

                            LedgerPageCardView(
                                entry: entry,
                                isSelected: vaultStore.selectedFinishPage?.id == entry.id,
                                editorTitle: vaultStore.externalEditorButtonTitle,
                                canMoveUp: beatPos > 0,
                                canMoveDown: beatPos < beatIds.count - 1,
                                speechBubbleBlue: Self.speechBubbleBlue,
                                onSelect: { vaultStore.selectedFinishPlacementId = entry.id },
                                onQuickLook: {
                                    vaultStore.selectedFinishPlacementId = entry.id
                                    vaultStore.quickLookAsset = entry.asset
                                },
                                onToggleFinished: {
                                    vaultStore.selectedFinishPlacementId = entry.id
                                    vaultStore.toggleAssetFinished(entry.asset)
                                },
                                onSetStage: { stage in
                                    vaultStore.selectedFinishPlacementId = entry.id
                                    vaultStore.setWorkflowStage(stage, forAssetIds: [entry.asset.id])
                                },
                                onToggleBubbles: {
                                    vaultStore.selectedFinishPlacementId = entry.id
                                    vaultStore.togglePlacementSpeechBubbleDone(entry.placement)
                                },
                                onMoveUp: {
                                    vaultStore.selectedFinishPlacementId = entry.id
                                    vaultStore.movePlacement(entry.placement, delta: -1)
                                },
                                onMoveDown: {
                                    vaultStore.selectedFinishPlacementId = entry.id
                                    vaultStore.movePlacement(entry.placement, delta: 1)
                                },
                                onEditInAffinity: {
                                    vaultStore.selectedFinishPlacementId = entry.id
                                    vaultStore.editAssetInAffinity(entry.asset)
                                },
                                onReplaceFile: {
                                    vaultStore.selectedFinishPlacementId = entry.id
                                    vaultStore.openReplaceFilePicker(for: entry.asset)
                                },
                                onReveal: {
                                    vaultStore.revealInFinder(entry.asset.fileURL)
                                },
                                onShowInStory: {
                                    vaultStore.selectedChapterId = entry.chapter.id
                                    vaultStore.selectedBeatId = entry.beat.id
                                    vaultStore.selectedPlacementId = entry.placement.id
                                    navState.openSubTab("story.chapters", in: .story)
                                },
                                onShowInVault: {
                                    vaultStore.clearVaultFilters()
                                    vaultStore.selectVaultAsset(entry.asset)
                                    navState.openSubTab("vault.assets", in: .vault)
                                }
                            )
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 13).fill(OmniTheme.bgDeep.opacity(0.52)))
        .overlay(
            RoundedRectangle(cornerRadius: 13)
                .stroke(chapterComplete ? OmniTheme.statusSuccess.opacity(0.45) : OmniTheme.borderSubtle, lineWidth: 1.0)
        )
    }

    private var ledgerTableHeader: some View {
        HStack(spacing: 10) {
            Text("#")
                .frame(width: 38, alignment: .leading)
            Text("PAGE & BEAT")
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("RES")
                .frame(width: 74, alignment: .trailing)
            Text("ART STATUS")
                .frame(width: 114, alignment: .leading)
            Text("BUBBLES")
                .frame(width: 94, alignment: .leading)
            Text("ORDER")
                .frame(width: 60, alignment: .center)
            Text("")
                .frame(width: 28)
        }
        .font(.system(size: 9, weight: .bold, design: .monospaced))
        .tracking(0.8)
        .foregroundColor(OmniTheme.textMuted)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(OmniTheme.bgCard.opacity(0.55))
    }

    // MARK: - Empty States

    private var emptyStoryState: some View {
        VStack(spacing: 14) {
            Spacer()
            OmniIcon(.storyTemplate, size: 30, color: OmniTheme.highlight, hasGlow: true)
            Text("No Story Chapters Yet")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundColor(OmniTheme.textPrimary)
            Text("Pick a Story Template or create Chapters and place images in Story first.")
                .font(.system(size: 12.5))
                .foregroundColor(OmniTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            Button("Go to Story Templates") {
                navState.openSubTab("story.templates", in: .story)
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.redGradient))
            .pointingHandCursor()
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyPlacedPagesState: some View {
        VStack(spacing: 14) {
            Spacer()
            OmniIcon(.scenes, size: 30, color: OmniTheme.highlight, hasGlow: true)
            Text("No Images Placed in Story Yet")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundColor(OmniTheme.textPrimary)
            Text("Place images into Beats in Story first — they will appear here in exact book order for status and progress tracking.")
                .font(.system(size: 12.5))
                .foregroundColor(OmniTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 440)
            Button("Open Story Chapters →") {
                navState.openSubTab("story.chapters", in: .story)
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.redGradient))
            .pointingHandCursor()
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var noFilterMatchesState: some View {
        VStack(spacing: 12) {
            Spacer()
            OmniIcon(.checklist, size: 28, color: OmniTheme.statusSuccess)
            Text("No Pages Match Current Filters")
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(OmniTheme.textPrimary)
            Button("Show All Story Pages") {
                vaultStore.finishFilterMode = .all
                vaultStore.finishFilterChapterId = nil
            }
            .buttonStyle(.plain)
            .font(.system(size: 11.5, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.burgundy.opacity(0.85)))
            .pointingHandCursor()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Affinity Chapter Sync (`finish.affinity`)

    private var affinitySyncTab: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("AFFINITY CHAPTER SYNC")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .tracking(1.4)
                        .foregroundColor(OmniTheme.textPrimary)

                    Text(vaultStore.affinityExportPath)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(OmniTheme.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer()

                Button("Choose Folder…") {
                    vaultStore.chooseAffinityExportFolder()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                .pointingHandCursor()

                Button("Reveal") {
                    if let project = vaultStore.selectedProject {
                        let url = AffinitySyncEngine.projectExportURL(
                            exportRoot: URL(fileURLWithPath: vaultStore.affinityExportPath, isDirectory: true),
                            project: project
                        )
                        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                        vaultStore.revealInFinder(url)
                    }
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                .pointingHandCursor()

                Button {
                    vaultStore.syncAllChaptersToAffinity()
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.refresh, size: 12, color: .white)
                        Text("Sync All Chapters")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.redGradient))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.highlight.opacity(0.75), lineWidth: 1.0))
                    .cyberGlow(color: OmniTheme.highlight, radius: 8, opacity: 0.35)
                }
                .buttonStyle(.plain)
                .disabled(vaultStore.storyChapters.isEmpty)
                .opacity(vaultStore.storyChapters.isEmpty ? 0.45 : 1.0)
                .pointingHandCursor()
            }
            .padding(16)

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            if vaultStore.storyChapters.isEmpty {
                emptyStoryState
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(Array(vaultStore.storyChapters.enumerated()), id: \.element.id) { idx, chapter in
                            chapterSyncCard(chapter: chapter, index: idx)
                        }
                    }
                    .padding(16)
                }
            }
        }
    }

    private func chapterSyncCard(chapter: StoryChapter, index: Int) -> some View {
        let beats = vaultStore.beats(forChapterId: chapter.id)
        let orderedAssets: [VaultAsset] = beats.flatMap { beat in
            vaultStore.placements(forBeatId: beat.id).compactMap { vaultStore.asset(forId: $0.assetId) }
        }
        let finishedCount = orderedAssets.filter(\.isFinished).count
        let folderName = AffinitySyncEngine.chapterFolderName(chapter: chapter, chapterIndex: index)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Circle()
                    .fill(Color(hex: chapter.colorHex))
                    .frame(width: 9, height: 9)

                Text(String(format: "%02d · %@", index + 1, chapter.title))
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(OmniTheme.textPrimary)

                Text("\(beats.count) Beats · \(orderedAssets.count) Images · \(finishedCount)✓")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(finishedCount > 0 && finishedCount == orderedAssets.count ? OmniTheme.statusSuccess : OmniTheme.textSecondary)

                Spacer()

                Text("\(folderName)/")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
                    .lineLimit(1)

                Button {
                    if let project = vaultStore.selectedProject {
                        let url = AffinitySyncEngine.chapterFolderURL(
                            exportRoot: URL(fileURLWithPath: vaultStore.affinityExportPath, isDirectory: true),
                            project: project,
                            chapter: chapter,
                            chapterIndex: index
                        )
                        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                        vaultStore.revealInFinder(url)
                    }
                } label: {
                    Text("Reveal")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.65)))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Button {
                    vaultStore.syncChapterToAffinity(chapter)
                } label: {
                    Text("Sync Chapter")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }

            if orderedAssets.isEmpty {
                Text("No images placed in this chapter yet.")
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textMuted)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(orderedAssets.enumerated()), id: \.offset) { itemIdx, asset in
                            ComicPageThumbnailView(
                                cacheKey: asset.id,
                                fileURL: asset.fileURL,
                                maxPixelSize: 280,
                                cornerRadius: 8
                            )
                            .frame(width: 76, height: 114)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(asset.isFinished ? OmniTheme.statusSuccess.opacity(0.8) : OmniTheme.borderSubtle, lineWidth: asset.isFinished ? 1.4 : 0.8)
                            )
                            .overlay(alignment: .topLeading) {
                                HStack {
                                    Text(String(format: "%02d", itemIdx + 1))
                                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(Color.black.opacity(0.75)))

                                    Spacer()

                                    if asset.isFinished {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 13))
                                            .foregroundColor(OmniTheme.statusSuccess)
                                            .background(Circle().fill(Color.black.opacity(0.7)))
                                    }
                                }
                                .padding(4)
                            }
                            .onTapGesture(count: 2) {
                                vaultStore.quickLookAsset = asset
                            }
                            .onDrag {
                                NSItemProvider(object: asset.fileURL as NSURL)
                            }
                            .contextMenu {
                                Button("Quick Look") { vaultStore.quickLookAsset = asset }
                                Button(asset.isFinished ? "Reopen Art" : "Mark Art Ready ✓") {
                                    vaultStore.toggleAssetFinished(asset)
                                }
                                Divider()
                                Button(vaultStore.externalEditorButtonTitle) { vaultStore.editAssetInAffinity(asset) }
                                Button("Replace Image File…") { vaultStore.openReplaceFilePicker(for: asset) }
                                Button("Reveal in Finder") { vaultStore.revealInFinder(asset.fileURL) }
                            }
                            .pointingHandCursor()
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(OmniTheme.bgDeep.opacity(0.54)))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }
}

// MARK: - Ledger Table Row (Default View)

private struct LedgerPageRowView: View {
    let entry: StoryPageEntry
    let isSelected: Bool
    let isAlternateRow: Bool
    let characterName: String?
    let editorTitle: String
    let canMoveUp: Bool
    let canMoveDown: Bool
    let speechBubbleBlue: Color
    let onSelect: () -> Void
    let onQuickLook: () -> Void
    let onSetStage: (WorkflowStage?) -> Void
    let onToggleBubbles: () -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    let onEditInAffinity: () -> Void
    let onReplaceFile: () -> Void
    let onReveal: () -> Void
    let onShowInStory: () -> Void
    let onShowInVault: () -> Void

    private var artLabel: String {
        switch entry.asset.workflowStage {
        case .ready: return "Art Ready ✓"
        case .rework: return "Rework"
        case .upscaling: return "Upscaling"
        case nil: return "Open"
        }
    }

    private var artTint: Color {
        switch entry.asset.workflowStage {
        case .ready: return OmniTheme.statusSuccess
        case .rework: return OmniTheme.statusWarning
        case .upscaling: return OmniTheme.highlight
        case nil: return OmniTheme.textMuted
        }
    }

    private var isLowRes: Bool {
        entry.asset.width > 0 && min(entry.asset.width, entry.asset.height) < 1200
    }

    var body: some View {
        let hasNotes = !entry.placement.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        HStack(spacing: 10) {
            Text(String(format: "%03d", entry.globalPageNumber))
                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                .foregroundColor(entry.isFullyComplete ? OmniTheme.statusSuccess : OmniTheme.textPrimary)
                .frame(width: 38, alignment: .leading)

            HStack(spacing: 10) {
                ComicPageThumbnailView(
                    cacheKey: entry.asset.id,
                    fileURL: entry.asset.fileURL,
                    maxPixelSize: 160,
                    cornerRadius: 4
                )
                .frame(width: 28, height: 40)
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(entry.isFullyComplete ? OmniTheme.statusSuccess.opacity(0.65) : OmniTheme.borderSubtle, lineWidth: 0.7)
                )
                .onTapGesture(count: 2) { onQuickLook() }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(entry.asset.filename)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                            .lineLimit(1)

                        if !entry.isFilePresent {
                            Text("MISSING FILE")
                                .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                                .foregroundColor(.white)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(OmniTheme.highlight))
                        }

                        if hasNotes {
                            Image(systemName: "note.text")
                                .font(.system(size: 9.5))
                                .foregroundColor(speechBubbleBlue)
                        }
                    }

                    HStack(spacing: 5) {
                        Text(entry.beat.title)
                            .foregroundColor(OmniTheme.textSecondary)
                            .lineLimit(1)
                        if let characterName, !characterName.isEmpty {
                            Text("· \(characterName)")
                                .foregroundColor(OmniTheme.highlight)
                                .lineLimit(1)
                        }
                    }
                    .font(.system(size: 10))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(entry.asset.width > 0 ? "\(entry.asset.width)×\(entry.asset.height)" : "—")
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(isLowRes ? OmniTheme.statusWarning : OmniTheme.textMuted)
                .frame(width: 74, alignment: .trailing)

            Menu {
                Button("Art Ready ✓") { onSetStage(.ready) }
                Button("Rework") { onSetStage(.rework) }
                Button("Upscaling") { onSetStage(.upscaling) }
                Divider()
                Button("Open (Clear)") { onSetStage(nil) }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: entry.isArtReady ? "paintbrush.fill" : "paintbrush")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(artTint)
                    Text(artLabel)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(entry.asset.workflowStage == nil ? OmniTheme.textSecondary : artTint)
                        .lineLimit(1)
                    Spacer(minLength: 2)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundColor(OmniTheme.textMuted)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .frame(width: 114, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 6).fill(entry.asset.workflowStage != nil ? artTint.opacity(0.13) : OmniTheme.bgCard.opacity(0.6)))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(entry.asset.workflowStage != nil ? artTint.opacity(0.42) : OmniTheme.borderSubtle, lineWidth: 0.8))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .pointingHandCursor()

            Button(action: onToggleBubbles) {
                HStack(spacing: 4) {
                    Image(systemName: entry.isSpeechBubbleDone ? "text.bubble.fill" : "text.bubble")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(entry.isSpeechBubbleDone ? speechBubbleBlue : OmniTheme.textMuted)
                    Text(entry.isSpeechBubbleDone ? "Done ✓" : "Open")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(entry.isSpeechBubbleDone ? speechBubbleBlue : OmniTheme.textSecondary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .frame(width: 94, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 6).fill(entry.isSpeechBubbleDone ? speechBubbleBlue.opacity(0.14) : OmniTheme.bgCard.opacity(0.6)))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(entry.isSpeechBubbleDone ? speechBubbleBlue.opacity(0.45) : OmniTheme.borderSubtle, lineWidth: 0.8))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()

            HStack(spacing: 3) {
                Button(action: onMoveUp) {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(canMoveUp ? OmniTheme.textPrimary : OmniTheme.textMuted.opacity(0.3))
                        .frame(width: 24, height: 22)
                        .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.bgCard.opacity(canMoveUp ? 0.75 : 0.3)))
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))
                }
                .buttonStyle(.plain)
                .disabled(!canMoveUp)
                .pointingHandCursor()

                Button(action: onMoveDown) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(canMoveDown ? OmniTheme.textPrimary : OmniTheme.textMuted.opacity(0.3))
                        .frame(width: 24, height: 22)
                        .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.bgCard.opacity(canMoveDown ? 0.75 : 0.3)))
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))
                }
                .buttonStyle(.plain)
                .disabled(!canMoveDown)
                .pointingHandCursor()
            }
            .frame(width: 60)

            Menu {
                Button("Quick Look") { onQuickLook() }
                Button(editorTitle) { onEditInAffinity() }
                Button("Replace Image File…") { onReplaceFile() }
                Button("Reveal in Finder") { onReveal() }
                Divider()
                Button("Show in Story") { onShowInStory() }
                Button("Show in Vault") { onShowInVault() }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(OmniTheme.textSecondary)
                    .frame(width: 26, height: 22)
                    .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.bgCard.opacity(0.6)))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .frame(width: 28)
            .pointingHandCursor()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            isSelected
                ? OmniTheme.burgundy.opacity(0.38)
                : (isAlternateRow ? OmniTheme.bgCard.opacity(0.28) : OmniTheme.bgDeep.opacity(0.35))
        )
        .overlay(
            Rectangle()
                .fill(isSelected ? OmniTheme.highlight : Color.clear)
                .frame(width: 3),
            alignment: .leading
        )
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { onQuickLook() }
        .onTapGesture { onSelect() }
        .onDrag { NSItemProvider(object: entry.asset.fileURL as NSURL) }
        .contextMenu {
            Button("Art Ready ✓") { onSetStage(.ready) }
            Button("Rework") { onSetStage(.rework) }
            Button("Upscaling") { onSetStage(.upscaling) }
            Button("Open (Clear)") { onSetStage(nil) }
            Divider()
            Button(entry.isSpeechBubbleDone ? "Mark Bubbles Open" : "Mark Bubbles Done ✓") { onToggleBubbles() }
            if canMoveUp { Button("Move Earlier in Beat ↑") { onMoveUp() } }
            if canMoveDown { Button("Move Later in Beat ↓") { onMoveDown() } }
            Divider()
            Button("Quick Look") { onQuickLook() }
            Button(editorTitle) { onEditInAffinity() }
            Button("Replace Image File…") { onReplaceFile() }
            Button("Reveal in Finder") { onReveal() }
            Divider()
            Button("Show in Story") { onShowInStory() }
            Button("Show in Vault") { onShowInVault() }
        }
    }
}

// MARK: - Ledger Page Grid Card

private struct LedgerPageCardView: View {
    let entry: StoryPageEntry
    let isSelected: Bool
    let editorTitle: String
    let canMoveUp: Bool
    let canMoveDown: Bool
    let speechBubbleBlue: Color
    let onSelect: () -> Void
    let onQuickLook: () -> Void
    let onToggleFinished: () -> Void
    let onSetStage: (WorkflowStage?) -> Void
    let onToggleBubbles: () -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    let onEditInAffinity: () -> Void
    let onReplaceFile: () -> Void
    let onReveal: () -> Void
    let onShowInStory: () -> Void
    let onShowInVault: () -> Void

    private var isArtReady: Bool { entry.isArtReady }
    private var isFullyComplete: Bool { entry.isFullyComplete }

    private var strokeColor: Color {
        if isSelected { return OmniTheme.highlight }
        if isFullyComplete { return OmniTheme.statusSuccess.opacity(0.75) }
        return OmniTheme.borderSubtle
    }

    private var flagTint: Color {
        switch entry.asset.workflowStage {
        case .rework: return OmniTheme.statusWarning
        case .upscaling: return OmniTheme.highlight
        case .ready: return OmniTheme.statusSuccess
        case nil: return OmniTheme.textSecondary
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            imageThumbnailHeader

            Text(entry.asset.filename)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(OmniTheme.textPrimary)
                .lineLimit(1)

            HStack(spacing: 4) {
                Menu {
                    Button("Art Ready ✓") { onSetStage(.ready) }
                    Button("Rework") { onSetStage(.rework) }
                    Button("Upscaling") { onSetStage(.upscaling) }
                    Divider()
                    Button("Open (Clear)") { onSetStage(nil) }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: isArtReady ? "paintbrush.fill" : "flag")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(flagTint)
                        Text(entry.asset.workflowStage?.displayName ?? "Open")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(entry.asset.workflowStage == nil ? OmniTheme.textSecondary : flagTint)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 6)
                    .frame(height: 24)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.75)))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(entry.asset.workflowStage != nil ? flagTint.opacity(0.55) : OmniTheme.borderSubtle, lineWidth: 0.7)
                    )
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .pointingHandCursor()

                Button(action: onToggleBubbles) {
                    Image(systemName: entry.isSpeechBubbleDone ? "text.bubble.fill" : "text.bubble")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(entry.isSpeechBubbleDone ? speechBubbleBlue : OmniTheme.textMuted)
                        .frame(width: 26, height: 24)
                        .background(RoundedRectangle(cornerRadius: 6).fill(entry.isSpeechBubbleDone ? speechBubbleBlue.opacity(0.16) : OmniTheme.bgCard.opacity(0.75)))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(entry.isSpeechBubbleDone ? speechBubbleBlue.opacity(0.55) : OmniTheme.borderSubtle, lineWidth: 0.7)
                        )
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .omniHelpOverlay(
                    title: "Speech Bubbles Status",
                    detail: entry.isSpeechBubbleDone ? "Bubbles Done ✓ (Click to mark Open)" : "Bubbles Open (Click to mark Done ✓)",
                    systemImage: "text.bubble.fill"
                )

                Spacer(minLength: 2)

                Button(action: onMoveUp) {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(canMoveUp ? OmniTheme.textPrimary : OmniTheme.textMuted.opacity(0.3))
                        .frame(width: 22, height: 24)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.65)))
                }
                .buttonStyle(.plain)
                .disabled(!canMoveUp)
                .pointingHandCursor()

                Button(action: onMoveDown) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(canMoveDown ? OmniTheme.textPrimary : OmniTheme.textMuted.opacity(0.3))
                        .frame(width: 22, height: 24)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.65)))
                }
                .buttonStyle(.plain)
                .disabled(!canMoveDown)
                .pointingHandCursor()

                Menu {
                    Button("Quick Look") { onQuickLook() }
                    Button(editorTitle) { onEditInAffinity() }
                    Button("Replace Image File…") { onReplaceFile() }
                    Button("Reveal in Finder") { onReveal() }
                    Divider()
                    Button("Show in Story") { onShowInStory() }
                    Button("Show in Vault") { onShowInVault() }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(OmniTheme.textSecondary)
                        .frame(width: 24, height: 24)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.75)))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .pointingHandCursor()
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(isSelected ? OmniTheme.burgundy.opacity(0.45) : OmniTheme.bgDeep.opacity(0.6))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(strokeColor, lineWidth: isSelected || isFullyComplete ? 1.5 : 1.0)
        )
        .onTapGesture(count: 2) { onQuickLook() }
        .onTapGesture { onSelect() }
        .onDrag { NSItemProvider(object: entry.asset.fileURL as NSURL) }
        .contextMenu {
            Button(isArtReady ? "Reopen Art" : "Mark Art Ready ✓") { onToggleFinished() }
            Button(entry.isSpeechBubbleDone ? "Mark Bubbles Open" : "Mark Bubbles Done ✓") { onToggleBubbles() }
            Menu("Art Status Flag") {
                Button("Art Ready ✓") { onSetStage(.ready) }
                Button("Rework") { onSetStage(.rework) }
                Button("Upscaling") { onSetStage(.upscaling) }
                Divider()
                Button("Open (Clear)") { onSetStage(nil) }
            }
            if canMoveUp || canMoveDown {
                Divider()
                if canMoveUp { Button("Move Earlier in Beat ↑") { onMoveUp() } }
                if canMoveDown { Button("Move Later in Beat ↓") { onMoveDown() } }
            }
            Divider()
            Button("Quick Look") { onQuickLook() }
            Button(editorTitle) { onEditInAffinity() }
            Button("Replace Image File…") { onReplaceFile() }
            Button("Reveal in Finder") { onReveal() }
            Divider()
            Button("Show in Story") { onShowInStory() }
            Button("Show in Vault") { onShowInVault() }
        }
        .pointingHandCursor()
    }

    private var imageThumbnailHeader: some View {
        ComicPageThumbnailView(
            cacheKey: entry.asset.id,
            fileURL: entry.asset.fileURL,
            maxPixelSize: 640,
            cornerRadius: 9
        )
        .overlay {
            VStack {
                HStack {
                    Text(String(format: "#%03d · %@", entry.globalPageNumber, entry.beat.title))
                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.black.opacity(0.75)))
                    Spacer(minLength: 4)
                }

                Spacer()

                if !entry.isFilePresent {
                    HStack {
                        statusBadge("MISSING FILE", color: OmniTheme.statusWarning)
                        Spacer()
                    }
                }
            }
            .padding(6)
        }
    }

    private func statusBadge(_ label: String, color: Color) -> some View {
        Text(label)
            .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
            .foregroundColor(.black)
            .padding(.horizontal, 6)
            .padding(.vertical, 2.5)
            .background(Capsule().fill(color))
    }
}
