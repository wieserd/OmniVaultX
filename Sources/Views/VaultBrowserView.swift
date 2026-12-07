import SwiftUI
import UniformTypeIdentifiers

public struct VaultBrowserView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState

    @State private var showTagFilterPicker: Bool = false
    @State private var tagSearchQuery: String = ""
    @State private var expandedTagCategories: Set<String> = []
    @State private var newTagInput: String = ""
    @State private var newTagCategory: String = "custom"
    @State private var lastAnchorAssetId: String? = nil
    @State private var isDropTargeted: Bool = false

    public init(vaultStore: VaultStore, navState: NavigationState) {
        self.vaultStore = vaultStore
        self.navState = navState
    }

    public var body: some View {
        VStack(spacing: 0) {
            if navState.activeSubTab.id == "vault.overview" {
                VaultOverviewView(vaultStore: vaultStore, navState: navState)
            } else if navState.activeSubTab.id == "vault.tags" {
                tagManagerView
            } else {
                assetsBrowserView
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
    }

    // MARK: - Assets Browser

    private var assetsBrowserView: some View {
        let results = vaultStore.filteredAssets

        return VStack(spacing: 0) {
            filterHeaderBar(resultCount: results.count)

            Rectangle()
                .fill(OmniTheme.borderSubtle)
                .frame(height: 1)

            if vaultStore.assets.isEmpty {
                emptyVaultState
            } else if results.isEmpty {
                noMatchesState
            } else {
                ScrollView {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: vaultStore.thumbnailSize, maximum: vaultStore.thumbnailSize + 45), spacing: 14)],
                        spacing: 14
                    ) {
                        ForEach(results) { asset in
                            vaultCard(for: asset, in: results)
                        }
                    }
                    .padding(EdgeInsets(top: 16, leading: 16, bottom: vaultStore.selectedAssetIds.count >= 2 ? 78 : 16, trailing: 16))
                }
            }
        }
        .overlay(alignment: .bottom) {
            if vaultStore.selectedAssetIds.count >= 2 {
                floatingBatchBar
                    .padding(.bottom, 14)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(isDropTargeted ? OmniTheme.highlight : Color.clear, lineWidth: 2.0)
                .padding(4)
        )
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            W2FileDropHelper.handleDrop(providers: providers) { urls in
                vaultStore.ingestToTriage(urls: urls)
            }
        }
        .animation(.smooth(duration: 0.2), value: vaultStore.selectedAssetIds.count >= 2)
    }

    private func vaultCard(for asset: VaultAsset, in results: [VaultAsset]) -> some View {
        VaultAssetCardView(
            asset: asset,
            characterName: vaultStore.characterName(for: asset.characterId),
            editorTitle: vaultStore.externalEditorButtonTitle,
            isSelected: vaultStore.selectedAssetIds.contains(asset.id),
            onSelect: {
                let flags = NSEvent.modifierFlags
                if flags.contains(.shift), let anchor = lastAnchorAssetId {
                    selectRange(from: anchor, to: asset.id, in: results)
                } else {
                    vaultStore.selectVaultAsset(asset, multiSelect: flags.contains(.command))
                    lastAnchorAssetId = asset.id
                }
            },
            onQuickLook: {
                vaultStore.selectVaultAsset(asset, multiSelect: false)
                vaultStore.quickLookAsset = asset
            },
            onAutoTag: {
                vaultStore.prepareAutoTagProposals(for: [asset])
            },
            onSetStage: { stage in
                vaultStore.setWorkflowStage(stage, forAssetIds: [asset.id])
            },
            onEditInAffinity: {
                vaultStore.selectVaultAsset(asset, multiSelect: false)
                vaultStore.editAssetInAffinity(asset)
            },
            onReplaceFile: {
                vaultStore.selectVaultAsset(asset, multiSelect: false)
                vaultStore.openReplaceFilePicker(for: asset)
            },
            onReveal: {
                vaultStore.revealInFinder(asset.fileURL)
            },
            onRename: {
                vaultStore.renamingAsset = asset
            },
            onTrash: {
                vaultStore.trashConfirmAsset = asset
            }
        )
    }

    private func filterHeaderBar(resultCount: Int) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                // Search field
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12))
                        .foregroundColor(OmniTheme.highlight)

                    TextField("Filename, Tag, Character, or Prompt…", text: $vaultStore.searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .foregroundColor(OmniTheme.textPrimary)

                    if !vaultStore.searchQuery.isEmpty {
                        Button {
                            vaultStore.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundColor(OmniTheme.textMuted)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(OmniTheme.bgDeep.opacity(0.6)))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))

                // Story Usage Pills
                HStack(spacing: 2) {
                    ForEach(StoryUsageFilter.allCases, id: \.self) { mode in
                        let active = vaultStore.filterStoryUsage == mode
                        Button {
                            vaultStore.filterStoryUsage = mode
                        } label: {
                            Text(mode.label)
                                .font(.system(size: 11, weight: active ? .semibold : .medium))
                                .foregroundColor(active ? .white : OmniTheme.textSecondary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(active ? OmniTheme.burgundy.opacity(0.85) : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }
                .padding(2)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(OmniTheme.bgDeep.opacity(0.55)))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))

                // Character Filter Menu
                Menu {
                    Button("All Characters (\(vaultStore.assets.count))") {
                        vaultStore.filterCharacterId = nil
                    }
                    Button("No Character (\(vaultStore.unassignedAssetCount))") {
                        vaultStore.filterCharacterId = "__none__"
                    }
                    if !vaultStore.characters.isEmpty {
                        Divider()
                        ForEach(vaultStore.characters) { char in
                            Button("\(char.name) (\(vaultStore.assetCount(forCharacterId: char.id)))") {
                                vaultStore.filterCharacterId = char.id
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.characters, size: 11, color: OmniTheme.highlight)
                        Text(activeCharacterFilterLabel)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(OmniTheme.textPrimary)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textSecondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(vaultStore.filterCharacterId != nil ? OmniTheme.burgundy.opacity(0.55) : OmniTheme.bgDeep.opacity(0.55))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(vaultStore.filterCharacterId != nil ? OmniTheme.highlight.opacity(0.5) : OmniTheme.borderSubtle, lineWidth: 1.0)
                    )
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .pointingHandCursor()

                // Tag Filter Picker Button
                Button {
                    showTagFilterPicker.toggle()
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.tag, size: 11, color: OmniTheme.highlight)
                        Text("Tag Filter")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(OmniTheme.textPrimary)
                        if !vaultStore.filterTags.isEmpty {
                            Text("\(vaultStore.filterTags.count)")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(OmniTheme.highlight))
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(!vaultStore.filterTags.isEmpty ? OmniTheme.burgundy.opacity(0.55) : OmniTheme.bgDeep.opacity(0.55))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(!vaultStore.filterTags.isEmpty ? OmniTheme.highlight.opacity(0.5) : OmniTheme.borderSubtle, lineWidth: 1.0)
                    )
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .popover(isPresented: $showTagFilterPicker) {
                    CategorizedTagPickerView(
                        vaultStore: vaultStore,
                        title: "FILTER VAULT BY TAGS",
                        selectedTags: vaultStore.filterTags,
                        onToggle: { tagName in
                            vaultStore.toggleVaultTagFilter(tagName)
                        },
                        onCreateCustomTag: nil
                    )
                }

                // Auto-Tag Button
                Button {
                    let targets = vaultStore.selectedAssetIds.isEmpty
                        ? vaultStore.filteredAssets
                        : vaultStore.assets.filter { vaultStore.selectedAssetIds.contains($0.id) }
                    vaultStore.prepareAutoTagProposals(for: targets)
                } label: {
                    HStack(spacing: 5) {
                        OmniIcon(.sparkle, size: 11, color: OmniTheme.highlight)
                        Text("Auto-Tag")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(OmniTheme.bgDeep.opacity(0.55)))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
                }
                .buttonStyle(.plain)
                .disabled(vaultStore.assets.isEmpty)
                .pointingHandCursor()
                .help("Scan positive AI prompts & filenames for tags and characters")

                // Import Images / Folder Button (auto-routes OmniVaultX images straight to Vault)
                Button {
                    vaultStore.openFilePickerForTriage()
                } label: {
                    HStack(spacing: 5) {
                        OmniIcon(.plus, size: 11, color: OmniTheme.highlight)
                        Text("Import")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(OmniTheme.bgDeep.opacity(0.55)))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
                }
                .buttonStyle(.plain)
                .disabled(vaultStore.batchProgress != nil)
                .pointingHandCursor()
                .help("Import images or folders (OmniVaultX-tagged images go straight to Vault; new images go to Triage)")

                // Zoom slider
                HStack(spacing: 5) {
                    Image(systemName: "square.grid.3x3")
                        .font(.system(size: 10))
                        .foregroundColor(OmniTheme.textMuted)
                    Slider(value: $vaultStore.thumbnailSize, in: 120...280, step: 10)
                        .frame(width: 70)
                        .tint(OmniTheme.highlight)
                }

                Text("\(resultCount) / \(vaultStore.assets.count)")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(OmniTheme.textSecondary)
                    .fixedSize()
            }

            // Row 2: Shown only when filters are active
            if vaultStore.hasActiveVaultFilters {
                HStack(spacing: 8) {
                    if vaultStore.filterQuickIssue != .none {
                        Button {
                            vaultStore.filterQuickIssue = .none
                        } label: {
                            HStack(spacing: 5) {
                                Text(vaultStore.filterQuickIssue.label)
                                    .font(.system(size: 11, weight: .semibold))
                                Image(systemName: "xmark")
                                    .font(.system(size: 8.5, weight: .bold))
                            }
                            .foregroundColor(.black)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(OmniTheme.statusWarning))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }

                    if let modelFilter = vaultStore.filterModelName {
                        Button {
                            vaultStore.filterModelName = nil
                        } label: {
                            HStack(spacing: 5) {
                                Text("Model: \(modelFilter == "__unknown__" ? "Unknown" : modelFilter)")
                                    .font(.system(size: 11, weight: .semibold))
                                    .lineLimit(1)
                                Image(systemName: "xmark")
                                    .font(.system(size: 8.5, weight: .bold))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(OmniTheme.burgundy.opacity(0.85)))
                            .overlay(Capsule().stroke(OmniTheme.highlight.opacity(0.65), lineWidth: 0.9))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }

                    if let toolFilter = vaultStore.filterSourceTool {
                        Button {
                            vaultStore.filterSourceTool = nil
                        } label: {
                            HStack(spacing: 5) {
                                Text("Tool: \(toolFilter)")
                                    .font(.system(size: 11, weight: .semibold))
                                    .lineLimit(1)
                                Image(systemName: "xmark")
                                    .font(.system(size: 8.5, weight: .bold))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(OmniTheme.burgundy.opacity(0.85)))
                            .overlay(Capsule().stroke(OmniTheme.highlight.opacity(0.65), lineWidth: 0.9))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }

                    if let idSubset = vaultStore.filterAssetIds {
                        Button {
                            vaultStore.filterAssetIds = nil
                        } label: {
                            HStack(spacing: 5) {
                                Text("Subset (\(idSubset.count))")
                                    .font(.system(size: 11, weight: .semibold))
                                Image(systemName: "xmark")
                                    .font(.system(size: 8.5, weight: .bold))
                            }
                            .foregroundColor(.black)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(OmniTheme.statusWarning))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }

                    if !vaultStore.filterTags.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(vaultStore.filterTags.sorted(), id: \.self) { tagName in
                                    Button {
                                        withAnimation(.smooth(duration: 0.15)) {
                                            vaultStore.toggleVaultTagFilter(tagName)
                                        }
                                    } label: {
                                        HStack(spacing: 5) {
                                            Text("#\(tagName)")
                                                .font(.system(size: 11, weight: .semibold))
                                            Image(systemName: "xmark")
                                                .font(.system(size: 8.5, weight: .bold))
                                        }
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .background(Capsule().fill(OmniTheme.burgundy.opacity(0.85)))
                                        .overlay(Capsule().stroke(OmniTheme.highlight.opacity(0.65), lineWidth: 0.9))
                                    }
                                    .buttonStyle(.plain)
                                    .pointingHandCursor()
                                }
                            }
                        }
                    } else {
                        Spacer()
                    }

                    Button {
                        vaultStore.clearVaultFilters()
                    } label: {
                        Text("Reset Filters")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(OmniTheme.highlight)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(OmniTheme.burgundy.opacity(0.45)))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var activeCharacterFilterLabel: String {
        guard let cf = vaultStore.filterCharacterId else { return "All Characters" }
        if cf == "__none__" { return "No Character" }
        return vaultStore.characterName(for: cf) ?? "Character"
    }

    private var floatingBatchBar: some View {
        let selectedIds = vaultStore.selectedAssetIds
        let selectedAssets = vaultStore.filteredAssets.filter { selectedIds.contains($0.id) }
        let targetAssets = selectedAssets.isEmpty ? vaultStore.assets.filter { selectedIds.contains($0.id) } : selectedAssets

        return HStack(spacing: 10) {
            Text("\(targetAssets.count) selected")
                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.highlight)
                .padding(.horizontal, 6)

            Divider().frame(height: 18).overlay(OmniTheme.borderSubtle)

            Button {
                vaultStore.prepareAutoTagProposals(for: targetAssets)
            } label: {
                HStack(spacing: 5) {
                    OmniIcon(.sparkle, size: 11, color: .white)
                    Text("Auto-Tag")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()

            Button {
                vaultStore.openBatchRename(for: targetAssets)
            } label: {
                HStack(spacing: 5) {
                    OmniIcon(.file, size: 11, color: OmniTheme.textPrimary)
                    Text("Batch Rename")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.75)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()

            Menu {
                Button("No Character") {
                    vaultStore.assignCharacterToAssets(nil, assetIds: selectedIds)
                }
                if !vaultStore.characters.isEmpty {
                    Divider()
                    ForEach(vaultStore.characters) { char in
                        Button(char.name) {
                            vaultStore.assignCharacterToAssets(char.id, assetIds: selectedIds)
                        }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    OmniIcon(.characters, size: 11, color: OmniTheme.highlight)
                    Text("Character")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(OmniTheme.textPrimary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.75)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .pointingHandCursor()

            Menu {
                ForEach(WorkflowStage.allCases) { stage in
                    Button(stage.displayName) {
                        vaultStore.setWorkflowStage(stage, forAssetIds: selectedIds)
                    }
                }
                Divider()
                Button("Clear Stage") {
                    vaultStore.setWorkflowStage(nil, forAssetIds: selectedIds)
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "tag.circle")
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.highlight)
                    Text("Stage")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(OmniTheme.textPrimary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.75)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .pointingHandCursor()

            Button {
                vaultStore.batchTrashConfirmAssets = targetAssets
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(OmniTheme.highlight)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.75)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.highlight.opacity(0.4), lineWidth: 0.9))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .help("Move selected images to Trash")

            Button {
                vaultStore.selectedAssetIds.removeAll()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(OmniTheme.textSecondary)
                    .padding(6)
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .help("Clear Selection")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(
            Capsule()
                .fill(Color.black.opacity(0.86))
                .overlay(Capsule().stroke(OmniTheme.highlight.opacity(0.5), lineWidth: 1.0))
                .shadow(color: Color.black.opacity(0.6), radius: 14, y: 6)
        )
    }

    private func selectRange(from startId: String, to endId: String, in list: [VaultAsset]) {
        guard let i1 = list.firstIndex(where: { $0.id == startId }),
              let i2 = list.firstIndex(where: { $0.id == endId }) else {
            vaultStore.selectedAssetIds = [endId]
            vaultStore.focusedAssetId = endId
            return
        }
        let low = min(i1, i2)
        let high = max(i1, i2)
        vaultStore.selectedAssetIds = Set(list[low...high].map(\.id))
        vaultStore.focusedAssetId = endId
    }

    private var emptyVaultState: some View {
        VStack(spacing: 16) {
            Spacer()
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(OmniTheme.burgundy.opacity(0.45))
                    .frame(width: 64, height: 64)
                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 1.0))
                OmniIcon(.vault, size: 26, color: OmniTheme.highlight, hasGlow: true)
            }
            Text("Your Vault is Empty")
                .font(.system(size: 19, weight: .semibold, design: .rounded))
                .foregroundColor(OmniTheme.textPrimary)
            Text("Drop new images into Triage, sort out rejects, and commit the keepers cleanly here.")
                .font(.system(size: 12.5))
                .foregroundColor(OmniTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            HStack(spacing: 10) {
                Button {
                    withAnimation(.smooth(duration: 0.2)) {
                        navState.selectMode(.triage)
                    }
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.inbox, size: 13, color: .white)
                        Text("Go to Triage")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.redGradient))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(OmniTheme.highlight.opacity(0.7), lineWidth: 1.0))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Button {
                    vaultStore.openFilePickerForTriage()
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.plus, size: 12, color: OmniTheme.highlight)
                        Text("Import Images / Folder")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                    }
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

    private var noMatchesState: some View {
        VStack(spacing: 14) {
            Spacer()
            OmniIcon(.search, size: 28, color: OmniTheme.textMuted)
            Text("No Matches for Current Filters")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundColor(OmniTheme.textPrimary)
            Button {
                vaultStore.clearVaultFilters()
            } label: {
                Text("Reset Filters")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.burgundy.opacity(0.85)))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.highlight.opacity(0.55), lineWidth: 1.0))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Ordered Category Tag Library Sub-Tab

    private var tagManagerView: some View {
        let groups = vaultStore.groupedTags(matching: tagSearchQuery)
        let isSearching = !tagSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let totalMatched = groups.reduce(0) { $0 + $1.tags.count }
        let allExpanded = !groups.isEmpty && groups.allSatisfy { expandedTagCategories.contains($0.category.id) || isSearching }

        return VStack(spacing: 0) {
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 12))
                            .foregroundColor(OmniTheme.highlight)

                        TextField("Search 600+ tags across \(TagTaxonomy.categories.count) categories…", text: $tagSearchQuery)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12))
                            .foregroundColor(OmniTheme.textPrimary)

                        if !tagSearchQuery.isEmpty {
                            Button {
                                tagSearchQuery = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 12))
                                    .foregroundColor(OmniTheme.textMuted)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgDeep.opacity(0.6)))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))

                    Text("\(totalMatched) Tags")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.highlight)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(OmniTheme.bgDeep.opacity(0.6)))

                    Button {
                        withAnimation(.smooth(duration: 0.2)) {
                            if allExpanded {
                                expandedTagCategories.removeAll()
                            } else {
                                expandedTagCategories = Set(groups.map { $0.category.id })
                            }
                        }
                    } label: {
                        Text(allExpanded ? "Collapse All" : "Expand All")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }

                // Inline Custom Tag Creator
                HStack(spacing: 8) {
                    TextField("New custom tag (e.g. Kaserne, Burger)…", text: $newTagInput)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.55)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                        .onSubmit {
                            submitNewTag()
                        }

                    OmniDropdownMenu(
                        selection: $newTagCategory,
                        options: TagTaxonomy.categories.map { ($0.id, $0.displayName) }
                    )
                    .frame(width: 195)

                    Button {
                        submitNewTag()
                    } label: {
                        Text("Create")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }
            .padding(16)

            Rectangle()
                .fill(OmniTheme.borderSubtle)
                .frame(height: 1)

            if groups.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    OmniIcon(.search, size: 26, color: OmniTheme.textMuted)
                    Text("No tags found matching \"\(tagSearchQuery)\"")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(OmniTheme.textSecondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(groups) { group in
                            categoryAccordionCard(group: group, forceExpanded: isSearching)
                        }
                    }
                    .padding(16)
                }
            }
        }
    }

    private func categoryAccordionCard(group: VaultStore.TagGroup, forceExpanded: Bool) -> some View {
        let cat = group.category
        let isExpanded = forceExpanded || expandedTagCategories.contains(cat.id)
        let usedAssetsCount = group.tags.reduce(0) { $0 + vaultStore.assetCount(forTag: $1.name) }

        return VStack(spacing: 0) {
            Button {
                withAnimation(.smooth(duration: 0.2)) {
                    if expandedTagCategories.contains(cat.id) {
                        expandedTagCategories.remove(cat.id)
                    } else {
                        expandedTagCategories.insert(cat.id)
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(OmniTheme.textSecondary)
                        .frame(width: 14)

                    Image(systemName: cat.iconName)
                        .font(.system(size: 13))
                        .foregroundColor(OmniTheme.highlight)

                    Text(cat.displayName)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)

                    Text(cat.isSingleSelect ? "SINGLE-SELECT" : "MULTI-SELECT")
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .foregroundColor(cat.isSingleSelect ? OmniTheme.highlight : OmniTheme.textMuted)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(cat.isSingleSelect ? OmniTheme.burgundy.opacity(0.6) : OmniTheme.bgCard.opacity(0.65)))

                    Spacer()

                    if usedAssetsCount > 0 {
                        Text("\(usedAssetsCount) uses")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(OmniTheme.statusSuccess)
                    }

                    Text("\(group.tags.count) Tags")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textSecondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .pointingHandCursor()

            if isExpanded {
                Divider().overlay(OmniTheme.borderSubtle)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 155, maximum: 220), spacing: 8)], spacing: 8) {
                    ForEach(group.tags) { tag in
                        let count = vaultStore.assetCount(forTag: tag.name)
                        let isCanonical = TagTaxonomy.category(forTagName: tag.name) != nil

                        HStack(spacing: 6) {
                            Button {
                                vaultStore.clearVaultFilters()
                                vaultStore.filterTags.insert(tag.name)
                                navState.openSubTab("vault.assets", in: .vault)
                            } label: {
                                HStack(spacing: 5) {
                                    Text("#\(tag.name)")
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundColor(OmniTheme.textPrimary)
                                        .lineLimit(1)

                                    if count > 0 {
                                        Text("\(count)")
                                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                            .foregroundColor(OmniTheme.highlight)
                                    }
                                    Spacer(minLength: 2)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                            .help("Filter Vault by '#\(tag.name)'")

                            if !isCanonical {
                                Button {
                                    vaultStore.deleteTag(tag.name)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 10))
                                        .foregroundColor(OmniTheme.textMuted)
                                }
                                .buttonStyle(.plain)
                                .pointingHandCursor()
                                .help("Delete custom tag")
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.45)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle.opacity(0.8), lineWidth: 0.8))
                    }
                }
                .padding(12)
            }
        }
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(OmniTheme.bgDeep.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }

    private func submitNewTag() {
        let trimmed = newTagInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        vaultStore.createTag(name: trimmed, category: newTagCategory)
        newTagInput = ""
    }
}

// MARK: - Asset Card with Native Drag & Drop to Affinity

private struct VaultAssetCardView: View {
    let asset: VaultAsset
    let characterName: String?
    let editorTitle: String
    let isSelected: Bool
    let onSelect: () -> Void
    let onQuickLook: () -> Void
    let onAutoTag: () -> Void
    let onSetStage: (WorkflowStage?) -> Void
    let onEditInAffinity: () -> Void
    let onReplaceFile: () -> Void
    let onReveal: () -> Void
    let onRename: () -> Void
    let onTrash: () -> Void

    @State private var isHovered: Bool = false

    private func stageTint(_ stage: WorkflowStage) -> Color {
        switch stage {
        case .rework: return OmniTheme.statusWarning
        case .upscaling: return OmniTheme.highlight
        case .ready: return OmniTheme.statusSuccess
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            ComicPageThumbnailView(
                cacheKey: asset.id,
                fileURL: asset.fileURL,
                maxPixelSize: 640,
                cornerRadius: 10
            )
            .overlay {
                VStack {
                    HStack(spacing: 6) {
                        if let characterName {
                            Text(characterName)
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(OmniTheme.burgundy.opacity(0.88)))
                                .overlay(Capsule().stroke(OmniTheme.highlight.opacity(0.55), lineWidth: 0.7))
                        }

                        Spacer()

                        if asset.isInStory {
                            Text("IN STORY")
                                .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                                .foregroundColor(.black)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2.5)
                                .background(Capsule().fill(OmniTheme.statusSuccess))
                        }
                    }

                    Spacer()

                    if let stage = asset.workflowStage {
                        HStack {
                            Text(stage.displayName.uppercased())
                                .font(.system(size: 8, weight: .heavy, design: .monospaced))
                                .foregroundColor(.black)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(stageTint(stage)))
                            Spacer()
                        }
                    }
                }
                .padding(7)
            }

            Text(asset.filename)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(OmniTheme.textPrimary)
                .lineLimit(1)

            HStack(spacing: 5) {
                ForEach(asset.tags.prefix(2), id: \.self) { tag in
                    Text("#\(tag)")
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundColor(OmniTheme.textSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(OmniTheme.bgCard.opacity(0.75)))
                        .lineLimit(1)
                }
                if asset.tags.count > 2 {
                    Text("+\(asset.tags.count - 2)")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.highlight)
                }
                Spacer()
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(isSelected ? OmniTheme.burgundy.opacity(0.45) : (isHovered ? OmniTheme.bgGlassHover : OmniTheme.bgDeep.opacity(0.55)))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(
                    isSelected ? OmniTheme.activeBorderGradient : (isHovered ? OmniTheme.glassBorderGradient : LinearGradient(colors: [OmniTheme.borderSubtle], startPoint: .top, endPoint: .bottom)),
                    lineWidth: isSelected ? 1.8 : 1.0
                )
        )
        .shadow(
            color: isSelected ? OmniTheme.highlight.opacity(0.28) : Color.black.opacity(0.25),
            radius: isSelected ? 10 : 4,
            y: 3
        )
        .scaleEffect(isHovered ? 1.015 : 1.0)
        .contentShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .onHover { hovering in
            withAnimation(.smooth(duration: 0.14)) {
                isHovered = hovering
            }
        }
        .onTapGesture(count: 2) {
            onQuickLook()
        }
        .onTapGesture {
            onSelect()
        }
        .onDrag {
            NSItemProvider(object: asset.fileURL as NSURL)
        }
        .contextMenu {
            Button("Quick Look (Space)") { onQuickLook() }
            Button("Auto-Tag") { onAutoTag() }
            Menu("Workflow Stage") {
                ForEach(WorkflowStage.allCases) { stage in
                    Button(stage.displayName) { onSetStage(stage) }
                }
                Divider()
                Button("Clear Stage") { onSetStage(nil) }
            }
            Divider()
            Button(editorTitle) { onEditInAffinity() }
            Button("Replace Image File…") { onReplaceFile() }
            Button("Reveal in Finder") { onReveal() }
            Button("Rename…") { onRename() }
            Divider()
            Button("Move to Trash…", role: .destructive) { onTrash() }
        }
        .pointingHandCursor()
    }
}
