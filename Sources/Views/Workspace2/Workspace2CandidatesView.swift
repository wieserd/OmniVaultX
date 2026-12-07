import SwiftUI
import UniformTypeIdentifiers

public struct Workspace2CandidatesView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var w2Store: Workspace2Store

    @State private var isDropTargeted: Bool = false
    @State private var showPickFromVault: Bool = false

    public init(vaultStore: VaultStore, w2Store: Workspace2Store) {
        self.vaultStore = vaultStore
        self.w2Store = w2Store
    }

    private var visiblePages: [W2Page] {
        if let chId = w2Store.candidatesChapterFilterId {
            return w2Store.pages(forChapterId: chId)
        }
        return w2Store.chapters.flatMap { w2Store.pages(forChapterId: $0.id) }
    }

    public var body: some View {
        HStack(spacing: 12) {
            pageSidebar
                .frame(width: 248)
                .frame(maxHeight: .infinity)

            candidateMainCanvas
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $showPickFromVault) {
            if let page = w2Store.selectedPage {
                let existingAssetIds = Set(w2Store.candidates(forPageId: page.id).compactMap(\.assetId))
                W2PickFromVaultSheet(
                    vaultStore: vaultStore,
                    title: "Attach Vault Asset to Page \(page.pageNumber)",
                    subtitle: "Select an existing project image to add as the next candidate version without moving or overwriting existing files.",
                    excludedAssetIds: existingAssetIds
                ) { asset in
                    w2Store.attachVaultAssetAsCandidate(asset, forPageId: page.id)
                }
            }
        }
    }

    // MARK: - Left Page Selector

    private var pageSidebar: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("PAGES & VERSIONS")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(1.1)
                .foregroundColor(OmniTheme.textSecondary)

            OmniDropdownMenu(
                selection: $w2Store.candidatesChapterFilterId,
                options: [OmniDropdownOption<String?>(nil, label: "All Chapters")]
                    + w2Store.chapters.map { OmniDropdownOption<String?>($0.id, label: "Ch \($0.chapterNumber): \($0.title)") },
                placeholder: "All Chapters"
            )

            if visiblePages.isEmpty {
                W2EmptyStateView(
                    icon: .storyboard,
                    title: "No Pages Planned",
                    message: "Create a chapter & pages in Planner before importing image candidates."
                )
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(visiblePages) { page in
                            let isSelected = w2Store.selectedPage?.id == page.id
                            let versions = w2Store.candidates(forPageId: page.id)
                            let winner = w2Store.selectedCandidate(forPage: page)
                            let ch = w2Store.chapters.first(where: { $0.id == page.chapterId })

                            Button {
                                w2Store.selectPage(page.id)
                            } label: {
                                HStack(spacing: 8) {
                                    if let winner {
                                        ComicPageThumbnailView(
                                            cacheKey: "w2cand-\(winner.id)",
                                            fileURL: winner.fileURL,
                                            maxPixelSize: 120,
                                            cornerRadius: 6
                                        )
                                        .frame(width: 30, height: 42)
                                    } else {
                                        RoundedRectangle(cornerRadius: 6)
                                            .fill(OmniTheme.bgDeep.opacity(0.7))
                                            .frame(width: 30, height: 42)
                                            .overlay(
                                                Text("P\(page.pageNumber)")
                                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                                    .foregroundColor(OmniTheme.textMuted)
                                            )
                                    }

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Ch \(ch?.chapterNumber ?? 1) · Page \(page.pageNumber)")
                                            .font(.system(size: 11.5, weight: .semibold))
                                            .foregroundColor(OmniTheme.textPrimary)
                                        HStack(spacing: 5) {
                                            Text("\(versions.count) ver\(versions.count == 1 ? "" : "s")")
                                                .font(.system(size: 9.5, design: .monospaced))
                                                .foregroundColor(OmniTheme.textMuted)
                                            if winner != nil {
                                                Text("· Winner Locked")
                                                    .font(.system(size: 9.5, weight: .semibold))
                                                    .foregroundColor(OmniTheme.statusSuccess)
                                            }
                                        }
                                    }

                                    Spacer()
                                }
                                .padding(7)
                                .glassCard(cornerRadius: 8, isSelected: isSelected)
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                        }
                    }
                }
            }
        }
        .padding(14)
        .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
    }

    // MARK: - Candidate Main Area

    @ViewBuilder
    private var candidateMainCanvas: some View {
        if let page = w2Store.selectedPage {
            let pageCandidates = w2Store.candidates(forPageId: page.id)

            VStack(spacing: 12) {
                headerAndToolbar(page: page, candidates: pageCandidates)

                if w2Store.isCompareMode {
                    compareGridView(page: page, candidates: pageCandidates)
                } else {
                    galleryGridView(page: page, candidates: pageCandidates)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(isDropTargeted ? OmniTheme.highlight : Color.clear, lineWidth: 2.0)
            )
            .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                W2FileDropHelper.handleDrop(providers: providers) { urls in
                    w2Store.importCandidateFiles(urls: urls, forPageId: page.id)
                }
            }
        } else {
            W2EmptyStateView(
                icon: .photo,
                title: "Select a Page",
                message: "Select a page on the left to drop generated versions, compare them side by side, and choose one winner."
            )
            .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
        }
    }

    private func headerAndToolbar(page: W2Page, candidates: [W2PageCandidate]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text("PAGE \(page.pageNumber) CANDIDATES")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(OmniTheme.textPrimary)
                        W2PillBadge(page.imageStatus.displayName, color: page.selectedCandidateId != nil ? OmniTheme.statusSuccess : OmniTheme.accentTeal)
                        Text("Non-destructive history: \(candidates.count) version\(candidates.count == 1 ? "" : "s")")
                            .font(.system(size: 11))
                            .foregroundColor(OmniTheme.textSecondary)
                    }

                    Text(page.sceneDescription.isEmpty ? "No scene description entered yet." : page.sceneDescription)
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textMuted)
                        .lineLimit(1)
                }

                Spacer()

                Button {
                    w2Store.copyPromptToPasteboard(for: page)
                } label: {
                    HStack(spacing: 4) {
                        OmniIcon(.copy, size: 10.5, color: OmniTheme.textPrimary)
                        Text("Copy Prompt")
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Button {
                    showPickFromVault = true
                } label: {
                    HStack(spacing: 4) {
                        OmniIcon(.vault, size: 10.5, color: OmniTheme.textPrimary)
                        Text("Pick from Vault…")
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Button {
                    w2Store.openCandidateFilePicker(forPageId: page.id)
                } label: {
                    HStack(spacing: 5) {
                        OmniIcon(.plus, size: 10.5, color: .white)
                        Text("Import Files…")
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }

            HStack {
                OmniSegmentedPicker(
                    selection: $w2Store.isCompareMode,
                    options: [
                        (false, "Gallery (\(candidates.count))"),
                        (true, "Compare (\(w2Store.compareCandidateIds.count)/4)")
                    ],
                    compact: true
                )
                .frame(width: 245)

                Spacer()

                if !w2Store.compareCandidateIds.isEmpty {
                    Button("Clear Compare") {
                        w2Store.compareCandidateIds.removeAll()
                        w2Store.isCompareMode = false
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(OmniTheme.textSecondary)
                    .pointingHandCursor()
                }
            }
        }
        .padding(12)
        .glassCard(cornerRadius: 11)
    }

    @ViewBuilder
    private func galleryGridView(page: W2Page, candidates: [W2PageCandidate]) -> some View {
        if candidates.isEmpty {
            W2EmptyStateView(
                icon: .photo,
                title: "Drop Candidate Images for Page \(page.pageNumber)",
                message: "Drag & drop renders anywhere here, click Import Files…, or link an image from your shared project Vault. Every import becomes a new v1, v2, v3… version without overwriting prior results.",
                actionTitle: "Import Candidate Images…"
            ) {
                w2Store.openCandidateFilePicker(forPageId: page.id)
            }
        } else {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 185, maximum: 230), spacing: 12)], spacing: 12) {
                    ForEach(candidates) { cand in
                        let isInspectorSelected = w2Store.selectedCandidate?.id == cand.id
                        let inCompare = w2Store.compareCandidateIds.contains(cand.id)

                        VStack(alignment: .leading, spacing: 8) {
                            ZStack(alignment: .topLeading) {
                                ComicPageThumbnailView(
                                    cacheKey: "w2cand-\(cand.id)",
                                    fileURL: cand.fileURL,
                                    maxPixelSize: 420,
                                    cornerRadius: 8
                                )
                                .frame(height: 210)
                                .onTapGesture(count: 2) {
                                    w2Store.openQuickLook(for: cand)
                                }

                                HStack {
                                    W2PillBadge("v\(cand.versionNumber)", color: cand.isSelected ? OmniTheme.statusSuccess : OmniTheme.highlight)
                                    Spacer()
                                    if cand.isSelected {
                                        W2PillBadge("WINNER", color: OmniTheme.statusSuccess, icon: "checkmark.circle.fill")
                                    } else if cand.isRejected {
                                        W2PillBadge("REJECTED", color: OmniTheme.crimson)
                                    }
                                }
                                .padding(7)
                            }

                            HStack {
                                Text(cand.originalFilename)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(1)
                                Spacer()
                                if cand.width > 0 {
                                    Text("\(cand.width)×\(cand.height)")
                                        .font(.system(size: 9.5, design: .monospaced))
                                        .foregroundColor(OmniTheme.textMuted)
                                }
                            }

                            HStack(spacing: 6) {
                                Button(cand.isSelected ? "Winner" : "Select Winner") {
                                    w2Store.markCandidateAsSelected(cand)
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundColor(cand.isSelected ? OmniTheme.statusSuccess : .white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(cand.isSelected ? AnyShapeStyle(OmniTheme.statusSuccess.opacity(0.18)) : AnyShapeStyle(OmniTheme.redGradient))
                                )
                                .pointingHandCursor()

                                Spacer()

                                Button {
                                    w2Store.toggleCompareCandidate(cand.id)
                                } label: {
                                    Text(inCompare ? "In Compare" : "+ Compare")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundColor(inCompare ? OmniTheme.accentTeal : OmniTheme.textSecondary)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 5)
                                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.7)))
                                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(inCompare ? OmniTheme.accentTeal.opacity(0.6) : OmniTheme.borderSubtle, lineWidth: 0.8))
                                }
                                .buttonStyle(.plain)
                                .pointingHandCursor()
                            }
                        }
                        .padding(9)
                        .glassCard(cornerRadius: 11, isSelected: isInspectorSelected)
                        .contentShape(RoundedRectangle(cornerRadius: 11))
                        .onTapGesture {
                            w2Store.selectCandidate(cand.id)
                        }
                    }
                }
                .padding(4)
            }
        }
    }

    @ViewBuilder
    private func compareGridView(page: W2Page, candidates: [W2PageCandidate]) -> some View {
        let compareTargets: [W2PageCandidate] = {
            if w2Store.compareCandidateIds.isEmpty {
                return Array(candidates.prefix(2))
            }
            return w2Store.compareCandidateIds.compactMap { id in candidates.first(where: { $0.id == id }) }
        }()

        if compareTargets.isEmpty {
            W2EmptyStateView(
                icon: .photo,
                title: "Select Up to 4 Versions to Compare",
                message: "Switch back to Gallery and click '+ Compare' on the versions you want to inspect side by side."
            )
        } else {
            ScrollView {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(compareTargets) { cand in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                W2PillBadge("v\(cand.versionNumber)", color: OmniTheme.highlight)
                                if cand.isSelected {
                                    W2PillBadge("WINNER", color: OmniTheme.statusSuccess)
                                }
                                Spacer()
                                Button("Pick Winner") {
                                    w2Store.markCandidateAsSelected(cand)
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
                                .pointingHandCursor()
                            }

                            ComicPageThumbnailView(
                                cacheKey: "w2cand-\(cand.id)",
                                fileURL: cand.fileURL,
                                maxPixelSize: 720,
                                cornerRadius: 9
                            )
                            .onTapGesture(count: 2) {
                                w2Store.openQuickLook(for: cand)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text(cand.originalFilename)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(1)
                                if let seed = cand.seed, !seed.isEmpty {
                                    Text("Seed: \(seed)")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundColor(OmniTheme.textSecondary)
                                }
                                if !cand.rejectionNote.isEmpty {
                                    Text("Reject note: \(cand.rejectionNote)")
                                        .font(.system(size: 10))
                                        .foregroundColor(OmniTheme.crimson)
                                }
                            }
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .top)
                        .glassCard(cornerRadius: 11, isSelected: cand.isSelected)
                    }
                }
                .padding(4)
            }
        }
    }
}
