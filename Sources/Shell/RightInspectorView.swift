import SwiftUI
import AppKit

public struct RightInspectorView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var vaultStore: VaultStore
    public let w3Store: Workspace3Store?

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

    public init(navState: NavigationState, vaultStore: VaultStore, w3Store: Workspace3Store? = nil) {
        self.navState = navState
        self.vaultStore = vaultStore
        self.w3Store = w3Store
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

    @ViewBuilder
    func workflowStageStrip(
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
                                actionChip("Open in Pages →") {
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

            if navState.isWorkspace3Enhanced, let w3Store {
                W3BeatPromptInspectorSection(
                    vaultStore: vaultStore,
                    w3Store: w3Store,
                    w2Store: w3Store.w2Store,
                    beat: beat
                )
            }

            if let chapter = vaultStore.selectedChapter {
                if navState.isStudioWorkspace, let w3Store {
                    W3ChapterGuardrailInspectorSection(
                        w3Store: w3Store,
                        w2Store: w3Store.w2Store,
                        chapter: chapter,
                        placedCount: vaultStore.placementCount(forChapterId: chapter.id)
                    )
                }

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
    func placementNotesEditorContent(for placement: StoryPlacement) -> some View {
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

    func inspectorSection<Content: View>(
        title: String,
        icon: OmniIcon.IconType,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        OmniCollapsibleCard(
            id: OmniCardCollapseStore.normalizedId(prefix: "inspector", title: title),
            title: title,
            icon: icon,
            iconColor: OmniTheme.textSecondary,
            iconSize: 11,
            padding: 12,
            cornerRadius: 12,
            fillOpacity: 0.42,
            titleFontSize: 9.5,
            headerSpacing: 10
        ) {
            content()
        }
    }

    func metricTile(label: String, value: String) -> some View {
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

    func actionChip(_ title: String, destructive: Bool = false, action: @escaping () -> Void) -> some View {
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

    func emptyInspectorState(_ message: String) -> some View {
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
