import SwiftUI

public struct DefineCharacterQuotasModalView: View {
    @ObservedObject var vaultStore: VaultStore
    @Environment(\.dismiss) private var dismiss

    @State private var selectedCharacterIds: Set<String>
    @State private var activeCategoryId: String
    @State private var tagSearchQuery: String = ""
    @State private var batchFillCount: Int = 10
    @State private var pendingOverrides: [String: Int] = [:] // lowercased tag -> target (0 removes)

    private var quotaStep: Int {
        vaultStore.characterQuotaStepIncrement
    }

    public init(
        vaultStore: VaultStore,
        initialCharacterId: String? = nil,
        initialCategoryId: String = "pose"
    ) {
        self.vaultStore = vaultStore
        let seedCharId = initialCharacterId
            ?? vaultStore.selectedCharacterId
            ?? vaultStore.characters.first?.id
        _selectedCharacterIds = State(initialValue: seedCharId.map { [$0] } ?? [])
        _activeCategoryId = State(initialValue: initialCategoryId)
        _batchFillCount = State(initialValue: vaultStore.characterQuotaStepIncrement)
    }

    private var categoryGroups: [VaultStore.TagGroup] {
        vaultStore.groupedTags(matching: tagSearchQuery)
    }

    private var activeCategoryTags: [VaultTag] {
        if let match = vaultStore.groupedTags(matching: "").first(where: { $0.category.id == activeCategoryId }) {
            let trimmed = tagSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if trimmed.isEmpty { return match.tags }
            return match.tags.filter { $0.name.lowercased().contains(trimmed) }
        }
        return []
    }

    private var activeCategoryDefinition: TagCategoryDefinition? {
        TagTaxonomy.category(forCategoryId: activeCategoryId)
    }

    private var existingVaultCountsForSingleSelection: [String: Int] {
        guard selectedCharacterIds.count == 1, let cid = selectedCharacterIds.first else { return [:] }
        var counts: [String: Int] = [:]
        for asset in vaultStore.assets where asset.containsCharacter(cid) {
            var seen: Set<String> = []
            for raw in asset.tags {
                let lower = raw.lowercased()
                if seen.insert(lower).inserted {
                    counts[lower, default: 0] += 1
                }
            }
        }
        return counts
    }

    private var storedQuotasByCharAndTag: [String: Int] {
        var map: [String: Int] = [:]
        for q in vaultStore.characterTagQuotas where q.requiredCount > 0 {
            map["\(q.characterId)::\(q.tagName.lowercased())"] = q.requiredCount
        }
        return map
    }

    public var body: some View {
        VStack(spacing: 0) {
            modalHeader
            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
            characterSelectorBar
            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            HStack(spacing: 0) {
                categorySidebar
                Rectangle().fill(OmniTheme.borderSubtle).frame(width: 1)
                tagEditorPane
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
            modalFooter
        }
        .frame(width: 840, height: 600)
        .background(OmniTheme.bgDeep)
    }

    // MARK: - Header & Character Multi-Selector

    private var modalHeader: some View {
        HStack(spacing: 10) {
            OmniIcon(.checklist, size: 15, color: OmniTheme.highlight, hasGlow: true)
            VStack(alignment: .leading, spacing: 2) {
                Text("DEFINE CHARACTER TAG QUOTAS")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textPrimary)
                Text("Select one or multiple characters, pick tags across categories, and set required render counts (0 removes a quota).")
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textSecondary)
            }
            Spacer()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(OmniTheme.textMuted)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(OmniTheme.bgCard.opacity(0.6)))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var characterSelectorBar: some View {
        let copySources = vaultStore.characters.filter { src in
            vaultStore.characterTagQuotas.contains { $0.characterId == src.id && $0.requiredCount > 0 }
        }

        return HStack(spacing: 10) {
            Text("CHARACTERS:")
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Button {
                        let allIds = Set(vaultStore.characters.map(\.id))
                        if selectedCharacterIds == allIds {
                            if let first = vaultStore.characters.first?.id {
                                selectedCharacterIds = [first]
                            }
                        } else {
                            selectedCharacterIds = allIds
                        }
                    } label: {
                        let allSelected = !vaultStore.characters.isEmpty && selectedCharacterIds.count == vaultStore.characters.count
                        Text("All Cast (\(vaultStore.characters.count))")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(allSelected ? .white : OmniTheme.textSecondary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(allSelected ? OmniTheme.burgundy.opacity(0.85) : OmniTheme.bgCard.opacity(0.5)))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(allSelected ? OmniTheme.highlight : OmniTheme.borderSubtle, lineWidth: 0.9))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()

                    ForEach(vaultStore.characters) { char in
                        let selected = selectedCharacterIds.contains(char.id)
                        let activeRuleCount = vaultStore.characterTagQuotas.filter { $0.characterId == char.id && $0.requiredCount > 0 }.count

                        Button {
                            if selected {
                                if selectedCharacterIds.count > 1 {
                                    selectedCharacterIds.remove(char.id)
                                }
                            } else {
                                selectedCharacterIds.insert(char.id)
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Text(char.name)
                                    .font(.system(size: 11, weight: selected ? .bold : .medium))
                                if activeRuleCount > 0 {
                                    Text("\(activeRuleCount)")
                                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                                        .foregroundColor(selected ? .black : OmniTheme.highlight)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(Capsule().fill(selected ? OmniTheme.statusWarning : OmniTheme.bgDeep))
                                }
                            }
                            .foregroundColor(selected ? .white : OmniTheme.textSecondary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(selected ? OmniTheme.burgundy.opacity(0.8) : OmniTheme.bgCard.opacity(0.45)))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(selected ? OmniTheme.highlight : OmniTheme.borderSubtle, lineWidth: 0.9))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }
            }

            if !copySources.isEmpty && !selectedCharacterIds.isEmpty {
                Menu {
                    ForEach(copySources) { source in
                        Menu("From \(source.name)") {
                            Button("Merge into Selected") {
                                stageCopyFrom(sourceCharacter: source, replaceExisting: false)
                            }
                            Button("Replace Selected Quotas", role: .destructive) {
                                stageCopyFrom(sourceCharacter: source, replaceExisting: true)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        OmniIcon(.copy, size: 10.5, color: OmniTheme.highlight)
                        Text("Copy Quotas…")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.65)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .pointingHandCursor()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(OmniTheme.bgCard.opacity(0.25))
    }

    // MARK: - Left Category Sidebar

    private var categorySidebar: some View {
        let allGroups = vaultStore.groupedTags(matching: "")
        return ScrollView {
            LazyVStack(spacing: 4) {
                ForEach(allGroups) { group in
                    let isSelected = activeCategoryId == group.category.id
                    let activeInCat = countActiveTags(in: group.tags)

                    Button {
                        activeCategoryId = group.category.id
                    } label: {
                        HStack(spacing: 6) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(group.category.displayName)
                                    .font(.system(size: 11.5, weight: isSelected ? .bold : .medium))
                                    .foregroundColor(isSelected ? .white : OmniTheme.textPrimary)
                                    .lineLimit(1)
                                Text(group.category.isSingleSelect ? "Single-Select (1/img)" : "Multi-Select")
                                    .font(.system(size: 9))
                                    .foregroundColor(isSelected ? OmniTheme.highlight : OmniTheme.textMuted)
                            }
                            Spacer()
                            if activeInCat > 0 {
                                Text("\(activeInCat)")
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(.black)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(OmniTheme.statusSuccess))
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8).fill(isSelected ? OmniTheme.burgundy.opacity(0.75) : OmniTheme.bgCard.opacity(0.35)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(isSelected ? OmniTheme.highlight.opacity(0.6) : Color.clear, lineWidth: 0.9))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }
            .padding(10)
        }
        .frame(width: 225)
    }

    // MARK: - Right Tag Quota Editor Pane

    private var tagEditorPane: some View {
        let tags = activeCategoryTags
        let existingCounts = existingVaultCountsForSingleSelection
        let storedMap = storedQuotasByCharAndTag

        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.highlight)
                    TextField("Filter \(activeCategoryDefinition?.displayName ?? "category") tags…", text: $tagSearchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textPrimary)
                    if !tagSearchQuery.isEmpty {
                        Button {
                            tagSearchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundColor(OmniTheme.textMuted)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.6)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                HStack(spacing: 5) {
                    Text("All:")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(OmniTheme.textSecondary)
                    Stepper("\(batchFillCount)", value: $batchFillCount, in: quotaStep...500, step: quotaStep)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .fixedSize()
                }

                Button {
                    for tag in tags {
                        pendingOverrides[tag.name.lowercased()] = batchFillCount
                    }
                } label: {
                    Text("Set All (\(tags.count))")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.burgundy.opacity(0.85)))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.highlight.opacity(0.5), lineWidth: 0.8))
                }
                .buttonStyle(.plain)
                .disabled(tags.isEmpty)
                .pointingHandCursor()

                Button {
                    for tag in tags {
                        pendingOverrides[tag.name.lowercased()] = 0
                    }
                } label: {
                    Text("Clear")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(OmniTheme.statusWarning)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.statusWarning.opacity(0.12)))
                }
                .buttonStyle(.plain)
                .disabled(tags.isEmpty)
                .pointingHandCursor()
            }
            .padding(12)
            .background(OmniTheme.bgCard.opacity(0.22))

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            if tags.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Text("No tags match '\(tagSearchQuery)' in this category.")
                        .font(.system(size: 12))
                        .foregroundColor(OmniTheme.textMuted)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(tags) { tag in
                            let lower = tag.name.lowercased()
                            let state = displayState(for: lower, storedMap: storedMap)
                            let currentVal = state.uniformCount ?? 0
                            let hasQuota = state.isMixed || currentVal > 0
                            let existingInVault = existingCounts[lower]

                            HStack(spacing: 10) {
                                Text("#\(tag.name)")
                                    .font(.system(size: 12, weight: hasQuota ? .bold : .medium))
                                    .foregroundColor(hasQuota ? OmniTheme.textPrimary : OmniTheme.textSecondary)
                                    .lineLimit(1)

                                if let existingInVault, selectedCharacterIds.count == 1 {
                                    Text("\(existingInVault) in Vault")
                                        .font(.system(size: 9.5, design: .monospaced))
                                        .foregroundColor(existingInVault > 0 ? OmniTheme.statusSuccess : OmniTheme.textMuted)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(OmniTheme.bgDeep.opacity(0.65)))
                                }

                                Spacer()

                                if state.isMixed {
                                    Text("MIXED")
                                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                        .foregroundColor(.black)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(OmniTheme.statusWarning))
                                }

                                HStack(spacing: 6) {
                                    Button {
                                        let next = state.isMixed ? 0 : max(0, currentVal - quotaStep)
                                        pendingOverrides[lower] = next
                                    } label: {
                                        Image(systemName: "minus")
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundColor(OmniTheme.textPrimary)
                                            .frame(width: 24, height: 22)
                                            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard))
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(!state.isMixed && currentVal == 0)
                                    .pointingHandCursor()

                                    Text(state.isMixed ? "—" : "\(currentVal)")
                                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                                        .foregroundColor(currentVal > 0 ? OmniTheme.highlight : OmniTheme.textMuted)
                                        .frame(width: 38, alignment: .center)

                                    Button {
                                        let next = state.isMixed ? quotaStep : min(500, currentVal + quotaStep)
                                        pendingOverrides[lower] = next
                                    } label: {
                                        Image(systemName: "plus")
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundColor(.white)
                                            .frame(width: 24, height: 22)
                                            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.burgundy.opacity(0.85)))
                                    }
                                    .buttonStyle(.plain)
                                    .pointingHandCursor()
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 8).fill(hasQuota ? OmniTheme.burgundy.opacity(0.22) : OmniTheme.bgCard.opacity(0.35)))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(hasQuota ? OmniTheme.highlight.opacity(0.42) : OmniTheme.borderSubtle.opacity(0.75), lineWidth: 0.8))
                        }
                    }
                    .padding(12)
                }
            }
        }
    }

    // MARK: - Footer

    private var modalFooter: some View {
        HStack(spacing: 12) {
            if pendingOverrides.isEmpty {
                Text("Adjust any tag target (+ / - / Set All) to configure quotas for \(selectedCharacterIds.count) selected character(s).")
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textMuted)
            } else {
                Text("\(pendingOverrides.count) pending change(s) will be applied to \(selectedCharacterIds.count) character(s).")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(OmniTheme.highlight)
            }

            Spacer()

            Button("Cancel") {
                dismiss()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundColor(OmniTheme.textSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.55)))
            .pointingHandCursor()

            Button {
                saveAndClose()
            } label: {
                Text("Save Quotas")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
            }
            .buttonStyle(.plain)
            .disabled(pendingOverrides.isEmpty || selectedCharacterIds.isEmpty)
            .pointingHandCursor()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: - Helpers

    private func displayState(for tagLower: String, storedMap: [String: Int]) -> (uniformCount: Int?, isMixed: Bool) {
        if let overridden = pendingOverrides[tagLower] {
            return (overridden, false)
        }
        guard !selectedCharacterIds.isEmpty else { return (0, false) }
        var seenValues: Set<Int> = []
        for cid in selectedCharacterIds {
            seenValues.insert(storedMap["\(cid)::\(tagLower)"] ?? 0)
        }
        if seenValues.count == 1, let only = seenValues.first {
            return (only, false)
        }
        return (nil, true)
    }

    private func countActiveTags(in categoryTags: [VaultTag]) -> Int {
        let storedMap = storedQuotasByCharAndTag
        var count = 0
        for tag in categoryTags {
            let state = displayState(for: tag.name.lowercased(), storedMap: storedMap)
            if state.isMixed || (state.uniformCount ?? 0) > 0 {
                count += 1
            }
        }
        return count
    }

    private func stageCopyFrom(sourceCharacter: VaultCharacter, replaceExisting: Bool) {
        let sourceQuotas = vaultStore.characterTagQuotas.filter {
            $0.characterId == sourceCharacter.id && $0.requiredCount > 0
        }
        if replaceExisting {
            for q in vaultStore.characterTagQuotas where selectedCharacterIds.contains(q.characterId) {
                pendingOverrides[q.tagName.lowercased()] = 0
            }
        }
        for q in sourceQuotas {
            pendingOverrides[q.tagName.lowercased()] = q.requiredCount
        }
        vaultStore.showToast("Staged \(sourceQuotas.count) quota(s) from '\(sourceCharacter.name)' — click Save Quotas.")
    }

    private func saveAndClose() {
        let canonicalNameByLower: [String: String] = Dictionary(
            vaultStore.tags.map { ($0.name.lowercased(), $0.name) },
            uniquingKeysWith: { first, _ in first }
        )
        let updates = pendingOverrides.map { lower, count in
            (tagName: canonicalNameByLower[lower] ?? lower, requiredCount: count)
        }
        vaultStore.batchSetCharacterTagQuotas(
            characterIds: Array(selectedCharacterIds),
            tagCounts: updates
        )
        dismiss()
    }
}
