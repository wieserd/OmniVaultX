import SwiftUI
import AppKit

public struct RightInspectorView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var vaultStore: VaultStore

    // Character editing state
    @State private var editCharName: String = ""
    @State private var editCharSpecies: String = ""
    @State private var editCharRole: String = ""
    @State private var editCharNotes: String = ""

    // Story Beat editing state
    @State private var editBeatTitle: String = ""
    @State private var editBeatDescription: String = ""
    @State private var editBeatPages: String = "4"

    // Vault Prompt editing state
    @State private var isEditingPrompt: Bool = false
    @State private var editPromptText: String = ""
    @State private var editNegativePromptText: String = ""
    @State private var editModelName: String = ""
    @State private var editSeed: String = ""

    // Placement speech-bubble / page notes editing state
    @State private var editPlacementNotes: String = ""
    @State private var editingPlacementId: String? = nil
    @State private var notesDebounceTask: Task<Void, Never>? = nil
    @State private var notesSavedIndicator: Bool = false
    @State private var isSyncingNotesField: Bool = false

    public init(navState: NavigationState, vaultStore: VaultStore) {
        self.navState = navState
        self.vaultStore = vaultStore
    }

    public var body: some View {
        VStack(spacing: 0) {
            inspectorHeader

            Rectangle()
                .fill(OmniTheme.borderSubtle)
                .frame(height: 1)

            ScrollView {
                VStack(spacing: 12) {
                    contextualContent
                }
                .padding(14)
            }
        }
        .frame(width: 300)
        .frame(maxHeight: .infinity)
        .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.64)
        .onAppear {
            syncCharacterForm()
            syncBeatForm()
            syncPromptForm()
            syncPlacementNotes()
        }
        .onDisappear {
            flushPendingPlacementNotes()
        }
        .onChange(of: vaultStore.selectedCharacterId) { _, _ in
            syncCharacterForm()
        }
        .onChange(of: vaultStore.selectedBeat?.id) { _, _ in
            syncBeatForm()
        }
        .onChange(of: vaultStore.focusedVaultAsset?.id) { _, _ in
            isEditingPrompt = false
            syncPromptForm()
        }
        .onChange(of: activeNotesPlacement?.id) { _, _ in
            syncPlacementNotes()
        }
        .onChange(of: navState.activeMode) { _, _ in
            syncPlacementNotes()
        }
    }

    private var inspectorHeader: some View {
        HStack(spacing: 8) {
            OmniIcon(navState.activeMode.icon, size: 13, color: OmniTheme.highlight, hasGlow: true)

            Text(navState.activeMode.inspectorTitle)
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .tracking(1.6)
                .foregroundColor(OmniTheme.textPrimary)

            Spacer()

            Text(navState.activeSubTab.title.uppercased())
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundColor(OmniTheme.highlight)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(OmniTheme.burgundy.opacity(0.45)))
                .overlay(Capsule().stroke(OmniTheme.highlight.opacity(0.35), lineWidth: 0.8))
        }
        .padding(14)
    }

    @ViewBuilder
    private var contextualContent: some View {
        switch navState.activeMode {
        case .triage:
            triageInspector
        case .vault:
            vaultInspector
        case .characters:
            characterInspector
        case .story:
            storyInspector
        case .finish:
            finishInspector
        case .publish:
            publishInspector
        case .settings:
            EmptyView()
        }
    }

    // MARK: - Triage Inspector

    @ViewBuilder
    private var triageInspector: some View {
        let targetIds: Set<String> = {
            if !vaultStore.selectedTriageIds.isEmpty {
                return vaultStore.selectedTriageIds
            }
            if let focused = vaultStore.focusedTriageItem {
                return [focused.id]
            }
            return []
        }()

        if let item = vaultStore.focusedTriageItem {
            if targetIds.count > 1 {
                inspectorSection(title: "MULTI-SELECT", icon: .grid) {
                    Text("\(targetIds.count) triage images selected. Character or tag changes apply to all.")
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textSecondary)
                }
            }

            if item.hasAutoDetections {
                inspectorSection(title: "AUTO-TAGGER", icon: .sparkle) {
                    HStack(spacing: 8) {
                        Text("Auto-detected from prompt/filename")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(OmniTheme.textSecondary)
                        Spacer()
                        Button("Clear Auto") {
                            vaultStore.clearAutoDetectedOnTriage(ids: targetIds)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(OmniTheme.highlight)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.burgundy.opacity(0.45)))
                        .pointingHandCursor()
                    }
                }
            }

            if let dup = item.duplicateOfAsset {
                inspectorSection(title: "DUPLICATE DETECTED", icon: .shield) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("This image already exists in your Vault:")
                            .font(.system(size: 11))
                            .foregroundColor(OmniTheme.statusWarning)
                        Text(dup.filename)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(.white)
                            .lineLimit(2)

                        Button {
                            vaultStore.clearVaultFilters()
                            vaultStore.selectVaultAsset(dup)
                            navState.openSubTab("vault.assets", in: .vault)
                        } label: {
                            Text("Show in Vault")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.statusWarning))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }
            }

            inspectorSection(title: "TARGET FILENAME", icon: .file) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Original: \(item.filename)")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                        .lineLimit(1)
                    Text("→ \(vaultStore.previewTargetFilename(for: item))")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(OmniTheme.highlight)
                        .lineLimit(2)
                }
            }

            inspectorSection(title: "ASSIGN CHARACTER", icon: .characters) {
                Menu {
                    Button("No Character") {
                        vaultStore.assignCharacterToTriage(nil, ids: targetIds)
                    }
                    Divider()
                    ForEach(vaultStore.characters) { char in
                        Button(char.name) {
                            vaultStore.assignCharacterToTriage(char.id, ids: targetIds)
                        }
                    }
                } label: {
                    HStack {
                        Text(vaultStore.characterName(for: item.assignedCharacterId) ?? "No Character")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(OmniTheme.textPrimary)
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 10))
                            .foregroundColor(OmniTheme.textSecondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.65)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                }
                .menuStyle(.borderlessButton)
                .pointingHandCursor()

                let commonCoStars: [String] = {
                    let selected = vaultStore.triageItems.filter { targetIds.contains($0.id) }
                    guard let first = selected.first else { return [] }
                    return first.assignedSecondaryCharacterIds.filter { candidate in
                        selected.dropFirst().allSatisfy { $0.assignedSecondaryCharacterIds.contains(candidate) }
                    }.sorted()
                }()
                let excludedPrimaryIds: Set<String> = {
                    let selected = vaultStore.triageItems.filter { targetIds.contains($0.id) }
                    var common: Set<String> = []
                    for ch in vaultStore.characters {
                        if !selected.isEmpty && selected.allSatisfy({ $0.assignedCharacterId == ch.id }) {
                            common.insert(ch.id)
                        }
                    }
                    return common
                }()

                coStarPickerRow(
                    assignedCoStarIds: commonCoStars,
                    excludedCharacterIds: excludedPrimaryIds.union(commonCoStars),
                    onRemove: { cid in
                        vaultStore.toggleSecondaryCharacterOnTriage(cid, ids: targetIds)
                    },
                    onAdd: { cid in
                        vaultStore.toggleSecondaryCharacterOnTriage(cid, ids: targetIds)
                    }
                )
            }

            inspectorSection(title: "TAGS", icon: .tag) {
                SearchableInspectorTagEditor(
                    vaultStore: vaultStore,
                    assignedTags: item.assignedTags.sorted(),
                    onToggleTag: { tagName in
                        vaultStore.toggleTagOnTriage(tagName, ids: targetIds)
                    },
                    onCreateAndAssignTag: { name, category in
                        vaultStore.addAndAssignTagToTriage(name, category: category, ids: targetIds)
                    }
                )
            }

            if let prompt = item.prompt, !prompt.isEmpty {
                inspectorSection(title: "AI PROMPT (\(item.sourceTool))", icon: .sparkle) {
                    Text(prompt)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundColor(OmniTheme.textSecondary)
                        .lineLimit(6)
                        .textSelection(.enabled)
                }
            }
        } else {
            emptyInspectorState("Drop images into Triage to review previews, duplicates, auto-tags, and characters here.")
        }
    }

    // MARK: - Vault Inspector

    @ViewBuilder
    private var vaultInspector: some View {
        if navState.activeSubTab.id == "vault.overview" {
            vaultOverviewInspector
        } else {
            vaultAssetSelectionInspector
        }
    }

    @ViewBuilder
    private var vaultAssetSelectionInspector: some View {
        let selectedIds = vaultStore.selectedAssetIds

        if selectedIds.count > 1 {
            let selectedTargets = vaultStore.assets.filter { selectedIds.contains($0.id) }

            inspectorSection(title: "BATCH EDIT", icon: .grid) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(selectedIds.count) images selected")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(OmniTheme.highlight)

                    HStack(spacing: 6) {
                        actionChip("Auto-Tag") {
                            vaultStore.prepareAutoTagProposals(for: selectedTargets)
                        }
                        actionChip("Batch Rename…") {
                            vaultStore.openBatchRename(for: selectedTargets)
                        }
                    }
                }
            }

            inspectorSection(title: "WORKFLOW STAGE", icon: .checklist) {
                workflowStageStrip(currentStage: nil) { stage in
                    vaultStore.setWorkflowStage(stage, forAssetIds: selectedIds)
                }
            }

            inspectorSection(title: "ASSIGN CHARACTER", icon: .characters) {
                Menu {
                    Button("No Character") {
                        vaultStore.assignCharacterToAssets(nil, assetIds: selectedIds)
                    }
                    Divider()
                    ForEach(vaultStore.characters) { char in
                        Button(char.name) {
                            vaultStore.assignCharacterToAssets(char.id, assetIds: selectedIds)
                        }
                    }
                } label: {
                    HStack {
                        Text("Set character for selection…")
                            .font(.system(size: 12))
                            .foregroundColor(OmniTheme.textPrimary)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.65)))
                }
                .menuStyle(.borderlessButton)
                .pointingHandCursor()

                let commonCoStars = commonSecondaryCharactersForSelection(assetIds: selectedIds)
                let allPrimarySet = Set(vaultStore.characters.compactMap { ch in
                    selectedTargets.allSatisfy({ $0.characterId == ch.id }) ? ch.id : nil
                })
                coStarPickerRow(
                    assignedCoStarIds: commonCoStars,
                    excludedCharacterIds: allPrimarySet.union(commonCoStars),
                    onRemove: { cid in
                        vaultStore.toggleSecondaryCharacterOnAssets(cid, assetIds: selectedIds)
                    },
                    onAdd: { cid in
                        vaultStore.toggleSecondaryCharacterOnAssets(cid, assetIds: selectedIds)
                    }
                )
            }

            inspectorSection(title: "TAGS FOR SELECTION", icon: .tag) {
                let commonTags = commonTagsForSelection(assetIds: selectedIds)
                SearchableInspectorTagEditor(
                    vaultStore: vaultStore,
                    assignedTags: commonTags,
                    onToggleTag: { tagName in
                        vaultStore.toggleTagOnAssets(tagName, assetIds: selectedIds)
                    },
                    onCreateAndAssignTag: { name, category in
                        vaultStore.addAndAssignTag(name, category: category, toAssetIds: selectedIds)
                    }
                )
            }
        } else if let asset = vaultStore.focusedVaultAsset {
            inspectorSection(title: "TELEMETRY", icon: .cpu) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    metricTile(label: "DIMENSIONS", value: "\(asset.width)×\(asset.height)")
                    metricTile(label: "RESOLUTION", value: asset.megapixelsText)
                    metricTile(label: "FILE SIZE", value: asset.fileSizeText)
                    metricTile(label: "ASPECT", value: asset.aspectRatioText)
                }
            }

            inspectorSection(title: "WORKFLOW STAGE", icon: .checklist) {
                workflowStageStrip(currentStage: asset.workflowStage) { stage in
                    let next: WorkflowStage? = (asset.workflowStage == stage) ? nil : stage
                    vaultStore.setWorkflowStage(next, forAssetIds: [asset.id])
                }
            }

            inspectorSection(title: "CHARACTER", icon: .characters) {
                Menu {
                    Button("No Character") {
                        vaultStore.assignCharacterToAssets(nil, assetIds: [asset.id])
                    }
                    Divider()
                    ForEach(vaultStore.characters) { char in
                        Button(char.name) {
                            vaultStore.assignCharacterToAssets(char.id, assetIds: [asset.id])
                        }
                    }
                } label: {
                    HStack {
                        Text(vaultStore.characterName(for: asset.characterId) ?? "No Character")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 10))
                            .foregroundColor(OmniTheme.textSecondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.65)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                }
                .menuStyle(.borderlessButton)
                .pointingHandCursor()

                coStarPickerRow(
                    assignedCoStarIds: asset.secondaryCharacterIds,
                    excludedCharacterIds: Set(([asset.characterId].compactMap { $0 }) + asset.secondaryCharacterIds),
                    onRemove: { cid in
                        vaultStore.removeSecondaryCharacter(cid, fromAssetId: asset.id)
                    },
                    onAdd: { cid in
                        vaultStore.toggleSecondaryCharacterOnAssets(cid, assetIds: [asset.id])
                    }
                )
            }

            inspectorSection(title: "TAGS", icon: .tag) {
                SearchableInspectorTagEditor(
                    vaultStore: vaultStore,
                    assignedTags: asset.tags,
                    onToggleTag: { tagName in
                        vaultStore.toggleTagOnAssets(tagName, assetIds: [asset.id])
                    },
                    onCreateAndAssignTag: { name, category in
                        vaultStore.addAndAssignTag(name, category: category, toAssetIds: [asset.id])
                    }
                )
            }

            inspectorSection(title: "INTEGRITY & HASHES", icon: .hash) {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 11))
                            .foregroundColor(OmniTheme.statusSuccess)
                        Text(vaultStore.autoEmbedMetadataOnCommit ? "Metadata embedded" : "Database index only")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(OmniTheme.statusSuccess)
                    }

                    copyableHashRow(label: "SHA-256", value: asset.originalSha256)
                    copyableHashRow(label: "PIXEL", value: asset.pixelHash)
                }
            }

            vaultPromptEditorSection(for: asset)

            inspectorSection(title: "ACTIONS", icon: .folder) {
                VStack(spacing: 6) {
                    HStack(spacing: 6) {
                        actionChip("Auto-Tag") {
                            vaultStore.prepareAutoTagProposals(for: [asset])
                        }
                        actionChip("Affinity") {
                            vaultStore.editAssetInAffinity(asset)
                        }
                        actionChip("Replace…") {
                            vaultStore.openReplaceFilePicker(for: asset)
                        }
                    }
                    HStack(spacing: 6) {
                        actionChip("Finder") {
                            vaultStore.revealInFinder(asset.fileURL)
                        }
                        actionChip("Rename") {
                            vaultStore.renamingAsset = asset
                        }
                        actionChip("Trash", destructive: true) {
                            vaultStore.trashConfirmAsset = asset
                        }
                    }
                }
            }
        } else {
            emptyInspectorState("Select an image in the Vault to edit metadata, tags, prompts, and hashes.")
        }
    }

    // MARK: - Vault Overview Inspector

    @ViewBuilder
    private var vaultOverviewInspector: some View {
        let analytics = vaultStore.vaultComprehensiveAnalytics
        let assetsById = Dictionary(uniqueKeysWithValues: vaultStore.assets.map { ($0.id, $0) })

        if let selection = vaultStore.vaultOverviewSelection {
            switch selection {
            case .hygieneCheck(let kind):
                if let check = analytics.hygieneCheck(for: kind) {
                    let matchedAssets = check.assetIds.compactMap { assetsById[$0] }
                    inspectorSection(title: "HYGIENE CHECK", icon: .shield) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(check.title)
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(OmniTheme.textPrimary)
                            Text(check.subtitle)
                                .font(.system(size: 10.5))
                                .foregroundColor(OmniTheme.textSecondary)

                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "AFFECTED", value: check.requiresDiskScan && !check.isDiskScanAvailable ? "—" : "\(check.count)")
                                metricTile(label: "VAULT SHARE", value: analytics.totalAssets > 0 ? String(format: "%.0f%%", Double(check.count) / Double(analytics.totalAssets) * 100.0) : "0%")
                            }

                            if kind == .metadataOutOfSync && !matchedAssets.isEmpty {
                                actionChip("Repair All Metadata (\(matchedAssets.count))") {
                                    vaultStore.reembedAllOutOfSyncMetadata()
                                }
                            } else if (kind == .untagged || kind == .underTagged) && !matchedAssets.isEmpty {
                                actionChip("Auto-Tag Affected (\(matchedAssets.count))") {
                                    vaultStore.prepareAutoTagProposals(for: matchedAssets)
                                }
                            } else if check.requiresDiskScan {
                                actionChip(vaultStore.isScanningVaultHealth ? "Scanning…" : "Re-Scan Disk Files") {
                                    vaultStore.runVaultHealthScan()
                                }
                            }

                            if check.count > 0 && check.isDiskScanAvailable {
                                filterInAssetsButton("Filter in Assets →") {
                                    if let qf = check.quickFilter {
                                        vaultStore.openVaultAssetsFiltered(navState: navState, quickIssue: qf)
                                    } else if check.kind == .noCharacter {
                                        vaultStore.openVaultAssetsFiltered(navState: navState, characterId: "__none__")
                                    } else {
                                        vaultStore.openVaultAssetsFiltered(navState: navState, assetIds: Set(check.assetIds))
                                    }
                                }
                            }
                        }
                    }

                    if !matchedAssets.isEmpty {
                        vaultOverviewThumbGrid(title: "AFFECTED ASSETS (\(matchedAssets.count))", assets: matchedAssets)
                    }
                } else {
                    vaultOverviewDefaultSnapshot(analytics: analytics)
                }

            case .characterReserve(let characterId):
                if let row = analytics.characterReserveRows.first(where: { $0.character.id == characterId }) {
                    let portrait = row.character.portraitAssetId.flatMap { assetsById[$0] }
                    let unusedAssets = row.unusedAssetIds.compactMap { assetsById[$0] }
                    let allCharAssets = row.assetIds.compactMap { assetsById[$0] }
                    let previewAssets = unusedAssets.isEmpty ? allCharAssets : unusedAssets

                    inspectorSection(title: "CHARACTER RESERVE", icon: .characters) {
                        VStack(alignment: .leading, spacing: 9) {
                            HStack(spacing: 10) {
                                if let portrait {
                                    AsyncThumbnailView(cacheKey: portrait.id, fileURL: portrait.fileURL, maxPixelSize: 120)
                                        .frame(width: 40, height: 40)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(row.character.name)
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(OmniTheme.textPrimary)
                                    Text(row.isLowReserve ? "LOW UNUSED RESERVE" : "Healthy unused reserve")
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .foregroundColor(row.isLowReserve ? OmniTheme.statusWarning : OmniTheme.statusSuccess)
                                }
                            }

                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "TOTAL ASSETS", value: "\(row.totalAssets)")
                                metricTile(label: "UNUSED RESERVE", value: "\(row.unusedCount)")
                                metricTile(label: "IN STORY", value: "\(row.inStoryCount)")
                                metricTile(label: "LEAD / CO-STAR", value: "\(row.leadCount) / \(row.coStarCount)")
                                metricTile(label: "FINISHED ✓", value: "\(row.finishedCount)")
                                metricTile(label: "LOW-RES", value: "\(row.lowResCount)")
                            }

                            filterInAssetsButton("Filter Unused in Assets →") {
                                vaultStore.openVaultAssetsFiltered(
                                    navState: navState,
                                    characterId: row.character.id,
                                    storyUsage: .unassigned
                                )
                            }

                            actionChip("Show All Character Assets →") {
                                vaultStore.openVaultAssetsFiltered(
                                    navState: navState,
                                    characterId: row.character.id
                                )
                            }
                        }
                    }

                    if !previewAssets.isEmpty {
                        vaultOverviewThumbGrid(
                            title: unusedAssets.isEmpty ? "ALL ASSETS (\(previewAssets.count))" : "UNUSED RESERVE (\(previewAssets.count))",
                            assets: previewAssets
                        )
                    }
                } else {
                    vaultOverviewDefaultSnapshot(analytics: analytics)
                }

            case .unassignedPool:
                let poolAssets = analytics.unassignedAssetIds.compactMap { assetsById[$0] }
                inspectorSection(title: "UNASSIGNED POOL", icon: .characters) {
                    VStack(alignment: .leading, spacing: 8) {
                        metricTile(label: "NO CHARACTER ASSETS", value: "\(poolAssets.count)")
                        if !poolAssets.isEmpty {
                            actionChip("Auto-Tag Unassigned (\(poolAssets.count))") {
                                vaultStore.prepareAutoTagProposals(for: poolAssets)
                            }
                            filterInAssetsButton("Filter Unassigned in Assets →") {
                                vaultStore.openVaultAssetsFiltered(navState: navState, characterId: "__none__")
                            }
                        }
                    }
                }
                if !poolAssets.isEmpty {
                    vaultOverviewThumbGrid(title: "UNASSIGNED PREVIEW (\(poolAssets.count))", assets: poolAssets)
                }

            case .unusedGems:
                let gemAssets = analytics.unusedGemAssetIds.compactMap { assetsById[$0] }
                inspectorSection(title: "UNUSED GEMS", icon: .sparkle) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Print-ready, tagged images in Vault not yet placed into any Story chapter.")
                            .font(.system(size: 10.5))
                            .foregroundColor(OmniTheme.textSecondary)
                        metricTile(label: "READY TO PLACE", value: "\(gemAssets.count)")
                        if !gemAssets.isEmpty {
                            filterInAssetsButton("Filter Unused Gems →") {
                                vaultStore.openVaultAssetsFiltered(navState: navState, quickIssue: .unusedGems)
                            }
                        }
                    }
                }
                if !gemAssets.isEmpty {
                    vaultOverviewThumbGrid(title: "GEMS PREVIEW (\(gemAssets.count))", assets: gemAssets)
                }

            case .duplicateCluster(let clusterKey):
                if let cluster = analytics.allDuplicateClusters.first(where: { $0.id == clusterKey }) {
                    inspectorSection(title: "DUPLICATE CLUSTER", icon: .copy) {
                        VStack(alignment: .leading, spacing: 8) {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "SIMILAR COPIES", value: "\(cluster.assets.count)")
                                metricTile(label: "RECLAIMABLE", value: ByteCountFormatter.string(fromByteCount: cluster.reclaimableBytes, countStyle: .file))
                                metricTile(label: "MATCH", value: cluster.hasExactPixelMatch ? "Exact Pixel" : "dHash Δ≤\(cluster.minHammingDistance)")
                                metricTile(label: "STORY LOCKED", value: "\(cluster.protectedAssetIds.count)")
                            }

                            if !cluster.trashableAssets.isEmpty {
                                filterInAssetsButton("Keep Best & Trash Rest (\(cluster.trashableAssets.count))") {
                                    vaultStore.batchTrashConfirmAssets = cluster.trashableAssets
                                }
                            }

                            HStack(spacing: 6) {
                                actionChip("Open in Assets →") {
                                    vaultStore.openVaultAssetsFiltered(
                                        navState: navState,
                                        assetIds: Set(cluster.assets.map(\.id))
                                    )
                                }
                                actionChip(cluster.isDismissed ? "Restore" : "Not a Duplicate") {
                                    vaultStore.setDuplicateClusterDismissed(clusterKey: cluster.id, dismissed: !cluster.isDismissed)
                                }
                            }
                        }
                    }

                    vaultOverviewThumbGrid(title: "CLUSTER MEMBERS (\(cluster.assets.count))", assets: cluster.assets)
                } else {
                    vaultOverviewDefaultSnapshot(analytics: analytics)
                }

            case .tagCategory(let categoryId):
                if let cov = analytics.categoryCoverage.first(where: { $0.category.id == categoryId }) {
                    let catMap = vaultStore.tagCategoryMap
                    let missingCatAssets = vaultStore.assets.filter { asset in
                        !asset.tags.contains { tagName in
                            let resolved = TagTaxonomy.category(forTagName: tagName)?.id ?? catMap[tagName.lowercased()] ?? "custom"
                            return resolved == categoryId
                        }
                    }

                    inspectorSection(title: "TAG CATEGORY", icon: .tag) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(cov.category.displayName)
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(OmniTheme.textPrimary)

                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "COVERAGE", value: String(format: "%.0f%%", cov.coveragePercent))
                                metricTile(label: "ASSETS TAGGED", value: "\(cov.coveredAssetCount)/\(analytics.totalAssets)")
                                metricTile(label: "TAGS USED", value: "\(cov.usedTagCount)/\(cov.totalKnownTagCount)")
                                metricTile(label: "MISSING ASSETS", value: "\(missingCatAssets.count)")
                            }

                            if !cov.topTags.isEmpty {
                                Text("TOP TAGS (CLICK TO FILTER)")
                                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(OmniTheme.textMuted)
                                VStack(spacing: 4) {
                                    ForEach(cov.topTags) { item in
                                        Button {
                                            vaultStore.openVaultAssetsFiltered(navState: navState, tagName: item.name)
                                        } label: {
                                            HStack {
                                                Text("#\(item.name)")
                                                    .font(.system(size: 11, weight: .medium))
                                                    .foregroundColor(OmniTheme.textPrimary)
                                                Spacer()
                                                Text("\(item.count) →")
                                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                                    .foregroundColor(OmniTheme.highlight)
                                            }
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 5)
                                            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.5)))
                                        }
                                        .buttonStyle(.plain)
                                        .pointingHandCursor()
                                    }
                                }
                            }

                            if !missingCatAssets.isEmpty {
                                filterInAssetsButton("Filter Missing Category (\(missingCatAssets.count)) →") {
                                    vaultStore.openVaultAssetsFiltered(
                                        navState: navState,
                                        assetIds: Set(missingCatAssets.map(\.id))
                                    )
                                }
                            }
                        }
                    }
                } else {
                    vaultOverviewDefaultSnapshot(analytics: analytics)
                }

            case .tagDetail(let tagName):
                let matchingAssets = vaultStore.assets.filter { asset in
                    asset.tags.contains { $0.caseInsensitiveCompare(tagName) == .orderedSame }
                }
                let isCanonical = TagTaxonomy.category(forTagName: tagName) != nil

                inspectorSection(title: "TAG DETAIL", icon: .tag) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("#\(tagName)")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(OmniTheme.highlight)
                            Spacer()
                            Text(isCanonical ? "CANONICAL" : "CUSTOM")
                                .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                                .foregroundColor(.black)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(isCanonical ? OmniTheme.statusSuccess : OmniTheme.statusWarning))
                        }
                        Text(vaultStore.categoryDisplayName(forTag: tagName))
                            .font(.system(size: 10.5))
                            .foregroundColor(OmniTheme.textSecondary)

                        metricTile(label: "TAGGED ASSETS", value: "\(matchingAssets.count)")

                        filterInAssetsButton("Filter '#\(tagName)' in Assets →") {
                            vaultStore.openVaultAssetsFiltered(navState: navState, tagName: tagName)
                        }

                        if !isCanonical {
                            actionChip("Delete Custom Tag", destructive: true) {
                                vaultStore.deleteTag(tagName)
                            }
                        }
                    }
                }

                if !matchingAssets.isEmpty {
                    vaultOverviewThumbGrid(title: "TAGGED ASSETS (\(matchingAssets.count))", assets: matchingAssets)
                }

            case .tagMergeCandidate(let sourceTag, let targetTag):
                let sourceAssets = vaultStore.assets.filter { asset in
                    asset.tags.contains { $0.caseInsensitiveCompare(sourceTag) == .orderedSame }
                }
                let targetCount = vaultStore.assetCount(forTag: targetTag)

                inspectorSection(title: "TAG MERGE PREVIEW", icon: .tag) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("#\(sourceTag) → #\(targetTag)")
                            .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textPrimary)
                        Text("Reassigns all \(sourceAssets.count) image(s) from '#\(sourceTag)' to '#\(targetTag)' (currently on \(targetCount) image(s)) and removes the duplicate custom tag.")
                            .font(.system(size: 10.5))
                            .foregroundColor(OmniTheme.textSecondary)

                        filterInAssetsButton("Merge '#\(sourceTag)' → '#\(targetTag)'") {
                            vaultStore.mergeTag(source: sourceTag, into: targetTag)
                        }

                        if !sourceAssets.isEmpty {
                            actionChip("Inspect '#\(sourceTag)' Assets →") {
                                vaultStore.openVaultAssetsFiltered(navState: navState, tagName: sourceTag)
                            }
                        }
                    }
                }

                if !sourceAssets.isEmpty {
                    vaultOverviewThumbGrid(title: "ASSETS USING '#\(sourceTag)'", assets: sourceAssets)
                }

            case .modelGroup(let modelName):
                if let row = analytics.modelStats.first(where: {
                    modelName == "__unknown__" ? $0.isUnknown : $0.modelName.caseInsensitiveCompare(modelName) == .orderedSame
                }) {
                    let matchingAssets = row.assetIds.compactMap { assetsById[$0] }
                    inspectorSection(title: "AI MODEL TELEMETRY", icon: .cpu) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(row.modelName)
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(OmniTheme.textPrimary)

                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "RENDERS", value: "\(row.totalCount)")
                                metricTile(label: "IN STORY", value: "\(row.inStoryCount)")
                                metricTile(label: "HIT RATE", value: String(format: "%.0f%%", row.hitRatePercent))
                                metricTile(label: "AVG MP", value: row.avgMegapixels > 0 ? String(format: "%.1f MP", row.avgMegapixels) : "—")
                            }

                            filterInAssetsButton("Filter Model in Assets →") {
                                vaultStore.openVaultAssetsFiltered(
                                    navState: navState,
                                    modelName: row.isUnknown ? "__unknown__" : row.modelName
                                )
                            }
                        }
                    }

                    if !matchingAssets.isEmpty {
                        vaultOverviewThumbGrid(title: "MODEL RENDERS (\(matchingAssets.count))", assets: matchingAssets)
                    }
                } else {
                    vaultOverviewDefaultSnapshot(analytics: analytics)
                }

            case .sourceToolGroup(let sourceTool):
                if let row = analytics.sourceToolStats.first(where: {
                    $0.sourceTool.caseInsensitiveCompare(sourceTool) == .orderedSame
                }) {
                    let matchingAssets = row.assetIds.compactMap { assetsById[$0] }
                    inspectorSection(title: "GENERATION PIPELINE", icon: .cpu) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(row.sourceTool)
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(OmniTheme.textPrimary)

                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "RENDERS", value: "\(row.totalCount)")
                                metricTile(label: "IN STORY", value: "\(row.inStoryCount)")
                                metricTile(label: "HIT RATE", value: String(format: "%.0f%%", row.hitRatePercent))
                                metricTile(label: "STORAGE", value: ByteCountFormatter.string(fromByteCount: row.totalBytes, countStyle: .file))
                            }

                            filterInAssetsButton("Filter Tool in Assets →") {
                                vaultStore.openVaultAssetsFiltered(navState: navState, sourceTool: row.sourceTool)
                            }
                        }
                    }

                    if !matchingAssets.isEmpty {
                        vaultOverviewThumbGrid(title: "\(row.sourceTool.uppercased()) ASSETS", assets: matchingAssets)
                    }
                } else {
                    vaultOverviewDefaultSnapshot(analytics: analytics)
                }
            }
        } else {
            vaultOverviewDefaultSnapshot(analytics: analytics)
        }
    }

    @ViewBuilder
    private func vaultOverviewDefaultSnapshot(analytics: VaultComprehensiveAnalytics) -> some View {
        inspectorSection(title: "VAULT SNAPSHOT", icon: .storyboard) {
            VStack(alignment: .leading, spacing: 8) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    metricTile(label: "HEALTH SCORE", value: "\(analytics.healthScore.score) / 100")
                    metricTile(label: "TOTAL ASSETS", value: "\(analytics.totalAssets)")
                    metricTile(label: "STORAGE", value: ByteCountFormatter.string(fromByteCount: analytics.totalBytes, countStyle: .file))
                    metricTile(label: "IN STORY / UNUSED", value: "\(analytics.inStoryCount) / \(analytics.unusedCount)")
                    metricTile(label: "DUP CLUSTERS", value: "\(analytics.activeDuplicateClusters.count)")
                    metricTile(label: "LOW RESERVE CAST", value: "\(analytics.lowReserveCharacterCount)")
                }

                HStack(spacing: 6) {
                    actionChip(vaultStore.isScanningVaultHealth ? "Scanning…" : "Re-Scan Disk") {
                        vaultStore.runVaultHealthScan()
                    }
                    actionChip("Copy Report") {
                        vaultStore.copyVaultAuditReport()
                    }
                }
            }
        }
        emptyInspectorState("Click any Hygiene check, Character, Duplicate cluster, Tag, or AI Model on the left to inspect previews and 1-click drill-downs.")
    }

    @ViewBuilder
    private func vaultOverviewThumbGrid(title: String, assets: [VaultAsset], maxShown: Int = 8) -> some View {
        let slice = Array(assets.prefix(maxShown))
        inspectorSection(title: title, icon: .photo) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(slice) { asset in
                    Button {
                        vaultStore.quickLookAsset = asset
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            ComicPageThumbnailView(
                                cacheKey: asset.id,
                                fileURL: asset.fileURL,
                                maxPixelSize: 220,
                                cornerRadius: 7
                            )
                            .aspectRatio(2.0 / 3.0, contentMode: .fit)
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                            Text(asset.filename)
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)
                                .lineLimit(1)

                            Text("\(asset.width)×\(asset.height)")
                                .font(.system(size: 8.5, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                        }
                        .padding(5)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.45)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle.opacity(0.8), lineWidth: 0.7))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .help("Click to Quick Look '\(asset.filename)'")
                }
            }

            if assets.count > slice.count {
                Text("Showing \(slice.count) of \(assets.count) matching images.")
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
            }
        }
    }

    private func filterInAssetsButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    @ViewBuilder
    private func workflowStageStrip(
        currentStage: WorkflowStage?,
        onSelect: @escaping (WorkflowStage) -> Void
    ) -> some View {
        HStack(spacing: 6) {
            ForEach(WorkflowStage.allCases) { stage in
                let isSelected = (currentStage == stage)
                Button {
                    onSelect(stage)
                } label: {
                    Text(stage.displayName)
                        .font(.system(size: 10.5, weight: isSelected ? .bold : .medium))
                        .foregroundColor(isSelected ? .white : OmniTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 7).fill(isSelected ? OmniTheme.burgundy.opacity(0.85) : OmniTheme.bgCard.opacity(0.55)))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(isSelected ? OmniTheme.highlight : OmniTheme.borderSubtle, lineWidth: isSelected ? 1.1 : 0.8))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
        }
    }

    @ViewBuilder
    private func vaultPromptEditorSection(for asset: VaultAsset) -> some View {
        inspectorSection(title: "AI PROMPT (\(asset.sourceTool))", icon: .sparkle) {
            if isEditingPrompt {
                VStack(alignment: .leading, spacing: 8) {
                    TextEditor(text: $editPromptText)
                        .font(.system(size: 10.5, design: .monospaced))
                        .scrollContentBackground(.hidden)
                        .frame(height: 82)
                        .padding(6)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.65)))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.8))

                    labeledField("NEGATIVE PROMPT", text: $editNegativePromptText)
                    HStack(spacing: 6) {
                        labeledField("MODEL", text: $editModelName)
                        labeledField("SEED", text: $editSeed)
                    }

                    HStack(spacing: 6) {
                        Button("Cancel") {
                            isEditingPrompt = false
                            syncPromptForm()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(OmniTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.5)))
                        .pointingHandCursor()

                        Button("Save & Embed") {
                            vaultStore.updateAssetPrompt(
                                asset,
                                prompt: editPromptText,
                                negativePrompt: editNegativePromptText,
                                modelName: editModelName,
                                seed: editSeed
                            )
                            isEditingPrompt = false
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                        .pointingHandCursor()
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    if let prompt = asset.prompt, !prompt.isEmpty {
                        Text(prompt)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(OmniTheme.textSecondary)
                            .lineLimit(6)
                            .textSelection(.enabled)
                    } else {
                        Text("No AI prompt stored yet — click Edit to add & embed.")
                            .font(.system(size: 10.5))
                            .foregroundColor(OmniTheme.textMuted)
                    }

                    if let neg = asset.negativePrompt, !neg.isEmpty {
                        Text("Neg: \(neg)")
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)
                            .lineLimit(2)
                    }

                    HStack(spacing: 8) {
                        if let seed = asset.seed, !seed.isEmpty {
                            Text("Seed: \(seed)")
                                .font(.system(size: 9.5, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                        }
                        Spacer()
                        if let prompt = asset.prompt, !prompt.isEmpty {
                            Button("Copy") {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(prompt, forType: .string)
                                vaultStore.showToast("Prompt copied.")
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(OmniTheme.highlight)
                            .pointingHandCursor()
                        }
                        Button("Edit") {
                            syncPromptForm()
                            isEditingPrompt = true
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.bgCard.opacity(0.65)))
                        .pointingHandCursor()
                    }
                }
            }
        }
    }

    // MARK: - Character Inspector

    @ViewBuilder
    private var characterInspector: some View {
        if navState.activeSubTab.id == "characters.overview" {
            characterOverviewInspector
        } else {
            characterRosterInspector
        }
    }

    @ViewBuilder
    private var characterRosterInspector: some View {
        if let char = vaultStore.selectedCharacter {
            inspectorSection(title: "EDIT CHARACTER", icon: .characters) {
                VStack(alignment: .leading, spacing: 10) {
                    labeledField("NAME", text: $editCharName)
                    labeledField("SPECIES", text: $editCharSpecies)
                    labeledField("ROLE", text: $editCharRole)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("NOTES")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)
                        TextEditor(text: $editCharNotes)
                            .font(.system(size: 11.5))
                            .scrollContentBackground(.hidden)
                            .frame(height: 76)
                            .padding(6)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.55)))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                    }

                    Button {
                        var updated = char
                        updated.name = editCharName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? char.name : editCharName.trimmingCharacters(in: .whitespacesAndNewlines)
                        updated.species = editCharSpecies.trimmingCharacters(in: .whitespacesAndNewlines)
                        updated.role = editCharRole.trimmingCharacters(in: .whitespacesAndNewlines)
                        updated.notes = editCharNotes
                        vaultStore.updateCharacter(updated)
                    } label: {
                        Text("Save")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()

                    Button {
                        vaultStore.deleteCharacter(char)
                    } label: {
                        Text("Delete Character")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(OmniTheme.highlight)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.highlight.opacity(0.35), lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }
        } else {
            emptyInspectorState("Select a character on the left or create a new one.")
        }
    }

    // MARK: - Characters Overview Quota Inspector (Read-Only + Filter)

    @ViewBuilder
    private var characterOverviewInspector: some View {
        let report = vaultStore.characterQuotaOverviewReport
        let assetsById = Dictionary(uniqueKeysWithValues: vaultStore.assets.map { ($0.id, $0) })

        if let selection = vaultStore.characterOverviewSelection {
            switch selection {
            case .quotaCell(let characterId, let tagName):
                if let status = report.status(characterId: characterId, tagName: tagName) {
                    let matchingAssets = status.matchingAssetIds.compactMap { assetsById[$0] }
                    let charPortrait = vaultStore.characters.first(where: { $0.id == characterId })?.portraitAssetId.flatMap { assetsById[$0] }

                    inspectorSection(title: "TAG QUOTA CELL", icon: .checklist) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 9) {
                                if let charPortrait {
                                    AsyncThumbnailView(cacheKey: charPortrait.id, fileURL: charPortrait.fileURL, maxPixelSize: 120)
                                        .frame(width: 34, height: 34)
                                        .clipShape(RoundedRectangle(cornerRadius: 7))
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(status.characterName)
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(OmniTheme.textPrimary)
                                    Text("#\(status.tagName) · \(status.categoryDisplayName)")
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundColor(OmniTheme.highlight)
                                }
                            }

                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "EXISTING", value: "\(status.existingCount)")
                                metricTile(label: "REQUIRED", value: "\(status.requiredCount)")
                                metricTile(label: "REMAINING", value: status.isMet ? "Complete ✓" : "\(status.remainingCount) needed")
                                metricTile(label: "SCOPE", value: report.scope.label)
                            }

                            filterInAssetsButton("Filter in Vault →") {
                                vaultStore.openVaultAssetsFiltered(
                                    navState: navState,
                                    characterId: characterId,
                                    tagName: status.tagName,
                                    storyUsage: report.scope.vaultStoryUsageFilter
                                )
                            }
                        }
                    }

                    if !matchingAssets.isEmpty {
                        vaultOverviewThumbGrid(title: "MATCHING RENDERS (\(matchingAssets.count))", assets: matchingAssets)
                    } else {
                        emptyInspectorState("No images matching '#\(status.tagName)' for \(status.characterName) under \(report.scope.label).")
                    }
                } else {
                    characterOverviewDefaultSnapshot(report: report)
                }

            case .characterSummary(let characterId):
                if let rollup = report.characterRollup(characterId: characterId) {
                    let portrait = rollup.character.portraitAssetId.flatMap { assetsById[$0] }
                    let unmet = rollup.quotaStatuses.filter { !$0.isMet }

                    inspectorSection(title: "CHARACTER QUOTAS", icon: .characters) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 9) {
                                if let portrait {
                                    AsyncThumbnailView(cacheKey: portrait.id, fileURL: portrait.fileURL, maxPixelSize: 120)
                                        .frame(width: 36, height: 36)
                                        .clipShape(RoundedRectangle(cornerRadius: 7))
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(rollup.character.name)
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(OmniTheme.textPrimary)
                                    Text(String(format: "%.0f%% fulfilled (%d/%d met)", rollup.fulfillmentPercent, rollup.metRuleCount, rollup.totalRuleCount))
                                        .font(.system(size: 10.5))
                                        .foregroundColor(OmniTheme.textSecondary)
                                }
                            }

                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "FULFILLED", value: "\(rollup.totalFulfilledCappedCount)/\(rollup.totalRequiredCount)")
                                metricTile(label: "MISSING", value: "\(rollup.totalMissingCount)")
                                metricTile(label: "SCOPED ASSETS", value: "\(rollup.totalScopedAssets)")
                                metricTile(label: "CATEGORIES", value: "\(rollup.activeCategoryIds.count)")
                            }

                            filterInAssetsButton("Filter Character in Vault →") {
                                vaultStore.openVaultAssetsFiltered(
                                    navState: navState,
                                    characterId: characterId,
                                    storyUsage: report.scope.vaultStoryUsageFilter
                                )
                            }
                        }
                    }

                    if !unmet.isEmpty {
                        inspectorSection(title: "UNMET QUOTAS (\(unmet.count))", icon: .checklist) {
                            VStack(spacing: 5) {
                                ForEach(unmet) { status in
                                    Button {
                                        vaultStore.characterOverviewSelection = .quotaCell(characterId: characterId, tagName: status.tagName)
                                    } label: {
                                        HStack {
                                            Text("#\(status.tagName)")
                                                .font(.system(size: 11, weight: .semibold))
                                                .foregroundColor(OmniTheme.textPrimary)
                                            Spacer()
                                            Text("\(status.existingCount)/\(status.requiredCount)")
                                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                                .foregroundColor(status.existingCount > 0 ? OmniTheme.statusWarning : OmniTheme.highlight)
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 5)
                                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.45)))
                                    }
                                    .buttonStyle(.plain)
                                    .pointingHandCursor()
                                }
                            }
                        }
                    }
                } else {
                    characterOverviewDefaultSnapshot(report: report)
                }

            case .categorySummary(let categoryId):
                if let summary = report.categorySummary(categoryId: categoryId) {
                    let unmet = summary.statuses.filter { !$0.isMet }

                    inspectorSection(title: "CATEGORY QUOTAS", icon: .tag) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(summary.displayName)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(OmniTheme.textPrimary)

                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "FULFILLMENT", value: String(format: "%.0f%%", summary.fulfillmentPercent))
                                metricTile(label: "RULES MET", value: "\(summary.metRuleCount)/\(summary.totalRuleCount)")
                                metricTile(label: "PAGES NEEDED", value: "\(summary.totalMissingCount)")
                                metricTile(label: "QUOTA TAGS", value: "\(summary.tagNames.count)")
                            }
                        }
                    }

                    if !unmet.isEmpty {
                        inspectorSection(title: "MISSING IN CATEGORY (\(unmet.count))", icon: .checklist) {
                            VStack(spacing: 5) {
                                ForEach(unmet.prefix(12)) { status in
                                    Button {
                                        vaultStore.characterOverviewSelection = .quotaCell(characterId: status.characterId, tagName: status.tagName)
                                    } label: {
                                        HStack {
                                            Text("\(status.characterName) · #\(status.tagName)")
                                                .font(.system(size: 10.5, weight: .medium))
                                                .foregroundColor(OmniTheme.textPrimary)
                                                .lineLimit(1)
                                            Spacer()
                                            Text("\(status.existingCount)/\(status.requiredCount)")
                                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                                .foregroundColor(OmniTheme.statusWarning)
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 5)
                                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.45)))
                                    }
                                    .buttonStyle(.plain)
                                    .pointingHandCursor()
                                }
                            }
                        }
                    }
                } else {
                    characterOverviewDefaultSnapshot(report: report)
                }
            }
        } else {
            characterOverviewDefaultSnapshot(report: report)
        }
    }

    @ViewBuilder
    private func characterOverviewDefaultSnapshot(report: CharacterQuotaOverviewReport) -> some View {
        inspectorSection(title: "CAST QUOTA SNAPSHOT", icon: .storyboard) {
            VStack(alignment: .leading, spacing: 8) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    metricTile(label: "FULFILLMENT", value: String(format: "%.0f%%", report.overallFulfillmentPercent))
                    metricTile(label: "RULES MET", value: "\(report.metQuotaRules)/\(report.totalQuotaRules)")
                    metricTile(label: "MISSING RENDERS", value: "\(report.totalMissingCount)")
                    metricTile(label: "ACTIVE CATEGORIES", value: "\(report.activeCategories.count)")
                }

                if report.totalQuotaRules > 0 {
                    actionChip("Copy Missing Shot List") {
                        vaultStore.copyCharacterMissingQuotaShotList()
                    }
                }
            }
        }
        emptyInspectorState("Click any Character row or Quota cell on the left to preview matching renders and filter Vault Assets.")
    }

    // MARK: - Live Story Inspector

    @ViewBuilder
    private var storyInspector: some View {
        if navState.activeSubTab.id == "story.overview" {
            storyOverviewInspector
        } else if let beat = vaultStore.selectedBeat {
            if let placement = vaultStore.selectedPlacement,
               let asset = vaultStore.asset(forId: placement.assetId) {
                inspectorSection(title: "SELECTED PLACEMENT", icon: .photo) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            ComicPageThumbnailView(cacheKey: asset.id, fileURL: asset.fileURL, maxPixelSize: 220, cornerRadius: 7)
                                .frame(width: 48, height: 72)
                                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(asset.filename)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(1)
                                Text("\(asset.width)×\(asset.height) · \(asset.fileSizeText)")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(OmniTheme.textMuted)
                            }
                        }

                        VStack(spacing: 6) {
                            HStack(spacing: 6) {
                                actionChip(asset.isFinished ? "Finished ✓" : "Mark Finished ✓") {
                                    vaultStore.toggleAssetFinished(asset)
                                }
                                actionChip("Open in Finish →") {
                                    vaultStore.selectedFinishPlacementId = placement.id
                                    navState.openSubTab("finish.workbench", in: .finish)
                                }
                            }
                            HStack(spacing: 6) {
                                actionChip("Show in Vault") {
                                    vaultStore.clearVaultFilters()
                                    vaultStore.selectVaultAsset(asset)
                                    navState.openSubTab("vault.assets", in: .vault)
                                }
                                actionChip("Remove from Beat", destructive: true) {
                                    vaultStore.removePlacement(placement)
                                }
                            }
                            HStack(spacing: 6) {
                                actionChip(vaultStore.externalEditorButtonTitle) {
                                    vaultStore.editAssetInAffinity(asset)
                                }
                                actionChip("Replace File…") {
                                    vaultStore.openReplaceFilePicker(for: asset)
                                }
                            }
                        }
                    }
                }

                inspectorSection(title: "SPEECH BUBBLES & NOTES", icon: .scriptStudio) {
                    placementNotesEditorContent(for: placement)
                }

                inspectorSection(title: "CAST ON PAGE", icon: .characters) {
                    VStack(alignment: .leading, spacing: 8) {
                        Menu {
                            Button("No Primary Character") {
                                vaultStore.assignCharacterToAssets(nil, assetIds: [asset.id])
                            }
                            Divider()
                            ForEach(vaultStore.characters) { char in
                                Button(char.name) {
                                    vaultStore.assignCharacterToAssets(char.id, assetIds: [asset.id])
                                }
                            }
                        } label: {
                            HStack {
                                Text(vaultStore.characterName(for: asset.characterId) ?? "No Primary Character")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                Spacer()
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.system(size: 9.5))
                                    .foregroundColor(OmniTheme.textSecondary)
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.65)))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                        }
                        .menuStyle(.borderlessButton)
                        .pointingHandCursor()

                        coStarPickerRow(
                            assignedCoStarIds: asset.secondaryCharacterIds,
                            excludedCharacterIds: Set(([asset.characterId].compactMap { $0 }) + asset.secondaryCharacterIds),
                            onRemove: { cid in
                                vaultStore.removeSecondaryCharacter(cid, fromAssetId: asset.id)
                            },
                            onAdd: { cid in
                                vaultStore.toggleSecondaryCharacterOnAssets(cid, assetIds: [asset.id])
                            }
                        )
                    }
                }
            }

            inspectorSection(title: "BEAT DETAILS", icon: .scenes) {
                VStack(alignment: .leading, spacing: 10) {
                    labeledField("TITLE", text: $editBeatTitle)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("DESCRIPTION")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)
                        TextEditor(text: $editBeatDescription)
                            .font(.system(size: 11.5))
                            .scrollContentBackground(.hidden)
                            .frame(height: 76)
                            .padding(6)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.55)))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                    }

                    labeledField("TARGET PAGES", text: $editBeatPages)

                    Button {
                        var updated = beat
                        let cleanTitle = editBeatTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                        updated.title = cleanTitle.isEmpty ? beat.title : cleanTitle
                        updated.description = editBeatDescription
                        updated.targetPages = max(1, Int(editBeatPages.trimmingCharacters(in: .whitespacesAndNewlines)) ?? beat.targetPages)
                        vaultStore.updateBeat(updated)
                    } label: {
                        Text("Save Beat")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()

                    Button {
                        vaultStore.deleteBeat(beat)
                    } label: {
                        Text("Delete Beat")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(OmniTheme.highlight)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.highlight.opacity(0.35), lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }

            if let chapter = vaultStore.selectedChapter {
                inspectorSection(title: "CHAPTER CONTEXT", icon: .tree) {
                    VStack(alignment: .leading, spacing: 8) {
                        if !chapter.purpose.isEmpty {
                            Text(chapter.purpose)
                                .font(.system(size: 11))
                                .foregroundColor(OmniTheme.textSecondary)
                        }
                        if !chapter.dialogueIdeas.isEmpty {
                            Text("DIALOGUE IDEAS")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                            Text(chapter.dialogueIdeas)
                                .font(.system(size: 10.5))
                                .foregroundColor(OmniTheme.textSecondary)
                        }

                        HStack(spacing: 6) {
                            actionChip("Copy Script") {
                                vaultStore.copyChapterScriptToClipboard(chapter)
                            }
                            actionChip("Export .txt…") {
                                vaultStore.exportChapterScriptToTxt(chapter)
                            }
                        }

                        Button {
                            vaultStore.deleteChapter(chapter)
                        } label: {
                            Text("Delete Chapter")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(OmniTheme.highlight)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.highlight.opacity(0.35), lineWidth: 0.8))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }
            }
        } else {
            emptyInspectorState("Select a Story Template or Beat to inspect and edit its details.")
        }
    }

    // MARK: - Story Overview Inspector

    @ViewBuilder
    private var storyOverviewInspector: some View {
        switch vaultStore.storyOverviewMode {
        case .status:
            statusOverviewInspector
        case .castMatrix:
            castMatrixOverviewInspector
        case .quotas:
            storyQuotasOverviewInspector
        case .openGaps:
            openGapsOverviewInspector
        case .storyDoctor:
            storyDoctorOverviewInspector
        case .pacingAndMotifs:
            pacingMotifsOverviewInspector
        }
    }

    @ViewBuilder
    private var storyQuotasOverviewInspector: some View {
        let qReport = vaultStore.storyQuotaReport

        inspectorSection(title: "STORY QUOTAS SUMMARY", icon: .checklist) {
            VStack(alignment: .leading, spacing: 9) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    metricTile(label: "RULES MET", value: "\(qReport.metQuotas) / \(qReport.totalQuotas)")
                    metricTile(label: "MISSING HITS", value: "\(qReport.totalMissingHits)")
                    metricTile(label: "STORY PAGES", value: "\(qReport.placedPageCount)")
                    metricTile(label: "PROGRESS", value: qReport.isEmpty ? "—" : "\(Int(qReport.overallPercent.rounded()))%")
                }

                if !qReport.isEmpty {
                    HStack(spacing: 6) {
                        actionChip("Copy Quotas Report") {
                            vaultStore.copyStoryQuotasReport()
                        }
                        actionChip("Export .md…") {
                            vaultStore.exportStoryQuotasReportMarkdown()
                        }
                    }
                }
            }
        }

        if let selectedItem = qReport.item(forId: vaultStore.selectedStoryQuotaId) {
            inspectorSection(title: "SELECTED QUOTA RULE", icon: .tag) {
                VStack(alignment: .leading, spacing: 7) {
                    Text(selectedItem.titleText)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)

                    HStack(spacing: 6) {
                        Text(selectedItem.scopeLabel)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(OmniTheme.textSecondary)
                        Text("·")
                            .foregroundColor(OmniTheme.textMuted)
                        Text(selectedItem.ruleKind.badgeLabel)
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.highlight)
                        if selectedItem.quota.leadOnly {
                            Text("LEAD ONLY")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.statusWarning)
                        }
                    }

                    Text("\(selectedItem.placedCount) / \(selectedItem.requiredCount) placed Story page(s)\(selectedItem.isMet ? " — Met ✓" : " — Need +\(selectedItem.remainingCount) more")")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(selectedItem.isMet ? OmniTheme.statusSuccess : OmniTheme.statusWarning)

                    if !selectedItem.quota.note.isEmpty {
                        Text(selectedItem.quota.note)
                            .font(.system(size: 10.5))
                            .foregroundColor(OmniTheme.textMuted)
                    }

                    if !selectedItem.unusedVaultCandidateIds.isEmpty {
                        actionChip("Browse \(selectedItem.unusedVaultCandidateIds.count) Unplaced in Vault →") {
                            vaultStore.openVaultForStoryQuota(selectedItem, navState: navState)
                        }
                    }
                }
            }

            inspectorSection(title: "MATCHING STORY PAGES (\(selectedItem.matchedPages.count))", icon: .photo) {
                if selectedItem.matchedPages.isEmpty {
                    Text("No pages placed in the Story match this quota yet. Only Story-placed pages count.")
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textMuted)
                } else {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(selectedItem.matchedPages) { page in
                            Button {
                                vaultStore.selectedChapterId = page.chapter.id
                                vaultStore.selectedBeatId = page.beat.id
                                vaultStore.selectedPlacementId = page.placement.id
                                navState.openSubTab("story.chapters", in: .story)
                            } label: {
                                VStack(spacing: 4) {
                                    ZStack(alignment: .topTrailing) {
                                        ComicPageThumbnailView(
                                            cacheKey: page.asset.id,
                                            fileURL: page.asset.fileURL,
                                            maxPixelSize: 220,
                                            cornerRadius: 7
                                        )
                                        .aspectRatio(2.0 / 3.0, contentMode: .fit)
                                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                                        Text("p.\(page.globalPageNumber)")
                                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill(Color.black.opacity(0.75)))
                                            .padding(4)
                                    }

                                    HStack(spacing: 4) {
                                        Text(page.beat.title)
                                            .font(.system(size: 8.5))
                                            .foregroundColor(OmniTheme.textSecondary)
                                            .lineLimit(1)
                                        Spacer()
                                        Text(String(format: "Ch %02d", page.chapterIndex + 1))
                                            .font(.system(size: 8.5, design: .monospaced))
                                            .foregroundColor(OmniTheme.textMuted)
                                    }
                                }
                                .padding(5)
                                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.45)))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle.opacity(0.8), lineWidth: 0.7))
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                        }
                    }
                }
            }
        } else {
            emptyInspectorState("Select any Story Quota row on the left to inspect matching placed Story pages and unused Vault candidates.")
        }
    }

    @ViewBuilder
    private var statusOverviewInspector: some View {
        let analytics = vaultStore.storyComprehensiveAnalytics
        let report = vaultStore.preFlightReport
        let health = analytics.healthScore

        inspectorSection(title: "BOOK HEALTH SUMMARY", icon: .shield) {
            VStack(alignment: .leading, spacing: 9) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    metricTile(label: "SCORE", value: "\(health.score) / 100")
                    metricTile(label: "ERR / WARN", value: "\(health.activeErrorCount) / \(health.activeWarningCount)")
                    metricTile(label: "NOTES COPY", value: "\(analytics.totalNotedPages) / \(analytics.totalPlacedPages)p")
                    metricTile(label: "PDF READY", value: "\(report.chaptersWithReadyPdfCount) / \(report.totalChapters)")
                }

                HStack(spacing: 6) {
                    actionChip("Copy Audit Report") {
                        vaultStore.copyFullStoryAuditReport()
                    }
                    actionChip("Export .md…") {
                        vaultStore.exportFullStoryAuditReportMarkdown()
                    }
                }
            }
        }

        if !analytics.activeFindings.isEmpty {
            inspectorSection(title: "TOP STORY DOCTOR ITEMS", icon: .checklist) {
                VStack(spacing: 6) {
                    ForEach(analytics.activeFindings.prefix(5)) { finding in
                        Button {
                            if let chId = finding.chapterId { vaultStore.selectedChapterId = chId }
                            if let beatId = finding.beatId { vaultStore.selectedBeatId = beatId }
                            vaultStore.selectedPlacementId = finding.placementId
                            navState.openSubTab("story.chapters", in: .story)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("[\(finding.severity.label)] \(finding.title)")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                Text(finding.detail)
                                    .font(.system(size: 9.5))
                                    .foregroundColor(OmniTheme.textMuted)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(7)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.48)))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var storyDoctorOverviewInspector: some View {
        let analytics = vaultStore.storyComprehensiveAnalytics
        let health = analytics.healthScore

        inspectorSection(title: "AUDIT BREAKDOWN", icon: .shield) {
            VStack(alignment: .leading, spacing: 9) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    metricTile(label: "ERRORS", value: "\(health.activeErrorCount)")
                    metricTile(label: "WARNINGS", value: "\(health.activeWarningCount)")
                    metricTile(label: "SUGGESTIONS", value: "\(health.activeInfoCount)")
                    metricTile(label: "IGNORED", value: "\(health.dismissedCount)")
                }

                VStack(spacing: 4) {
                    ForEach(StoryAuditCategory.allCases) { cat in
                        let cnt = analytics.activeFindings.filter { $0.category == cat }.count
                        HStack {
                            Text(cat.label)
                                .font(.system(size: 10.5))
                                .foregroundColor(OmniTheme.textSecondary)
                            Spacer()
                            Text("\(cnt)")
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundColor(cnt > 0 ? OmniTheme.highlight : OmniTheme.textMuted)
                        }
                    }
                }

                if health.dismissedCount > 0 {
                    actionChip("Restore All Dismissed (\(health.dismissedCount))") {
                        vaultStore.restoreAllDismissedAuditFindings()
                    }
                }

                actionChip("Copy Audit Report") {
                    vaultStore.copyFullStoryAuditReport()
                }
            }
        }
    }

    @ViewBuilder
    private var pacingMotifsOverviewInspector: some View {
        let analytics = vaultStore.storyComprehensiveAnalytics
        let orderedPages = vaultStore.orderedStoryPages

        if case .motif(let motifId, let chapterId) = vaultStore.storyOverviewSelection,
           let rule = vaultStore.storyMotifs.first(where: { $0.id == motifId }) {
            let matches = StoryAnalyticsEngine.matchingPages(forMotif: rule, chapterId: chapterId, orderedPages: orderedPages)
            let chapterCol = chapterId.flatMap { chId in vaultStore.storyChapters.enumerated().first(where: { $0.element.id == chId }) }

            inspectorSection(title: "MOTIF INSPECTOR", icon: .tag) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(rule.label)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)

                    if let chapterCol {
                        HStack(spacing: 6) {
                            Text(String(format: "Ch %02d · %@", chapterCol.offset + 1, chapterCol.element.title))
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)
                                .lineLimit(1)
                            Spacer()
                            Button {
                                vaultStore.storyOverviewSelection = .motif(motifId: motifId, chapterId: nil)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 11))
                                    .foregroundColor(OmniTheme.textSecondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.burgundy.opacity(0.42)))
                    }

                    Text("Tags: \(rule.matchTags.joined(separator: ", "))")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                }
            }

            overviewMatchedPagesSection(matches: matches)
        } else {
            inspectorSection(title: "PACING & DIALOGUE SUMMARY", icon: .storyboard) {
                let totalP = analytics.totalPlacedPages
                let silentPct = totalP > 0 ? (Double(analytics.totalSilentPages) / Double(totalP)) * 100.0 : 0.0
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    metricTile(label: "TOTAL PAGES", value: "\(totalP) (\(analytics.healthScore.isTotalPageCountEven ? "Even" : "Odd"))")
                    metricTile(label: "RIGHT TURNS", value: "\(analytics.rightTurnEndingsCount) / \(analytics.populatedChaptersCount)")
                    metricTile(label: "TOTAL WORDS", value: "\(analytics.totalWords)")
                    metricTile(label: "SILENT PAGES", value: String(format: "%d (%.0f%%)", analytics.totalSilentPages, silentPct))
                }
            }
            emptyInspectorState("Click any Motif heatmap cell on the left to inspect all matching Story pages.")
        }
    }

    @ViewBuilder
    private var openGapsOverviewInspector: some View {
        let gapsReport = vaultStore.storyOpenGapsReport
        let groups = gapsReport.filteredGroups(by: vaultStore.storyGapFilterMode)

        inspectorSection(title: "OPEN GAPS SUMMARY", icon: .checklist) {
            VStack(alignment: .leading, spacing: 9) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    metricTile(label: "MISSING PAGES", value: "\(gapsReport.totalMissingPages)")
                    metricTile(label: "EMPTY BEATS", value: "\(gapsReport.emptyBeatCount)")
                    metricTile(label: "PARTIAL BEATS", value: "\(gapsReport.partialBeatCount)")
                    metricTile(label: "FILLED BEATS", value: "\(gapsReport.completedBeatCount) / \(gapsReport.totalBeatCount)")
                }

                if gapsReport.totalTargetPages > 0 {
                    let ratio = min(1.0, max(0.0, Double(gapsReport.totalPlacedPages) / Double(gapsReport.totalTargetPages)))
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("TEMPLATE FILL")
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                            Spacer()
                            Text("\(gapsReport.totalPlacedPages)/\(gapsReport.totalTargetPages)p (\(Int((ratio * 100).rounded()))%)")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textSecondary)
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(OmniTheme.bgDeep.opacity(0.85))
                                Capsule()
                                    .fill(gapsReport.totalMissingPages == 0 ? OmniTheme.statusSuccess : OmniTheme.highlight)
                                    .frame(width: max(ratio > 0 ? 4 : 0, geo.size.width * CGFloat(ratio)))
                            }
                        }
                        .frame(height: 6)
                    }
                }

                actionChip("Copy Shot List") {
                    vaultStore.copyOpenGapsShotList()
                }
            }
        }

        if groups.isEmpty {
            emptyInspectorState(
                gapsReport.totalOpenBeatCount == 0
                    ? "All template beats currently meet their target page counts."
                    : "No completely empty beats under current filter."
            )
        } else {
            inspectorSection(title: "BY CHAPTER (\(groups.count))", icon: .tree) {
                VStack(spacing: 5) {
                    ForEach(groups) { group in
                        Button {
                            if let firstGap = group.beatGaps.first {
                                vaultStore.selectedChapterId = group.chapter.id
                                vaultStore.selectedBeatId = firstGap.beat.id
                                vaultStore.selectedPlacementId = nil
                                vaultStore.isStoryVaultDrawerOpen = true
                                navState.openSubTab("story.chapters", in: .story)
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(Color(hex: group.chapter.colorHex))
                                    .frame(width: 6, height: 6)
                                Text(String(format: "%02d · %@", group.chapterNumber, group.chapter.title))
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(1)
                                Spacer()
                                Text("+\(group.missingPages)p")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundColor(OmniTheme.statusWarning)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.45)))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var castMatrixOverviewInspector: some View {
        let report = vaultStore.storyOverviewReport
        let orderedPages = vaultStore.orderedStoryPages
        let validCharIds = Set(vaultStore.characters.map(\.id))

        if let selection = vaultStore.storyOverviewSelection {
            let matches = report.matchingPages(
                for: selection,
                orderedPages: orderedPages,
                validCharacterIds: validCharIds
            )

            switch selection {
            case .character(let charId, let chapterId):
                let row = report.characterRows.first(where: { $0.character.id == charId })
                let chapterCol = chapterId.flatMap { chId in report.chapters.first(where: { $0.id == chId }) }
                let portrait = row?.character.portraitAssetId.flatMap { vaultStore.asset(forId: $0) }

                inspectorSection(title: "CAST DEEP-DIVE", icon: .characters) {
                    VStack(alignment: .leading, spacing: 9) {
                        HStack(spacing: 10) {
                            Group {
                                if let portrait {
                                    ComicPageThumbnailView(cacheKey: portrait.id, fileURL: portrait.fileURL, maxPixelSize: 180, cornerRadius: 6)
                                } else {
                                    ZStack {
                                        OmniTheme.burgundy.opacity(0.55)
                                        Text(String((row?.character.name ?? "?").prefix(1)).uppercased())
                                            .font(.system(size: 15, weight: .bold, design: .rounded))
                                            .foregroundColor(OmniTheme.highlight)
                                    }
                                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                }
                            }
                            .frame(width: 40, height: 60)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.9))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(row?.character.name ?? "Character")
                                    .font(.system(size: 13.5, weight: .bold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(1)

                                if let role = row?.character.role, !role.isEmpty {
                                    Text(role)
                                        .font(.system(size: 10.5))
                                        .foregroundColor(OmniTheme.textSecondary)
                                        .lineLimit(1)
                                }

                                if let firstCh = row?.firstAppearanceChapterNumber,
                                   let firstPg = row?.firstAppearancePageNumber,
                                   let lastCh = row?.lastAppearanceChapterNumber,
                                   let lastPg = row?.lastAppearancePageNumber {
                                    Text("First Ch \(String(format: "%02d", firstCh)) · p.\(firstPg)  |  Last Ch \(String(format: "%02d", lastCh)) · p.\(lastPg)")
                                        .font(.system(size: 9.5, design: .monospaced))
                                        .foregroundColor(OmniTheme.textMuted)
                                        .lineLimit(1)
                                }
                            }
                        }

                        if let chapterCol {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(Color(hex: chapterCol.chapter.colorHex))
                                    .frame(width: 6, height: 6)
                                Text(String(format: "Ch %02d · %@", chapterCol.chapterNumber, chapterCol.chapter.title))
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Button {
                                    vaultStore.storyOverviewSelection = .character(characterId: charId, chapterId: nil)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 11))
                                        .foregroundColor(OmniTheme.textSecondary)
                                }
                                .buttonStyle(.plain)
                                .pointingHandCursor()
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.burgundy.opacity(0.42)))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.8))
                        }

                        if let chapterCol, let cell = row?.cellsByChapterId[chapterCol.id] {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "IN CHAPTER", value: "\(cell.totalCount)p")
                                metricTile(label: "CH. SHARE", value: formatOverviewPercent(cell.chapterSharePercent))
                                metricTile(label: "LEAD / CO", value: "\(cell.leadCount)L / \(cell.coStarCount)C")
                                metricTile(label: "BOOK TOTAL", value: "\(row?.totalPages ?? 0)p (\(formatOverviewPercent(row?.screenTimePercent ?? 0)))")
                            }
                        } else if let row {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                metricTile(label: "PAGES", value: "\(row.totalPages) / \(row.totalStoryPages)")
                                metricTile(label: "SCREEN TIME", value: formatOverviewPercent(row.screenTimePercent))
                                metricTile(label: "LEAD / CO", value: "\(row.leadPages)L / \(row.coStarPages)C")
                                metricTile(label: "CHAPTERS", value: "\(row.chaptersPresentCount) / \(row.totalChaptersCount)")
                            }
                        }

                        VStack(spacing: 6) {
                            if let jumpChapter = chapterCol?.chapter ?? matches.first?.page.chapter {
                                actionChip("Jump to Chapter →") {
                                    vaultStore.selectedChapterId = jumpChapter.id
                                    if let firstMatch = matches.first(where: { $0.page.chapter.id == jumpChapter.id }) {
                                        vaultStore.selectedBeatId = firstMatch.page.beat.id
                                        vaultStore.selectedPlacementId = firstMatch.page.placement.id
                                    } else {
                                        vaultStore.selectedBeatId = vaultStore.beats(forChapterId: jumpChapter.id).first?.id
                                        vaultStore.selectedPlacementId = nil
                                    }
                                    navState.openSubTab("story.chapters", in: .story)
                                }
                            }

                            HStack(spacing: 6) {
                                actionChip("Show in Vault") {
                                    vaultStore.clearVaultFilters()
                                    vaultStore.filterCharacterId = charId
                                    navState.openSubTab("vault.assets", in: .vault)
                                }
                                actionChip("Edit Character") {
                                    vaultStore.selectedCharacterId = charId
                                    navState.openSubTab("characters.roster", in: .characters)
                                }
                            }
                        }
                    }
                }

                if chapterId == nil, let row, !report.chapters.isEmpty {
                    let activeChapters = report.chapters.filter { (row.cellsByChapterId[$0.id]?.totalCount ?? 0) > 0 }
                    if !activeChapters.isEmpty {
                        inspectorSection(title: "BY CHAPTER", icon: .tree) {
                            VStack(spacing: 4) {
                                ForEach(activeChapters) { col in
                                    if let cell = row.cellsByChapterId[col.id] {
                                        Button {
                                            vaultStore.storyOverviewSelection = .character(characterId: charId, chapterId: col.id)
                                        } label: {
                                            HStack(spacing: 6) {
                                                Circle()
                                                    .fill(Color(hex: col.chapter.colorHex))
                                                    .frame(width: 5, height: 5)
                                                Text(String(format: "%02d · %@", col.chapterNumber, col.chapter.title))
                                                    .font(.system(size: 10.5, weight: .medium))
                                                    .foregroundColor(OmniTheme.textPrimary)
                                                    .lineLimit(1)
                                                Spacer()
                                                Text("\(cell.totalCount)p")
                                                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                                    .foregroundColor(OmniTheme.highlight)
                                                if cell.coStarCount > 0 {
                                                    Text("(\(cell.leadCount)L/\(cell.coStarCount)C)")
                                                        .font(.system(size: 9, design: .monospaced))
                                                        .foregroundColor(OmniTheme.textMuted)
                                                }
                                            }
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 5)
                                            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.45)))
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                        .pointingHandCursor()
                                    }
                                }
                            }
                        }
                    }
                }

                overviewMatchedPagesSection(matches: matches)

            case .unassigned(let chapterId):
                let chapterCol = chapterId.flatMap { chId in report.chapters.first(where: { $0.id == chId }) }

                inspectorSection(title: "UNTAGGED PAGES", icon: .characters) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(matches.count) page(s) without a character")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(OmniTheme.statusWarning)

                        if let chapterCol {
                            HStack(spacing: 6) {
                                Text(String(format: "Ch %02d · %@", chapterCol.chapterNumber, chapterCol.chapter.title))
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(1)
                                Spacer()
                                Button {
                                    vaultStore.storyOverviewSelection = .unassigned(chapterId: nil)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 11))
                                        .foregroundColor(OmniTheme.textSecondary)
                                }
                                .buttonStyle(.plain)
                                .pointingHandCursor()
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.statusWarning.opacity(0.14)))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.statusWarning.opacity(0.4), lineWidth: 0.8))
                        } else {
                            Text("Assign a character below to include these pages in cast screen time.")
                                .font(.system(size: 10.5))
                                .foregroundColor(OmniTheme.textSecondary)
                        }
                    }
                }

                inspectorSection(title: "QUICK CHARACTER ASSIGN", icon: .checklist) {
                    if matches.isEmpty {
                        Text("No untagged pages in this scope.")
                            .font(.system(size: 11))
                            .foregroundColor(OmniTheme.textMuted)
                    } else {
                        VStack(spacing: 8) {
                            ForEach(matches) { item in
                                HStack(spacing: 8) {
                                    ComicPageThumbnailView(
                                        cacheKey: item.page.asset.id,
                                        fileURL: item.page.asset.fileURL,
                                        maxPixelSize: 160,
                                        cornerRadius: 5
                                    )
                                    .frame(width: 34, height: 51)
                                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(String(format: "p.%d · Ch %02d", item.page.globalPageNumber, item.page.chapterIndex + 1))
                                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                                            .foregroundColor(OmniTheme.textPrimary)
                                            .lineLimit(1)
                                        Text(item.page.beat.title)
                                            .font(.system(size: 9.5))
                                            .foregroundColor(OmniTheme.textMuted)
                                            .lineLimit(1)

                                        HStack(spacing: 5) {
                                            Menu {
                                                if vaultStore.characters.isEmpty {
                                                    Text("No characters yet")
                                                } else {
                                                    ForEach(vaultStore.characters) { ch in
                                                        Button(ch.name) {
                                                            vaultStore.assignCharacterToAssets(ch.id, assetIds: [item.page.asset.id])
                                                        }
                                                    }
                                                }
                                            } label: {
                                                HStack(spacing: 4) {
                                                    Text("Assign…")
                                                    Image(systemName: "chevron.down")
                                                        .font(.system(size: 8))
                                                }
                                                .font(.system(size: 10, weight: .semibold))
                                                .foregroundColor(OmniTheme.statusWarning)
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 3)
                                                .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.statusWarning.opacity(0.14)))
                                                .overlay(RoundedRectangle(cornerRadius: 5).stroke(OmniTheme.statusWarning.opacity(0.45), lineWidth: 0.7))
                                            }
                                            .menuStyle(.borderlessButton)
                                            .fixedSize()
                                            .pointingHandCursor()

                                            Button {
                                                vaultStore.selectedChapterId = item.page.chapter.id
                                                vaultStore.selectedBeatId = item.page.beat.id
                                                vaultStore.selectedPlacementId = item.page.placement.id
                                                navState.openSubTab("story.chapters", in: .story)
                                            } label: {
                                                Text("Jump →")
                                                    .font(.system(size: 10, weight: .semibold))
                                                    .foregroundColor(OmniTheme.textSecondary)
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 3)
                                                    .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.bgCard.opacity(0.6)))
                                            }
                                            .buttonStyle(.plain)
                                            .pointingHandCursor()
                                        }
                                    }
                                    Spacer(minLength: 2)
                                }
                                .padding(6)
                                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.42)))
                            }
                        }
                    }
                }
            case .pairing(let charAId, let charBId):
                let nameA = vaultStore.characterName(for: charAId) ?? "Character A"
                let nameB = vaultStore.characterName(for: charBId) ?? "Character B"

                inspectorSection(title: "CHARACTER PAIRING", icon: .characters) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(nameA) × \(nameB)")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(OmniTheme.textPrimary)
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                            metricTile(label: "SHARED PAGES", value: "\(matches.count)")
                            let chSet = Set(matches.map { $0.page.chapter.id })
                            metricTile(label: "CHAPTERS", value: "\(chSet.count)")
                        }
                    }
                }

                overviewMatchedPagesSection(matches: matches)

            case .motif(let motifId, let chapterId):
                let rule = vaultStore.storyMotifs.first(where: { $0.id == motifId })
                let motifMatches = rule.map {
                    StoryAnalyticsEngine.matchingPages(forMotif: $0, chapterId: chapterId, orderedPages: orderedPages)
                } ?? []
                inspectorSection(title: "MOTIF SELECTION", icon: .tag) {
                    Text(rule?.label ?? "Motif")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)
                }
                overviewMatchedPagesSection(matches: motifMatches)
            }
        } else {
            inspectorSection(title: "OVERVIEW SUMMARY", icon: .storyboard) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    metricTile(label: "STORY PAGES", value: "\(report.totalStoryPages)")
                    metricTile(label: "CHAPTERS", value: "\(report.chapters.count)")
                    metricTile(label: "ACTIVE CAST", value: "\(report.activeCastCount) / \(report.totalCastCount)")
                    metricTile(label: "UNTAGGED", value: "\(report.unassignedTotalPages)")
                }
            }
            emptyInspectorState("Click any Character row or Chapter cell in the matrix to inspect screen time and placed pages.")
        }
    }

    @ViewBuilder
    private func overviewMatchedPagesSection(matches: [StoryOverviewPageAppearance]) -> some View {
        inspectorSection(title: "STORY PAGES (\(matches.count))", icon: .photo) {
            if matches.isEmpty {
                Text("No placed Story pages match this selection.")
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textMuted)
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(matches) { item in
                        Button {
                            vaultStore.selectedChapterId = item.page.chapter.id
                            vaultStore.selectedBeatId = item.page.beat.id
                            vaultStore.selectedPlacementId = item.page.placement.id
                            navState.openSubTab("story.chapters", in: .story)
                        } label: {
                            VStack(spacing: 4) {
                                ZStack(alignment: .topTrailing) {
                                    ComicPageThumbnailView(
                                        cacheKey: item.page.asset.id,
                                        fileURL: item.page.asset.fileURL,
                                        maxPixelSize: 220,
                                        cornerRadius: 7
                                    )
                                    .aspectRatio(2.0 / 3.0, contentMode: .fit)
                                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                                    Text("p.\(item.page.globalPageNumber)")
                                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(Color.black.opacity(0.75)))
                                        .padding(4)
                                }

                                HStack(spacing: 4) {
                                    Text(item.isLead ? "LEAD" : "CO-STAR")
                                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                                        .foregroundColor(item.isLead ? OmniTheme.highlight : OmniTheme.statusWarning)
                                    Spacer()
                                    Text(String(format: "Ch %02d", item.page.chapterIndex + 1))
                                        .font(.system(size: 8.5, design: .monospaced))
                                        .foregroundColor(OmniTheme.textMuted)
                                }
                            }
                            .padding(5)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.45)))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle.opacity(0.8), lineWidth: 0.7))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .contextMenu {
                            Button("Jump to Story Page") {
                                vaultStore.selectedChapterId = item.page.chapter.id
                                vaultStore.selectedBeatId = item.page.beat.id
                                vaultStore.selectedPlacementId = item.page.placement.id
                                navState.openSubTab("story.chapters", in: .story)
                            }
                            Button("Open in Finish") {
                                vaultStore.selectedFinishPlacementId = item.page.placement.id
                                navState.openSubTab("finish.workbench", in: .finish)
                            }
                            Button("Show in Vault") {
                                vaultStore.clearVaultFilters()
                                vaultStore.selectVaultAsset(item.page.asset)
                                navState.openSubTab("vault.assets", in: .vault)
                            }
                            Button("Quick Look") {
                                vaultStore.quickLookAsset = item.page.asset
                            }
                        }
                    }
                }
            }
        }
    }

    private func formatOverviewPercent(_ pct: Double) -> String {
        if pct <= 0 { return "0%" }
        if pct < 10.0 { return String(format: "%.1f%%", pct) }
        return String(format: "%.0f%%", pct)
    }

    // MARK: - Live Finish Inspector

    @ViewBuilder
    private var finishInspector: some View {
        if let page = vaultStore.selectedFinishPage {
            let asset = page.asset

            inspectorSection(title: "SELECTED STORY PAGE", icon: .photo) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        ComicPageThumbnailView(cacheKey: asset.id, fileURL: asset.fileURL, maxPixelSize: 240, cornerRadius: 7)
                            .frame(width: 52, height: 78)
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                        VStack(alignment: .leading, spacing: 3) {
                            Text(asset.filename)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)
                                .lineLimit(1)
                            Text("Page #\(page.globalPageNumber) · \(page.chapter.title)")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(OmniTheme.highlight)
                                .lineLimit(1)
                            Text("\(page.beat.title) · \(asset.width)×\(asset.height)")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                                .lineLimit(1)
                        }
                    }

                    Button {
                        vaultStore.toggleAssetFinished(asset)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: asset.isFinished ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 13, weight: .bold))
                            Text(asset.isFinished ? "Finished ✓ (Click to Reopen)" : "Mark Page as Finished ✓")
                                .font(.system(size: 11.5, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(
                                    asset.isFinished
                                        ? AnyShapeStyle(OmniTheme.statusSuccess.opacity(0.8))
                                        : AnyShapeStyle(OmniTheme.redGradient)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }

            inspectorSection(title: "REWORK STATUS FLAG", icon: .checklist) {
                workflowStageStrip(currentStage: asset.workflowStage) { stage in
                    let next: WorkflowStage? = (asset.workflowStage == stage) ? nil : stage
                    vaultStore.setWorkflowStage(next, forAssetIds: [asset.id])
                }
            }

            inspectorSection(title: "SPEECH BUBBLES & NOTES", icon: .scriptStudio) {
                placementNotesEditorContent(for: page.placement)
            }

            inspectorSection(title: "ACTIONS", icon: .folder) {
                VStack(spacing: 6) {
                    HStack(spacing: 6) {
                        actionChip(vaultStore.externalEditorButtonTitle) {
                            vaultStore.editAssetInAffinity(asset)
                        }
                        actionChip("Replace File…") {
                            vaultStore.openReplaceFilePicker(for: asset)
                        }
                    }
                    HStack(spacing: 6) {
                        actionChip("Show in Story") {
                            vaultStore.selectedChapterId = page.chapter.id
                            vaultStore.selectedBeatId = page.beat.id
                            vaultStore.selectedPlacementId = page.placement.id
                            navState.openSubTab("story.chapters", in: .story)
                        }
                        actionChip("Show in Vault") {
                            vaultStore.clearVaultFilters()
                            vaultStore.selectVaultAsset(asset)
                            navState.openSubTab("vault.assets", in: .vault)
                        }
                    }
                    HStack(spacing: 6) {
                        actionChip("Finder") {
                            vaultStore.revealInFinder(asset.fileURL)
                        }
                        actionChip("Sync Chapter") {
                            vaultStore.syncChapterToAffinity(page.chapter)
                        }
                    }
                    HStack(spacing: 6) {
                        actionChip("Copy Ch. Script") {
                            vaultStore.copyChapterScriptToClipboard(page.chapter)
                        }
                        actionChip("Export Ch. .txt") {
                            vaultStore.exportChapterScriptToTxt(page.chapter)
                        }
                    }
                }
            }
        } else {
            emptyInspectorState("Select any placed Story page in Finish to rework it in Affinity or mark it Finished ✓.")
        }
    }

    // MARK: - Live Publish Inspector

    private var publishInspector: some View {
        let report = vaultStore.preFlightReport
        let planner = vaultStore.publishPlannerReport
        let missingCount = report.chaptersMissingPdf.count

        return VStack(spacing: 12) {
            publishRunwayInspectorCard(planner: planner)

            inspectorSection(title: "CHAPTER PDF PRE-FLIGHT", icon: .cover) {
                VStack(alignment: .leading, spacing: 8) {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        metricTile(label: "CHAPTER PDFs", value: "\(report.chaptersWithReadyPdfCount) / \(report.totalChapters)")
                        metricTile(label: "MISSING PDFs", value: "\(missingCount)")
                        metricTile(label: "PDF PAGES", value: "\(report.totalPdfPages)")
                        metricTile(label: "AFFINITY FILES", value: "\(report.chaptersWithAffinityCount) / \(report.totalChapters)")
                    }

                    if !report.chaptersMissingPdf.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("MISSING CHAPTER PDFs")
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.statusWarning)

                            ForEach(report.chaptersMissingPdf.prefix(5)) { ch in
                                HStack(spacing: 5) {
                                    Circle()
                                        .fill(OmniTheme.statusWarning)
                                        .frame(width: 5, height: 5)
                                    Text(String(format: "%02d · %@", ch.chapterIndex + 1, ch.chapter.title))
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundColor(OmniTheme.textPrimary)
                                        .lineLimit(1)
                                }
                            }
                            if report.chaptersMissingPdf.count > 5 {
                                Text("+\(report.chaptersMissingPdf.count - 5) more")
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundColor(OmniTheme.textMuted)
                            }
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.statusWarning.opacity(0.08)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.statusWarning.opacity(0.35), lineWidth: 0.8))
                    }
                }
            }

            inspectorSection(title: "FINAL PDF/X-1a MERGE", icon: .externalLink) {
                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("COLOR PROFILE")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)
                        Text(vaultStore.selectedPublishICCProfile.displayName)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(OmniTheme.textPrimary)
                            .lineLimit(2)
                    }

                    Button {
                        vaultStore.mergeFinalBookPDF()
                    } label: {
                        Text(vaultStore.isExportingPublish ? "Merging PDF/X-1a…" : "Merge Final PDF/X-1a…")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                    }
                    .buttonStyle(.plain)
                    .disabled(vaultStore.isExportingPublish || report.totalChapters == 0)
                    .opacity(vaultStore.isExportingPublish || report.totalChapters == 0 ? 0.5 : 1.0)
                    .pointingHandCursor()
                }
            }
        }
    }

    private func publishRunwayInspectorCard(planner: PublishPlannerReport) -> some View {
        let accent: Color = {
            switch planner.status {
            case .onTrack, .complete: return OmniTheme.statusSuccess
            case .tight: return OmniTheme.statusWarning
            case .behind: return OmniTheme.highlight
            case .noDateSet: return OmniTheme.textMuted
            }
        }()

        let df = DateFormatter()
        df.dateFormat = "MMM d"
        let projectedStr = df.string(from: planner.projectedFinishDate)
        let daysLeftStr = planner.calendarDaysLeft.map { "\($0)d" } ?? "—"
        let effortStr = "\(PublishPlannerEngine.formatNumber(planner.totalWorkdaysNeeded))d"
        let bufferStr: String = {
            guard let buf = planner.bufferWorkdays else { return "—" }
            let prefix = buf >= 0 ? "+" : "-"
            return "\(prefix)\(PublishPlannerEngine.formatNumber(abs(buf)))d"
        }()

        return inspectorSection(title: "PUBLICATION RUNWAY", icon: .timelineStudio) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Circle().fill(accent).frame(width: 6, height: 6)
                    Text(planner.status.badgeLabel)
                        .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                        .foregroundColor(accent)
                    Spacer()
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 6).fill(accent.opacity(0.14)))

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    metricTile(label: "DAYS LEFT", value: daysLeftStr)
                    metricTile(label: "EFFORT", value: effortStr)
                    metricTile(label: "PROJECTED", value: projectedStr)
                    metricTile(label: "BUFFER", value: bufferStr)
                }

                Text("\(planner.missingArtPages) missing art · \(planner.unfinishedArtPages) unfinished · \(planner.remainingLetteringPages) bubbles left")
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundColor(OmniTheme.textSecondary)
                    .lineLimit(2)

                if navState.activeSubTab.id != "publish.overview" {
                    Button("Open Planner Overview →") {
                        navState.openSubTab("publish.overview", in: .publish)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(OmniTheme.highlight)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.burgundy.opacity(0.4)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.highlight.opacity(0.35), lineWidth: 0.8))
                    .pointingHandCursor()
                }
            }
        }
    }

    // MARK: - Helpers

    private var activeNotesPlacement: StoryPlacement? {
        if navState.activeMode == .story, navState.activeSubTab.id == "story.chapters" {
            return vaultStore.selectedPlacement
        }
        if navState.activeMode == .finish, navState.activeSubTab.id == "finish.workbench" {
            return vaultStore.selectedFinishPage?.placement
        }
        return nil
    }

    private func flushPendingPlacementNotes() {
        notesDebounceTask?.cancel()
        notesDebounceTask = nil
        if let prevId = editingPlacementId,
           vaultStore.storyPlacements.contains(where: { $0.id == prevId }) {
            vaultStore.updatePlacementNotes(placementId: prevId, notes: editPlacementNotes)
        }
    }

    private func syncPlacementNotes() {
        let next = activeNotesPlacement
        if editingPlacementId != next?.id {
            flushPendingPlacementNotes()
        }
        isSyncingNotesField = true
        editingPlacementId = next?.id
        editPlacementNotes = next?.notes ?? ""
        notesSavedIndicator = false
        DispatchQueue.main.async {
            isSyncingNotesField = false
        }
    }

    @ViewBuilder
    private func placementNotesEditorContent(for placement: StoryPlacement) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Lettering / speech bubble copy")
                    .font(.system(size: 9.5))
                    .foregroundColor(OmniTheme.textMuted)
                Spacer()
                if notesSavedIndicator {
                    Text("Saved ✓")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.statusSuccess)
                }
            }

            ZStack(alignment: .topLeading) {
                TextEditor(text: $editPlacementNotes)
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textPrimary)
                    .scrollContentBackground(.hidden)
                    .frame(height: 92)
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.6)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                    .onChange(of: editPlacementNotes) { _, newValue in
                        guard !isSyncingNotesField, editingPlacementId == placement.id else { return }
                        notesSavedIndicator = false
                        notesDebounceTask?.cancel()
                        notesDebounceTask = Task {
                            try? await Task.sleep(nanoseconds: 350_000_000)
                            guard !Task.isCancelled else { return }
                            await MainActor.run {
                                vaultStore.updatePlacementNotes(placementId: placement.id, notes: newValue)
                                notesSavedIndicator = true
                            }
                        }
                    }

                if editPlacementNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("Speech bubbles, captions, SFX…")
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textMuted.opacity(0.65))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 10)
                        .allowsHitTesting(false)
                }
            }
        }
    }

    private func syncBeatForm() {
        guard let beat = vaultStore.selectedBeat else {
            editBeatTitle = ""
            editBeatDescription = ""
            editBeatPages = "4"
            return
        }
        editBeatTitle = beat.title
        editBeatDescription = beat.description
        editBeatPages = "\(beat.targetPages)"
    }

    private func syncCharacterForm() {
        guard let char = vaultStore.selectedCharacter else { return }
        editCharName = char.name
        editCharSpecies = char.species
        editCharRole = char.role
        editCharNotes = char.notes
    }

    private func syncPromptForm() {
        guard let asset = vaultStore.focusedVaultAsset else {
            editPromptText = ""
            editNegativePromptText = ""
            editModelName = ""
            editSeed = ""
            return
        }
        editPromptText = asset.prompt ?? ""
        editNegativePromptText = asset.negativePrompt ?? ""
        editModelName = asset.modelName ?? ""
        editSeed = asset.seed ?? ""
    }

    private func commonTagsForSelection(assetIds: Set<String>) -> [String] {
        let selectedAssets = vaultStore.assets.filter { assetIds.contains($0.id) }
        guard let first = selectedAssets.first else { return [] }
        return first.tags.filter { candidate in
            selectedAssets.dropFirst().allSatisfy { asset in
                asset.tags.contains { $0.caseInsensitiveCompare(candidate) == .orderedSame }
            }
        }
    }

    private func commonSecondaryCharactersForSelection(assetIds: Set<String>) -> [String] {
        let selectedAssets = vaultStore.assets.filter { assetIds.contains($0.id) }
        guard let first = selectedAssets.first else { return [] }
        return first.secondaryCharacterIds.filter { cid in
            selectedAssets.dropFirst().allSatisfy { $0.secondaryCharacterIds.contains(cid) }
        }
    }

    @ViewBuilder
    private func coStarPickerRow(
        assignedCoStarIds: [String],
        excludedCharacterIds: Set<String>,
        onRemove: @escaping (String) -> Void,
        onAdd: @escaping (String) -> Void
    ) -> some View {
        let availableCoStars = vaultStore.characters.filter { !excludedCharacterIds.contains($0.id) }

        VStack(alignment: .leading, spacing: 6) {
            Text("CO-STARS (OPTIONAL)")
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)

            if !assignedCoStarIds.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 86), spacing: 5)], alignment: .leading, spacing: 5) {
                    ForEach(assignedCoStarIds, id: \.self) { cid in
                        let name = vaultStore.characterName(for: cid) ?? "Unknown"
                        Button {
                            onRemove(cid)
                        } label: {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(OmniTheme.statusWarning)
                                    .frame(width: 5, height: 5)
                                Text(name)
                                    .font(.system(size: 10, weight: .semibold))
                                    .lineLimit(1)
                                Spacer(minLength: 2)
                                Image(systemName: "xmark")
                                    .font(.system(size: 8, weight: .bold))
                            }
                            .foregroundColor(OmniTheme.textPrimary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(OmniTheme.statusWarning.opacity(0.14)))
                            .overlay(Capsule().stroke(OmniTheme.statusWarning.opacity(0.55), lineWidth: 0.8))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }
            }

            if !availableCoStars.isEmpty {
                Menu {
                    ForEach(availableCoStars) { char in
                        Button(char.name) {
                            onAdd(char.id)
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(OmniTheme.statusWarning)
                        Text("Add Co-Star…")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textSecondary)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8.5))
                            .foregroundColor(OmniTheme.textMuted)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.45)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                }
                .menuStyle(.borderlessButton)
                .pointingHandCursor()
            } else if assignedCoStarIds.isEmpty {
                Text("Create additional characters to tag Co-Stars.")
                    .font(.system(size: 9.5))
                    .foregroundColor(OmniTheme.textMuted)
            }
        }
        .padding(.top, 2)
    }

    private func inspectorSection<Content: View>(
        title: String,
        icon: OmniIcon.IconType,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                OmniIcon(icon, size: 11, color: OmniTheme.textSecondary)
                Text(title)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textSecondary)
                Spacer()
            }
            content()
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(OmniTheme.bgDeep.opacity(0.42)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }

    private func metricTile(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
            Text(value)
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundColor(OmniTheme.textPrimary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle.opacity(0.8), lineWidth: 0.8))
    }

    private func copyableHashRow(label: String, value: String) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
                .frame(width: 52, alignment: .leading)

            Text(value.prefix(16) + "…")
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(OmniTheme.textSecondary)
                .lineLimit(1)

            Spacer()

            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(value, forType: .string)
                vaultStore.showToast("\(label) copied.")
            } label: {
                Image(systemName: "doc.on.doc")
                    .font(.system(size: 10))
                    .foregroundColor(OmniTheme.highlight)
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
        }
    }

    private func actionChip(_ title: String, destructive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(destructive ? OmniTheme.highlight : OmniTheme.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.65)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(destructive ? OmniTheme.highlight.opacity(0.4) : OmniTheme.borderSubtle, lineWidth: 0.8))
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    private func labeledField(_ label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
            TextField("", text: text)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.55)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
        }
    }

    private func emptyInspectorState(_ message: String) -> some View {
        VStack(spacing: 8) {
            Text(message)
                .font(.system(size: 11.5))
                .foregroundColor(OmniTheme.textMuted)
                .multilineTextAlignment(.center)
                .padding(16)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Search-First Tag Editor for Inspector

private struct SearchableInspectorTagEditor: View {
    @ObservedObject var vaultStore: VaultStore
    let assignedTags: [String]
    let onToggleTag: (String) -> Void
    let onCreateAndAssignTag: (String, String) -> Void

    @State private var query: String = ""
    @State private var showFullPicker: Bool = false

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var searchMatches: [VaultTag] {
        vaultStore.matchingTags(query: query, limit: 12)
    }

    private var hasExactMatch: Bool {
        vaultStore.tags.contains { $0.name.caseInsensitiveCompare(trimmedQuery) == .orderedSame }
    }

    private func isAssigned(_ name: String) -> Bool {
        assignedTags.contains { $0.caseInsensitiveCompare(name) == .orderedSame }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if assignedTags.isEmpty {
                Text("No tags assigned yet")
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textMuted)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 5)], alignment: .leading, spacing: 5) {
                    ForEach(assignedTags, id: \.self) { tagName in
                        Button {
                            onToggleTag(tagName)
                        } label: {
                            HStack(spacing: 4) {
                                Text("#\(tagName)")
                                    .font(.system(size: 10, weight: .semibold))
                                    .lineLimit(1)
                                Spacer(minLength: 2)
                                Image(systemName: "xmark")
                                    .font(.system(size: 8, weight: .bold))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(OmniTheme.burgundy.opacity(0.85)))
                            .overlay(Capsule().stroke(OmniTheme.highlight.opacity(0.65), lineWidth: 0.8))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }
            }

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 10))
                    .foregroundColor(OmniTheme.textMuted)

                TextField("Search or create tag…", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textPrimary)
                    .onSubmit {
                        submitSearchInput()
                    }

                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 10.5))
                            .foregroundColor(OmniTheme.textMuted)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.6)))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

            if !trimmedQuery.isEmpty {
                VStack(spacing: 3) {
                    ForEach(searchMatches) { tag in
                        let assigned = isAssigned(tag.name)
                        let catTitle = TagTaxonomy.category(forCategoryId: tag.category)?.displayName ?? "Custom"

                        Button {
                            onToggleTag(tag.name)
                            query = ""
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: assigned ? "checkmark.circle.fill" : "plus.circle")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(assigned ? OmniTheme.statusSuccess : OmniTheme.highlight)

                                Text(tag.name)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(1)

                                Spacer()

                                Text(catTitle)
                                    .font(.system(size: 8.5, design: .monospaced))
                                    .foregroundColor(OmniTheme.textMuted)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(assigned ? 0.75 : 0.45)))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }

                    if !hasExactMatch {
                        Button {
                            onCreateAndAssignTag(trimmedQuery, "custom")
                            query = ""
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "plus.circle.fill")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(OmniTheme.highlight)
                                Text("Create & assign \"\(trimmedQuery)\"")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(OmniTheme.highlight)
                                Spacer()
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.burgundy.opacity(0.45)))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }
                .padding(5)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.85)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
            }

            Button {
                showFullPicker.toggle()
            } label: {
                HStack(spacing: 5) {
                    OmniIcon(.tag, size: 10.5, color: OmniTheme.highlight)
                    Text("Browse all \(TagTaxonomy.categories.count) categories…")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(OmniTheme.textSecondary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9))
                        .foregroundColor(OmniTheme.textMuted)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.45)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .popover(isPresented: $showFullPicker) {
                CategorizedTagPickerView(
                    vaultStore: vaultStore,
                    title: "ALL TAG CATEGORIES",
                    selectedTags: Set(assignedTags),
                    onToggle: onToggleTag,
                    onCreateCustomTag: onCreateAndAssignTag
                )
            }
        }
    }

    private func submitSearchInput() {
        let q = trimmedQuery
        guard !q.isEmpty else { return }
        if let exact = vaultStore.tags.first(where: { $0.name.caseInsensitiveCompare(q) == .orderedSame }) {
            onToggleTag(exact.name)
        } else {
            onCreateAndAssignTag(q, "custom")
        }
        query = ""
    }
}
