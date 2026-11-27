import SwiftUI
import UniformTypeIdentifiers

public struct TriageView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState

    @State private var isDropTargeted: Bool = false
    @State private var showPresetTagPicker: Bool = false
    @State private var lastGridSelectionId: String? = nil

    public init(vaultStore: VaultStore, navState: NavigationState) {
        self.vaultStore = vaultStore
        self.navState = navState
    }

    public var body: some View {
        VStack(spacing: 0) {
            topTriageBar

            Rectangle()
                .fill(OmniTheme.borderSubtle)
                .frame(height: 1)

            if vaultStore.triageItems.isEmpty {
                emptyDropZone
            } else if navState.activeSubTab.id == "triage.grid" {
                gridTriageBody
            } else {
                filmstripTriageBody
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(
                    isDropTargeted ? OmniTheme.highlight : Color.clear,
                    lineWidth: isDropTargeted ? 2.2 : 0
                )
        )
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleDrop(providers: providers)
        }
    }

    // MARK: - Top Triage Bar (Import + Preset + Commit)

    private var topTriageBar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    vaultStore.openFilePickerForTriage()
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.plus, size: 11, color: .white)
                        Text("Images / Folder")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(OmniTheme.bgDeep.opacity(0.65))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 1.0)
                    )
                }
                .buttonStyle(.plain)
                .disabled(vaultStore.batchProgress != nil)
                .opacity(vaultStore.batchProgress != nil ? 0.5 : 1.0)
                .pointingHandCursor()

                // Preset Character Picker
                Menu {
                    Button("Preset: No Character") {
                        vaultStore.triagePresetCharacterId = nil
                    }
                    Divider()
                    ForEach(vaultStore.characters) { char in
                        Button(char.name) {
                            vaultStore.triagePresetCharacterId = char.id
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.characters, size: 11, color: OmniTheme.highlight)
                        Text(vaultStore.characterName(for: vaultStore.triagePresetCharacterId) ?? "Preset: Character")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(OmniTheme.textPrimary)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textSecondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(OmniTheme.bgDeep.opacity(0.5))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(OmniTheme.borderSubtle, lineWidth: 1.0)
                    )
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .pointingHandCursor()

                Spacer(minLength: 8)

                if !vaultStore.triageItems.isEmpty {
                    triageCountersStrip
                }

                Button {
                    vaultStore.commitTriageToVault()
                } label: {
                    HStack(spacing: 6) {
                        if vaultStore.isCommitting {
                            ProgressView()
                                .controlSize(.small)
                                .tint(.white)
                        } else {
                            OmniIcon(.check, size: 11, color: .white)
                        }
                        Text(commitButtonLabel)
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(canCommit ? OmniTheme.redGradient : LinearGradient(colors: [OmniTheme.bgCard, OmniTheme.bgCard], startPoint: .leading, endPoint: .trailing))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(canCommit ? OmniTheme.highlight.opacity(0.75) : OmniTheme.borderSubtle, lineWidth: 1.0)
                    )
                    .cyberGlow(color: OmniTheme.highlight, radius: canCommit ? 8 : 0, opacity: canCommit ? 0.35 : 0)
                }
                .buttonStyle(.plain)
                .disabled(!canCommit || vaultStore.isCommitting)
                .opacity(canCommit ? 1.0 : 0.45)
                .pointingHandCursor()
            }

            // Second row: Search-First Preset Tags
            HStack(spacing: 8) {
                Button {
                    showPresetTagPicker.toggle()
                } label: {
                    HStack(spacing: 5) {
                        OmniIcon(.tag, size: 11, color: OmniTheme.highlight)
                        Text("+ Preset Tags")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.55)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.highlight.opacity(0.4), lineWidth: 0.9))
                }
                .buttonStyle(.plain)
                .disabled(vaultStore.batchProgress != nil)
                .opacity(vaultStore.batchProgress != nil ? 0.5 : 1.0)
                .pointingHandCursor()
                .popover(isPresented: $showPresetTagPicker) {
                    CategorizedTagPickerView(
                        vaultStore: vaultStore,
                        title: "PRESET IMPORT TAGS",
                        selectedTags: vaultStore.triagePresetTags,
                        onToggle: { tagName in
                            vaultStore.togglePresetTag(tagName)
                        },
                        onCreateCustomTag: { name, category in
                            vaultStore.createTag(name: name, category: category)
                            vaultStore.togglePresetTag(name)
                        }
                    )
                }

                if vaultStore.triagePresetTags.isEmpty {
                    Text("No preset tags")
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textMuted)
                    Spacer()
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(vaultStore.triagePresetTags.sorted(), id: \.self) { tagName in
                                Button {
                                    vaultStore.togglePresetTag(tagName)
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
                }

                if !vaultStore.triageItems.isEmpty && (vaultStore.triagePresetCharacterId != nil || !vaultStore.triagePresetTags.isEmpty) {
                    Button {
                        vaultStore.applyPresetToAllUndecided()
                    } label: {
                        Text("Apply to Undecided")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(OmniTheme.highlight)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.burgundy.opacity(0.4)))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var canCommit: Bool {
        vaultStore.triageKeepCount > 0 || vaultStore.triageRejectCount > 0
    }

    private var commitButtonLabel: String {
        if vaultStore.triageKeepCount > 0 {
            return "Commit to Vault (\(vaultStore.triageKeepCount))"
        }
        if vaultStore.triageRejectCount > 0 {
            return "Clean Up Rejects (\(vaultStore.triageRejectCount))"
        }
        return "Commit to Vault"
    }

    private var triageCountersStrip: some View {
        HStack(spacing: 8) {
            counterPill(label: "\(vaultStore.triagePendingCount) Open", color: OmniTheme.textSecondary)
            counterPill(label: "\(vaultStore.triageKeepCount) Keep", color: OmniTheme.statusSuccess)
            counterPill(label: "\(vaultStore.triageRejectCount) Reject", color: OmniTheme.highlight)
            if vaultStore.triageDuplicateCount > 0 {
                counterPill(label: "\(vaultStore.triageDuplicateCount) Dup", color: OmniTheme.statusWarning)
            }
        }
    }

    private func counterPill(label: String, color: Color) -> some View {
        Text(label)
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundColor(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(OmniTheme.bgDeep.opacity(0.65)))
            .overlay(Capsule().stroke(color.opacity(0.35), lineWidth: 0.8))
    }

    // MARK: - Empty Drop Zone

    private var emptyDropZone: some View {
        VStack(spacing: 20) {
            Spacer()

            if vaultStore.isImporting && vaultStore.batchProgress?.isOverlayVisible != true {
                VStack(spacing: 14) {
                    ProgressView()
                        .controlSize(.large)
                        .tint(OmniTheme.highlight)
                    Text(vaultStore.importStatusText)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(OmniTheme.textPrimary)
                }
            } else {
                VStack(spacing: 18) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(OmniTheme.burgundy.opacity(isDropTargeted ? 0.7 : 0.4))
                            .frame(width: 72, height: 72)
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .stroke(OmniTheme.highlight.opacity(0.55), lineWidth: 1.2)
                            )
                        OmniIcon(.inbox, size: 30, color: OmniTheme.highlight, hasGlow: true)
                    }

                    VStack(spacing: 6) {
                        Text("Drop Images or Folders Here")
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                            .foregroundColor(OmniTheme.textPrimary)

                        Text("Choose optional presets above, review fast with auto-detected tags, and commit keepers cleanly into your Vault.")
                            .font(.system(size: 12.5))
                            .foregroundColor(OmniTheme.textSecondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 460)
                    }

                    Button {
                        vaultStore.openFilePickerForTriage()
                    } label: {
                        HStack(spacing: 8) {
                            OmniIcon(.folder, size: 13, color: .white)
                            Text("Start Import: Choose Images / Folder")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(OmniTheme.redGradient))
                        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(OmniTheme.highlight.opacity(0.7), lineWidth: 1.0))
                        .cyberGlow(color: OmniTheme.highlight, radius: 10, opacity: 0.4)
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()

                    HStack(spacing: 10) {
                        stepChip("1. Auto-Tag & Preset")
                        stepChip("2. Sort [K] Keep / [X] Reject")
                        stepChip("3. Commit to Vault")
                    }
                    .padding(.top, 4)
                }
                .padding(34)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(OmniTheme.bgDeep.opacity(0.45))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(
                            isDropTargeted ? OmniTheme.highlight : OmniTheme.borderSubtle,
                            style: StrokeStyle(lineWidth: isDropTargeted ? 2 : 1.2, dash: [8, 6])
                        )
                )
            }

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func stepChip(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
            .foregroundColor(OmniTheme.textSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(OmniTheme.bgCard.opacity(0.65)))
            .overlay(Capsule().stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
    }

    // MARK: - Filmstrip Speed-Triage

    private var filmstripTriageBody: some View {
        VStack(spacing: 12) {
            if let item = vaultStore.focusedTriageItem {
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(OmniTheme.bgDeep.opacity(0.75))

                    AsyncFullImageView(fileURL: item.sourceURL, maxPixelSize: 1600)
                        .padding(12)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    HStack(spacing: 8) {
                        decisionBadge(item.decision)

                        if item.hasAutoDetections {
                            HStack(spacing: 4) {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 9.5, weight: .bold))
                                Text("AUTO")
                                    .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(OmniTheme.burgundy.opacity(0.85)))
                            .overlay(Capsule().stroke(OmniTheme.highlight.opacity(0.65), lineWidth: 0.8))
                        }

                        if let dup = item.duplicateOfAsset {
                            HStack(spacing: 5) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.system(size: 10))
                                Text("Already in Vault: \(dup.filename)")
                                    .font(.system(size: 10.5, weight: .bold))
                                    .lineLimit(1)
                            }
                            .foregroundColor(.black)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(OmniTheme.statusWarning))
                        }

                        Spacer()
                    }
                    .padding(14)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(borderColor(for: item), lineWidth: 1.5)
                )
                .padding(.horizontal, 16)
                .padding(.top, 12)

                // Control Pill Bar
                HStack(spacing: 12) {
                    Button {
                        vaultStore.stepFocusedTriage(delta: -1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(OmniTheme.textPrimary)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(OmniTheme.bgCard.opacity(0.85)))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()

                    decisionActionButton(
                        title: "[K] Keep",
                        icon: "checkmark.circle.fill",
                        color: OmniTheme.statusSuccess,
                        isSelected: item.decision == .keep
                    ) {
                        vaultStore.markFocusedTriageAndAdvance(.keep)
                    }

                    decisionActionButton(
                        title: "[X] Reject",
                        icon: "xmark.circle.fill",
                        color: OmniTheme.highlight,
                        isSelected: item.decision == .reject
                    ) {
                        vaultStore.markFocusedTriageAndAdvance(.reject)
                    }

                    decisionActionButton(
                        title: "[U] Open",
                        icon: "circle.dashed",
                        color: OmniTheme.textSecondary,
                        isSelected: item.decision == .undecided
                    ) {
                        vaultStore.markFocusedTriageAndAdvance(.undecided)
                    }

                    Button {
                        vaultStore.stepFocusedTriage(delta: 1)
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(OmniTheme.textPrimary)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(OmniTheme.bgCard.opacity(0.85)))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()

                    Spacer()

                    Text("\(item.filename) · \(item.width)×\(item.height) · \(item.fileSizeText)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(OmniTheme.textSecondary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(OmniTheme.bgDeep.opacity(0.55))
                )
                .padding(.horizontal, 16)
            }

            // Bottom Filmstrip
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 8) {
                        ForEach(vaultStore.filteredTriageItems) { item in
                            let isFocused = vaultStore.focusedTriageItem?.id == item.id
                            ComicPageThumbnailView(
                                cacheKey: "triage_\(item.id)",
                                fileURL: item.sourceURL,
                                maxPixelSize: 240,
                                cornerRadius: 8
                            )
                            .frame(width: 52, height: 78)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(
                                        isFocused ? OmniTheme.highlight : borderColor(for: item),
                                        lineWidth: isFocused ? 2.4 : 1.4
                                    )
                            )
                            .overlay(alignment: .topTrailing) {
                                if item.isDuplicate {
                                    Circle()
                                        .fill(OmniTheme.statusWarning)
                                        .frame(width: 9, height: 9)
                                        .padding(4)
                                } else if item.decision == .keep {
                                    Circle()
                                        .fill(OmniTheme.statusSuccess)
                                        .frame(width: 9, height: 9)
                                        .padding(4)
                                } else if item.decision == .reject {
                                    Circle()
                                        .fill(OmniTheme.highlight)
                                        .frame(width: 9, height: 9)
                                        .padding(4)
                                }
                            }
                            .id(item.id)
                            .contentShape(RoundedRectangle(cornerRadius: 8))
                            .onTapGesture {
                                vaultStore.selectTriageItem(item, multiSelect: false)
                            }
                            .pointingHandCursor()
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .frame(height: 92)
                .padding(.bottom, 10)
                .onChange(of: vaultStore.focusedTriageId) { _, nextId in
                    if let nextId {
                        withAnimation(.smooth(duration: 0.15)) {
                            proxy.scrollTo(nextId, anchor: .center)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Grid Batch-Triage

    private var gridTriageBody: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                triageFilterChip("All", key: "all")
                triageFilterChip("Open", key: "undecided")
                triageFilterChip("Keep", key: "keep")
                triageFilterChip("Reject", key: "reject")
                triageFilterChip("Duplicates", key: "duplicate")

                Spacer()

                Button("Select All") {
                    vaultStore.selectedTriageIds = Set(vaultStore.filteredTriageItems.map(\.id))
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(OmniTheme.textSecondary)
                .pointingHandCursor()

                if !vaultStore.selectedTriageIds.isEmpty {
                    Button("Clear Selection (\(vaultStore.selectedTriageIds.count))") {
                        vaultStore.selectedTriageIds.removeAll()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(OmniTheme.highlight)
                    .pointingHandCursor()
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)

            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 155, maximum: 200), spacing: 12)], spacing: 12) {
                    ForEach(vaultStore.filteredTriageItems) { item in
                        triageGridCard(item)
                    }
                }
                .padding(16)
            }
        }
    }

    private func triageGridCard(_ item: TriageItem) -> some View {
        let isSelected = vaultStore.selectedTriageIds.contains(item.id)
        let charName = vaultStore.characterName(for: item.assignedCharacterId)

        return VStack(alignment: .leading, spacing: 6) {
            ComicPageThumbnailView(
                cacheKey: "triage_\(item.id)",
                fileURL: item.sourceURL,
                maxPixelSize: 540,
                cornerRadius: 10
            )
            .overlay {
                VStack {
                    HStack {
                        decisionBadge(item.decision)
                        Spacer()
                        if item.isDuplicate {
                            Text("DUP")
                                .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                                .foregroundColor(.black)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(OmniTheme.statusWarning))
                        }
                    }

                    Spacer()

                    // Quick Keep/Reject corner controls
                    HStack(spacing: 6) {
                        Spacer()
                        Button {
                            vaultStore.setTriageDecision(.keep, for: [item.id])
                        } label: {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 24, height: 24)
                                .background(Circle().fill(OmniTheme.statusSuccess.opacity(0.88)))
                        }
                        .buttonStyle(.plain)

                        Button {
                            vaultStore.setTriageDecision(.reject, for: [item.id])
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 24, height: 24)
                                .background(Circle().fill(OmniTheme.highlight.opacity(0.9)))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(6)
            }

            Text(item.filename)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(OmniTheme.textPrimary)
                .lineLimit(1)

            HStack(spacing: 4) {
                if let charName {
                    Text(charName)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(OmniTheme.highlight)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(OmniTheme.burgundy.opacity(0.55)))
                }
                if !item.assignedTags.isEmpty {
                    Text("\(item.assignedTags.count) Tags")
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                }
                if item.hasAutoDetections {
                    Text("AUTO")
                        .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                        .foregroundColor(.white)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(OmniTheme.burgundy.opacity(0.8)))
                }
                Spacer()
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isSelected ? OmniTheme.burgundy.opacity(0.45) : OmniTheme.bgDeep.opacity(0.55))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(
                    isSelected ? OmniTheme.highlight : borderColor(for: item),
                    lineWidth: isSelected ? 1.8 : 1.0
                )
        )
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onTapGesture(count: 2) {
            vaultStore.selectTriageItem(item, multiSelect: false)
            if let filmstrip = StudioMode.triage.subTabs.first {
                navState.selectSubTab(filmstrip)
            }
        }
        .onTapGesture {
            let flags = NSEvent.modifierFlags
            if flags.contains(.shift), let anchorId = lastGridSelectionId {
                selectRange(from: anchorId, to: item.id)
            } else {
                vaultStore.selectTriageItem(item, multiSelect: flags.contains(.command))
                lastGridSelectionId = item.id
            }
        }
        .pointingHandCursor()
    }

    private func selectRange(from startId: String, to endId: String) {
        let items = vaultStore.filteredTriageItems
        guard let i1 = items.firstIndex(where: { $0.id == startId }),
              let i2 = items.firstIndex(where: { $0.id == endId }) else {
            vaultStore.selectedTriageIds = [endId]
            vaultStore.focusedTriageId = endId
            return
        }
        let low = min(i1, i2)
        let high = max(i1, i2)
        vaultStore.selectedTriageIds = Set(items[low...high].map(\.id))
        vaultStore.focusedTriageId = endId
    }

    // MARK: - Helpers

    private func triageFilterChip(_ title: String, key: String) -> some View {
        let active = vaultStore.triageFilter == key
        return Button {
            vaultStore.triageFilter = key
        } label: {
            Text(title)
                .font(.system(size: 11, weight: active ? .semibold : .medium))
                .foregroundColor(active ? .white : OmniTheme.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(active ? OmniTheme.burgundy.opacity(0.8) : OmniTheme.bgDeep.opacity(0.5)))
                .overlay(Capsule().stroke(active ? OmniTheme.highlight.opacity(0.55) : OmniTheme.borderSubtle, lineWidth: 0.9))
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    private func decisionActionButton(
        title: String,
        icon: String,
        color: Color,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 12))
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
            }
            .foregroundColor(isSelected ? .white : color)
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(isSelected ? color.opacity(0.75) : OmniTheme.bgCard.opacity(0.75))
            )
            .overlay(
                Capsule()
                    .stroke(color.opacity(isSelected ? 0.9 : 0.4), lineWidth: 1.0)
            )
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    private func decisionBadge(_ decision: TriageDecision) -> some View {
        let (text, color): (String, Color) = {
            switch decision {
            case .undecided: return ("OPEN", OmniTheme.textSecondary)
            case .keep: return ("KEEP", OmniTheme.statusSuccess)
            case .reject: return ("REJECT", OmniTheme.highlight)
            }
        }()
        return Text(text)
            .font(.system(size: 9, weight: .heavy, design: .monospaced))
            .foregroundColor(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(color.opacity(decision == .undecided ? 0.45 : 0.85)))
    }

    private func borderColor(for item: TriageItem) -> Color {
        if item.isDuplicate { return OmniTheme.statusWarning.opacity(0.8) }
        switch item.decision {
        case .keep: return OmniTheme.statusSuccess.opacity(0.75)
        case .reject: return OmniTheme.highlight.opacity(0.75)
        case .undecided: return OmniTheme.borderSubtle
        }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        let group = DispatchGroup()
        var droppedURLs: [URL] = []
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
                    droppedURLs.append(resolved)
                    lock.unlock()
                }
            }
        }

        group.notify(queue: .main) {
            if !droppedURLs.isEmpty {
                vaultStore.ingestToTriage(urls: droppedURLs)
            }
        }
        return true
    }
}
