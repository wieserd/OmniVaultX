import SwiftUI

public struct FinishStudioView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState

    @State private var collapsedChapterIds: Set<String> = []

    public init(vaultStore: VaultStore, navState: NavigationState) {
        self.vaultStore = vaultStore
        self.navState = navState
    }

    public var body: some View {
        Group {
            if navState.activeSubTab.id == "finish.affinity" {
                affinitySyncTab
            } else {
                workbenchTab
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
    }

    // MARK: - Finish Workbench (`finish.workbench`)

    private var workbenchTab: some View {
        let report = vaultStore.preFlightReport
        let allPages = vaultStore.orderedStoryPages
        let filteredPages = applyFilters(to: allPages)
        let groupedByChapter = Dictionary(grouping: filteredPages, by: \.chapter.id)

        return VStack(spacing: 0) {
            workbenchTopBar(report: report, shownCount: filteredPages.count, totalCount: allPages.count)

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
                                chapterFinishSection(
                                    summary: summary,
                                    pages: chapterPages
                                )
                            }
                        }
                    }
                    .padding(16)
                }
            }
        }
    }

    private func applyFilters(to pages: [StoryPageEntry]) -> [StoryPageEntry] {
        pages.filter { entry in
            if let cid = vaultStore.finishFilterChapterId, entry.chapter.id != cid {
                return false
            }
            switch vaultStore.finishFilterMode {
            case .all:
                return true
            case .unfinished:
                return !entry.asset.isFinished
            case .open:
                return entry.asset.workflowStage == nil
            case .rework:
                return entry.asset.workflowStage == .rework
            case .upscaling:
                return entry.asset.workflowStage == .upscaling
            case .finished:
                return entry.asset.isFinished
            }
        }
    }

    private func workbenchTopBar(report: PreFlightReport, shownCount: Int, totalCount: Int) -> some View {
        let pct = Int((report.completionRatio * 100.0).rounded())

        return VStack(spacing: 10) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text("REWORK & FINISH WORKBENCH")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .tracking(1.4)
                            .foregroundColor(OmniTheme.textPrimary)

                        Text("\(report.finishedCount) / \(report.totalPlaced) FINISHED ✓ (\(pct)%)")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(report.isReadyToPublish ? OmniTheme.statusSuccess : OmniTheme.highlight)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(OmniTheme.bgDeep.opacity(0.75)))
                            .overlay(Capsule().stroke(report.isReadyToPublish ? OmniTheme.statusSuccess.opacity(0.55) : OmniTheme.borderSubtle, lineWidth: 0.8))
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 4).fill(OmniTheme.bgDeep.opacity(0.75))
                            RoundedRectangle(cornerRadius: 4)
                                .fill(report.isReadyToPublish ? OmniTheme.statusSuccess : OmniTheme.highlight)
                                .frame(width: max(0, geo.size.width * report.completionRatio))
                        }
                    }
                    .frame(height: 5)
                    .frame(maxWidth: 360)
                }

                Spacer()

                Button {
                    vaultStore.syncExternalFileChanges(silentIfNone: false, force: true)
                } label: {
                    HStack(spacing: 5) {
                        OmniIcon(.refresh, size: 11, color: OmniTheme.highlight)
                        Text("Refresh Edits (⌘R)")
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

                Button {
                    navState.openSubTab("finish.affinity", in: .finish)
                } label: {
                    HStack(spacing: 5) {
                        OmniIcon(.folder, size: 11, color: .white)
                        Text("Affinity Sync")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }

            HStack(spacing: 8) {
                // Status Filter Pills
                HStack(spacing: 2) {
                    ForEach(FinishFilterMode.allCases) { mode in
                        let active = vaultStore.finishFilterMode == mode
                        Button {
                            vaultStore.finishFilterMode = mode
                        } label: {
                            Text(mode.label)
                                .font(.system(size: 11, weight: active ? .bold : .medium))
                                .foregroundColor(active ? .white : OmniTheme.textSecondary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 7)
                                        .fill(active ? (mode == .finished ? OmniTheme.statusSuccess.opacity(0.75) : OmniTheme.burgundy.opacity(0.85)) : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }
                .padding(2)
                .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgDeep.opacity(0.55)))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))

                // Chapter Filter Menu
                Menu {
                    Button("All Chapters") {
                        vaultStore.finishFilterChapterId = nil
                    }
                    if !vaultStore.storyChapters.isEmpty {
                        Divider()
                        ForEach(Array(vaultStore.storyChapters.enumerated()), id: \.element.id) { idx, ch in
                            Button(String(format: "%02d · %@", idx + 1, ch.title)) {
                                vaultStore.finishFilterChapterId = ch.id
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.tree, size: 11, color: OmniTheme.highlight)
                        Text(activeChapterFilterTitle)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(OmniTheme.textPrimary)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textSecondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.55)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .pointingHandCursor()

                Spacer()

                Text("\(shownCount) / \(totalCount) Pages")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var activeChapterFilterTitle: String {
        guard let cid = vaultStore.finishFilterChapterId,
              let idx = vaultStore.storyChapters.firstIndex(where: { $0.id == cid }) else {
            return "All Chapters"
        }
        return String(format: "%02d · %@", idx + 1, vaultStore.storyChapters[idx].title)
    }

    private func chapterFinishSection(
        summary: PreFlightChapterSummary,
        pages: [StoryPageEntry]
    ) -> some View {
        let isCollapsed = collapsedChapterIds.contains(summary.chapter.id)
        let chapterDone = summary.isChapterFinished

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

                        HStack(spacing: 4) {
                            if chapterDone {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 11))
                                    .foregroundColor(OmniTheme.statusSuccess)
                            }
                            Text("\(summary.finishedCount)/\(summary.totalPlaced) Finished")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(chapterDone ? OmniTheme.statusSuccess : OmniTheme.textSecondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(chapterDone ? OmniTheme.statusSuccess.opacity(0.16) : OmniTheme.bgCard.opacity(0.65)))

                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Button {
                    vaultStore.syncChapterToAffinity(summary.chapter)
                } label: {
                    Text("Sync Chapter")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.65)))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Button {
                    vaultStore.markChapterFinished(summary.chapter, finished: !chapterDone)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: chapterDone ? "arrow.uturn.backward" : "checkmark.circle.fill")
                            .font(.system(size: 10, weight: .bold))
                        Text(chapterDone ? "Reopen Chapter" : "Mark All ✓")
                            .font(.system(size: 10.5, weight: .bold))
                    }
                    .foregroundColor(chapterDone ? OmniTheme.textSecondary : .white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 7)
                            .fill(chapterDone ? OmniTheme.bgCard.opacity(0.6) : OmniTheme.statusSuccess.opacity(0.8))
                    )
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }

            if !isCollapsed {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 175, maximum: 225), spacing: 12)], spacing: 12) {
                    ForEach(pages) { entry in
                        FinishPageCardView(
                            entry: entry,
                            isSelected: vaultStore.selectedFinishPage?.id == entry.id,
                            editorTitle: vaultStore.externalEditorButtonTitle,
                            onSelect: {
                                vaultStore.selectedFinishPlacementId = entry.id
                            },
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
                            }
                        )
                    }
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 13).fill(OmniTheme.bgDeep.opacity(0.52)))
        .overlay(
            RoundedRectangle(cornerRadius: 13)
                .stroke(chapterDone ? OmniTheme.statusSuccess.opacity(0.45) : OmniTheme.borderSubtle, lineWidth: 1.0)
        )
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
            Text("Place images into Beats in Story first — they will appear here ready for Affinity rework and completion tracking.")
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
            Text("No Pages Match Current Finish Filters")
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
                        Text("Sync All Chapters for Affinity")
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
                                Button(asset.isFinished ? "Reopen (Unfinished)" : "Mark Finished ✓") {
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

// MARK: - Finish Page Card

private struct FinishPageCardView: View {
    let entry: StoryPageEntry
    let isSelected: Bool
    let editorTitle: String
    let onSelect: () -> Void
    let onQuickLook: () -> Void
    let onToggleFinished: () -> Void
    let onSetStage: (WorkflowStage?) -> Void
    let onEditInAffinity: () -> Void
    let onReplaceFile: () -> Void
    let onReveal: () -> Void

    private var isFinished: Bool { entry.asset.isFinished }

    private var strokeColor: Color {
        if isSelected { return OmniTheme.highlight }
        if isFinished { return OmniTheme.statusSuccess.opacity(0.75) }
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

            HStack(spacing: 5) {
                Text("\(entry.asset.width)×\(entry.asset.height)")
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundColor(entry.asset.width > 0 && min(entry.asset.width, entry.asset.height) < 1200 ? OmniTheme.statusWarning : OmniTheme.textMuted)
                    .lineLimit(1)

                Spacer(minLength: 4)

                Button {
                    onEditInAffinity()
                } label: {
                    Image(systemName: "paintbrush.pointed.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 26, height: 24)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.burgundy.opacity(0.9)))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.7))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .omniHelpOverlay(
                    title: editorTitle,
                    detail: "Opens this page directly in your external editor. Saved changes sync back into OmniVaultX automatically.",
                    systemImage: "paintbrush.pointed.fill"
                )

                Menu {
                    Button("Mark Finished ✓") { onSetStage(.ready) }
                    Button("Flag: Rework") { onSetStage(.rework) }
                    Button("Flag: Upscaling") { onSetStage(.upscaling) }
                    Divider()
                    Button("Clear Flag (Open)") { onSetStage(nil) }
                } label: {
                    Image(systemName: entry.asset.workflowStage != nil ? "flag.fill" : "flag")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(flagTint)
                        .frame(width: 26, height: 24)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.75)))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(entry.asset.workflowStage != nil ? flagTint.opacity(0.6) : OmniTheme.borderSubtle, lineWidth: 0.7)
                        )
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .pointingHandCursor()
                .omniHelpOverlay(
                    title: "Workflow Status Flag",
                    detail: "Set or clear an optional stage (Rework, Upscaling, or Finished) to track what still needs attention.",
                    systemImage: "flag.fill"
                )

                Button {
                    onReplaceFile()
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)
                        .frame(width: 26, height: 24)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.75)))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .omniHelpOverlay(
                    title: "Replace Image File",
                    detail: "Swaps in a reworked or upscaled image from disk while keeping Story placement, tags, and metadata intact.",
                    systemImage: "arrow.triangle.2.circlepath"
                )
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(isSelected ? OmniTheme.burgundy.opacity(0.45) : OmniTheme.bgDeep.opacity(0.6))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(strokeColor, lineWidth: isSelected || isFinished ? 1.5 : 1.0)
        )
        .onTapGesture(count: 2) { onQuickLook() }
        .onTapGesture { onSelect() }
        .onDrag { NSItemProvider(object: entry.asset.fileURL as NSURL) }
        .contextMenu {
            Button(isFinished ? "Reopen (Unfinished)" : "Mark Finished ✓") { onToggleFinished() }
            Menu("Workflow Flag") {
                Button("Finished ✓") { onSetStage(.ready) }
                Button("Rework") { onSetStage(.rework) }
                Button("Upscaling") { onSetStage(.upscaling) }
                Divider()
                Button("Open (Clear Flag)") { onSetStage(nil) }
            }
            Divider()
            Button("Quick Look") { onQuickLook() }
            Button(editorTitle) { onEditInAffinity() }
            Button("Replace Image File…") { onReplaceFile() }
            Button("Reveal in Finder") { onReveal() }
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
                HStack(spacing: 5) {
                    Text(String(format: "#%02d · %@", entry.globalPageNumber, entry.beat.title))
                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.black.opacity(0.75)))

                    Spacer(minLength: 4)

                    Button {
                        onToggleFinished()
                    } label: {
                        Image(systemName: isFinished ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(isFinished ? OmniTheme.statusSuccess : .white.opacity(0.88))
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Color.black.opacity(0.72)))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .omniHelpOverlay(
                        title: isFinished ? "Reopen Page" : "Mark Page Finished",
                        detail: isFinished
                            ? "Removes the Finished status and hides the green checkmark in Story & Publish."
                            : "Marks this page publication-ready and shows a green checkmark in Story & Publish.",
                        systemImage: isFinished ? "arrow.uturn.backward.circle.fill" : "checkmark.circle.fill"
                    )
                }

                Spacer()

                HStack {
                    if !entry.isFilePresent {
                        statusBadge("MISSING FILE", color: OmniTheme.statusWarning)
                    } else if let stage = entry.asset.workflowStage, stage != .ready {
                        statusBadge(
                            stage.displayName.uppercased(),
                            color: stage == .rework ? OmniTheme.statusWarning : OmniTheme.highlight
                        )
                    }
                    Spacer()

                    let trimmedNotes = entry.placement.notes.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmedNotes.isEmpty {
                        Image(systemName: "text.bubble.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(OmniTheme.highlight.opacity(0.9)))
                            .omniHelpOverlay(
                                title: "Speech Bubbles & Notes",
                                detail: trimmedNotes,
                                systemImage: "text.bubble.fill"
                            )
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
