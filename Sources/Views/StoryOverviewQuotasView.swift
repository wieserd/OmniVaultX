import SwiftUI

// MARK: - Story Overview Quotas View (`Story → Overview → Quotas`)

public struct StoryOverviewQuotasView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState

    @State private var showAddQuotaModal: Bool = false
    @State private var editingQuotaItem: StoryQuotaProgressItem? = nil
    @State private var confirmClearAllQuotas: Bool = false

    public init(vaultStore: VaultStore, navState: NavigationState) {
        self.vaultStore = vaultStore
        self.navState = navState
    }

    private func filtered(_ items: [StoryQuotaProgressItem]) -> [StoryQuotaProgressItem] {
        let query = vaultStore.storyQuotaSearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return items.filter { item in
            if vaultStore.storyQuotaMissingOnly && item.isMet {
                return false
            }
            if !query.isEmpty {
                let haystack = [
                    item.titleText,
                    item.quota.tagName ?? "",
                    item.character?.name ?? "",
                    item.character?.species ?? "",
                    item.chapter?.title ?? "",
                    item.quota.note
                ]
                .joined(separator: " ")
                .lowercased()
                if !haystack.contains(query) {
                    return false
                }
            }
            return true
        }
    }

    public var body: some View {
        let report = vaultStore.storyQuotaReport
        let filteredGlobal = (vaultStore.storyQuotaScopeFilter == .byChapter)
            ? []
            : filtered(report.storyWideItems)
        let filteredGroups: [StoryQuotaChapterGroup] = (vaultStore.storyQuotaScopeFilter == .storyWide)
            ? []
            : report.chapterGroups.compactMap { group in
                let sub = filtered(group.items)
                guard !sub.isEmpty else { return nil }
                return StoryQuotaChapterGroup(
                    chapter: group.chapter,
                    chapterNumber: group.chapterNumber,
                    items: sub
                )
            }

        VStack(spacing: 0) {
            summaryBanner(report: report)
            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
            filterToolbar(report: report)
            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            if report.isEmpty {
                emptyQuotasState
            } else if filteredGlobal.isEmpty && filteredGroups.isEmpty {
                noMatchesState
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if !filteredGlobal.isEmpty {
                            storyWideSection(items: filteredGlobal)
                        }

                        ForEach(filteredGroups) { group in
                            chapterSection(group: group)
                        }
                    }
                    .padding(16)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $showAddQuotaModal) {
            StoryQuotaEditorModalView(vaultStore: vaultStore, existingQuota: nil)
        }
        .sheet(item: $editingQuotaItem) { item in
            StoryQuotaEditorModalView(vaultStore: vaultStore, existingQuota: item.quota)
        }
        .alert("Clear All Story Quotas?", isPresented: $confirmClearAllQuotas) {
            Button("Clear All Quotas", role: .destructive) {
                vaultStore.clearStoryQuotas()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes all Story-Wide and Chapter quota rules from the active project. Character Quotas and Story chapters/images are unaffected.")
        }
    }

    // MARK: - Top Banner

    private func summaryBanner(report: StoryQuotaReport) -> some View {
        let ratio = min(1.0, max(0.0, report.overallPercent / 100.0))
        let pctInt = Int(report.overallPercent.rounded())
        let accent: Color = report.isEmpty
            ? OmniTheme.textMuted
            : (report.missingQuotas == 0 ? OmniTheme.statusSuccess : OmniTheme.highlight)

        return HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text("STORY QUOTAS")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.3)
                        .foregroundColor(OmniTheme.textPrimary)

                    HStack(spacing: 4) {
                        Circle().fill(OmniTheme.statusSuccess).frame(width: 6, height: 6)
                        Text("STORY-PLACED PAGES ONLY")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.statusSuccess)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(OmniTheme.statusSuccess.opacity(0.14)))
                    .overlay(Capsule().stroke(OmniTheme.statusSuccess.opacity(0.45), lineWidth: 0.8))
                }

                Text("Counts only pages placed in Story chapters & beats (\(report.placedPageCount) placed page(s)). Unplaced Vault assets count as 0.")
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textSecondary)
            }

            Spacer()

            if !report.isEmpty {
                VStack(alignment: .trailing, spacing: 5) {
                    HStack(spacing: 12) {
                        Text("Rules Met: \(report.metQuotas)/\(report.totalQuotas)")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(accent)
                        Text("Hits: \(report.totalFulfilledCappedHits)/\(report.totalRequiredHits) (\(pctInt)%)")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundColor(OmniTheme.textPrimary)
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(OmniTheme.bgDeep.opacity(0.85))
                            Capsule()
                                .fill(accent)
                                .frame(width: max(ratio > 0 ? 4 : 0, geo.size.width * CGFloat(ratio)))
                        }
                    }
                    .frame(width: 240, height: 6)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(OmniTheme.bgDeep.opacity(0.45))
    }

    // MARK: - Filter Toolbar

    private func filterToolbar(report: StoryQuotaReport) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 2) {
                ForEach(StoryQuotaScopeFilter.allCases) { scope in
                    let active = vaultStore.storyQuotaScopeFilter == scope
                    Button {
                        vaultStore.storyQuotaScopeFilter = scope
                    } label: {
                        Text(scope.label)
                            .font(.system(size: 10.5, weight: active ? .bold : .medium))
                            .foregroundColor(active ? .white : OmniTheme.textSecondary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 6).fill(active ? OmniTheme.burgundy.opacity(0.85) : Color.clear))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }
            .padding(2)
            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.75)))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))

            Button {
                vaultStore.storyQuotaMissingOnly.toggle()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: vaultStore.storyQuotaMissingOnly ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                        .font(.system(size: 10.5))
                    Text("Missing Only")
                        .font(.system(size: 10.5, weight: vaultStore.storyQuotaMissingOnly ? .bold : .semibold))
                }
                .foregroundColor(vaultStore.storyQuotaMissingOnly ? .white : OmniTheme.textSecondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 7).fill(vaultStore.storyQuotaMissingOnly ? OmniTheme.highlight.opacity(0.85) : OmniTheme.bgDeep.opacity(0.65)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()

            HStack(spacing: 6) {
                OmniIcon(.search, size: 11, color: OmniTheme.textMuted)
                TextField("Filter by tag, character, chapter…", text: $vaultStore.storyQuotaSearchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textPrimary)
                if !vaultStore.storyQuotaSearchText.isEmpty {
                    Button {
                        vaultStore.storyQuotaSearchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundColor(OmniTheme.textMuted)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .frame(maxWidth: 260)
            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.7)))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))

            Spacer()

            if !report.isEmpty {
                Button {
                    confirmClearAllQuotas = true
                } label: {
                    Text("Clear All")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(OmniTheme.textSecondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }

            Button {
                showAddQuotaModal = true
            } label: {
                HStack(spacing: 5) {
                    OmniIcon(.plus, size: 10.5, color: .white)
                    Text("Add Story Quota")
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
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(OmniTheme.bgDeep.opacity(0.28))
    }

    // MARK: - Sections

    private func storyWideSection(items: [StoryQuotaProgressItem]) -> some View {
        let met = items.filter(\.isMet).count
        let missingHits = items.reduce(0) { $0 + $1.remainingCount }

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                OmniIcon(.storyboard, size: 12, color: OmniTheme.highlight)
                Text("STORY-WIDE QUOTAS (\(met)/\(items.count) MET)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(OmniTheme.textPrimary)
                Spacer()
                if missingHits > 0 {
                    Text("Need +\(missingHits) page(s)")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.statusWarning)
                } else {
                    Text("Complete ✓")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.statusSuccess)
                }
            }

            VStack(spacing: 6) {
                ForEach(items) { item in
                    quotaRowView(item)
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 13).fill(OmniTheme.bgDeep.opacity(0.48)))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }

    private func chapterSection(group: StoryQuotaChapterGroup) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle()
                    .fill(Color(hex: group.chapter.colorHex))
                    .frame(width: 8, height: 8)
                Text(String(format: "CHAPTER %02d · %@", group.chapterNumber, group.chapter.title.uppercased()))
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.1)
                    .foregroundColor(OmniTheme.textPrimary)
                Spacer()
                Text("\(group.metCount)/\(group.totalCount) met")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(group.missingCount == 0 ? OmniTheme.statusSuccess : OmniTheme.textSecondary)
                if group.missingCount > 0 {
                    Text("Need +\(group.missingCount)")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.statusWarning)
                }
            }

            VStack(spacing: 6) {
                ForEach(group.items) { item in
                    quotaRowView(item)
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 13).fill(OmniTheme.bgDeep.opacity(0.48)))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }

    private func quotaRowView(_ item: StoryQuotaProgressItem) -> some View {
        let isSelected = vaultStore.selectedStoryQuotaId == item.id
        let ratio = min(1.0, max(0.0, item.fulfillmentPercent / 100.0))
        let statusColor: Color = item.isMet
            ? OmniTheme.statusSuccess
            : (item.placedCount > 0 ? OmniTheme.statusWarning : OmniTheme.highlight)

        let kindTint: Color = {
            switch item.ruleKind {
            case .tagOnly: return Color(hex: "#789BC8")
            case .characterOnly: return OmniTheme.statusSuccess
            case .characterAndTag: return OmniTheme.highlight
            }
        }()

        return HStack(spacing: 12) {
            // Left: Rule Type & Title
            HStack(spacing: 8) {
                Text(item.ruleKind.badgeLabel)
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundColor(kindTint)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(kindTint.opacity(0.16)))
                    .overlay(Capsule().stroke(kindTint.opacity(0.45), lineWidth: 0.8))

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(item.titleText)
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(OmniTheme.textPrimary)
                            .lineLimit(1)

                        if item.quota.leadOnly {
                            Text("LEAD ONLY")
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.statusWarning)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(OmniTheme.statusWarning.opacity(0.16)))
                        }

                        if let catId = item.tagCategoryId,
                           let cat = TagTaxonomy.category(forCategoryId: catId) {
                            Text(cat.displayName)
                                .font(.system(size: 9.5))
                                .foregroundColor(OmniTheme.textMuted)
                        }
                    }

                    if !item.quota.note.isEmpty {
                        Text(item.quota.note)
                            .font(.system(size: 10.5))
                            .foregroundColor(OmniTheme.textMuted)
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Vault candidate helper chip (purely informational; never counted toward placed!)
            if !item.isMet && !item.unusedVaultCandidateIds.isEmpty {
                Button {
                    vaultStore.openVaultForStoryQuota(item, navState: navState)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 9.5))
                        Text("+\(item.unusedVaultCandidateIds.count) in Vault")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    }
                    .foregroundColor(Color(hex: "#789BC8"))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color(hex: "#789BC8").opacity(0.14)))
                    .overlay(Capsule().stroke(Color(hex: "#789BC8").opacity(0.45), lineWidth: 0.8))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help("Open unplaced Vault candidates matching this quota")
            }

            // Progress Bar + Count
            HStack(spacing: 8) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(OmniTheme.bgDeep.opacity(0.85))
                        Capsule()
                            .fill(statusColor)
                            .frame(width: max(ratio > 0 ? 4 : 0, geo.size.width * CGFloat(ratio)))
                    }
                }
                .frame(width: 96, height: 6)

                Text("\(item.placedCount)/\(item.requiredCount)")
                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                    .foregroundColor(statusColor)
                    .frame(width: 54, alignment: .trailing)

                Text(item.isMet ? "MET ✓" : "-\(item.remainingCount)")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(statusColor)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .frame(minWidth: 52)
                    .background(Capsule().fill(statusColor.opacity(0.15)))
            }

            // Edit / Delete
            HStack(spacing: 5) {
                Button {
                    editingQuotaItem = item
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(OmniTheme.textSecondary)
                        .frame(width: 24, height: 24)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.65)))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help("Edit target count or note")

                Button {
                    vaultStore.deleteStoryQuota(id: item.quota.id)
                } label: {
                    OmniIcon(.trash, size: 11, color: OmniTheme.textMuted)
                        .frame(width: 24, height: 24)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.65)))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help("Delete this Story Quota")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 9)
                .fill(isSelected ? OmniTheme.burgundy.opacity(0.32) : OmniTheme.bgCard.opacity(0.45))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9)
                .stroke(isSelected ? OmniTheme.highlight.opacity(0.8) : OmniTheme.borderSubtle.opacity(0.75), lineWidth: isSelected ? 1.2 : 0.8)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            vaultStore.selectedStoryQuotaId = item.id
        }
    }

    // MARK: - Empty States

    private var emptyQuotasState: some View {
        VStack(spacing: 14) {
            Spacer()
            OmniIcon(.checklist, size: 32, color: OmniTheme.highlight, hasGlow: true)
            Text("No Story Quotas Defined Yet")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(OmniTheme.textPrimary)
            Text("Import or apply a Story Template with required cast & quotas, or add custom Story-Wide / Chapter quotas manually. Only pages placed inside the Story count toward Story Quotas.")
                .font(.system(size: 12))
                .foregroundColor(OmniTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 460)

            HStack(spacing: 10) {
                Button {
                    showAddQuotaModal = true
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.plus, size: 11, color: .white)
                        Text("Add Story Quota")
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
                    Text("Browse Templates")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgDeep.opacity(0.65)))
                        .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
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
        VStack(spacing: 10) {
            Spacer()
            OmniIcon(.search, size: 26, color: OmniTheme.textMuted)
            Text("No Story Quotas Match Filter")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(OmniTheme.textPrimary)
            Button("Reset Filter") {
                vaultStore.storyQuotaScopeFilter = .all
                vaultStore.storyQuotaMissingOnly = false
                vaultStore.storyQuotaSearchText = ""
            }
            .buttonStyle(.plain)
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundColor(OmniTheme.highlight)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.6)))
            .pointingHandCursor()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Add / Edit Story Quota Modal

public struct StoryQuotaEditorModalView: View {
    @ObservedObject var vaultStore: VaultStore
    @Environment(\.dismiss) private var dismiss

    let existingQuota: StoryQuota?

    @State private var selectedChapterId: String?
    @State private var selectedCharacterId: String?
    @State private var leadOnly: Bool
    @State private var selectedTagName: String?
    @State private var tagSearchQuery: String = ""
    @State private var activeCategoryId: String
    @State private var requiredCount: Int
    @State private var noteText: String

    public init(vaultStore: VaultStore, existingQuota: StoryQuota? = nil) {
        self.vaultStore = vaultStore
        self.existingQuota = existingQuota
        _selectedChapterId = State(initialValue: existingQuota?.chapterId)
        _selectedCharacterId = State(initialValue: existingQuota?.characterId)
        _leadOnly = State(initialValue: existingQuota?.leadOnly ?? false)
        _selectedTagName = State(initialValue: existingQuota?.tagName)
        let initCat = existingQuota?.tagName.flatMap { TagTaxonomy.category(forTagName: $0)?.id } ?? "format"
        _activeCategoryId = State(initialValue: initCat)
        _requiredCount = State(initialValue: existingQuota?.requiredCount ?? 1)
        _noteText = State(initialValue: existingQuota?.note ?? "")
    }

    private var isEditing: Bool { existingQuota != nil }

    private var canSave: Bool {
        let hasTag = !(selectedTagName ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return (selectedCharacterId != nil || hasTag) && requiredCount >= 1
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

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                OmniIcon(.checklist, size: 14, color: OmniTheme.highlight, hasGlow: true)
                Text(isEditing ? "EDIT STORY QUOTA" : "ADD STORY QUOTA")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textPrimary)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(OmniTheme.textMuted)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(OmniTheme.bgCard.opacity(0.6)))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Scope & Character selectors
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("SCOPE")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                            Picker("", selection: $selectedChapterId) {
                                Text("Whole Story (All Chapters)").tag(Optional<String>.none)
                                ForEach(Array(vaultStore.storyChapters.enumerated()), id: \.element.id) { idx, ch in
                                    Text(String(format: "Ch %02d · %@", idx + 1, ch.title)).tag(Optional(ch.id))
                                }
                            }
                            .labelsHidden()
                            .disabled(isEditing)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("CHARACTER (OPTIONAL)")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                            Picker("", selection: $selectedCharacterId) {
                                Text("Any Character / Tag Only").tag(Optional<String>.none)
                                ForEach(vaultStore.characters) { ch in
                                    Text(ch.name).tag(Optional(ch.id))
                                }
                            }
                            .labelsHidden()
                            .disabled(isEditing)
                        }
                    }

                    if selectedCharacterId != nil {
                        Toggle(isOn: $leadOnly) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Lead / Primary Character Only")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                Text("When enabled, Co-Star / secondary background appearances do not count toward this quota.")
                                    .font(.system(size: 10))
                                    .foregroundColor(OmniTheme.textMuted)
                            }
                        }
                        .toggleStyle(.switch)
                    }

                    // Tag Picker (when creating, or read-only badge when editing)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("TAG / PAGE FORMAT (OPTIONAL IF CHARACTER SET)")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                            Spacer()
                            if let selectedTagName, !isEditing {
                                Button {
                                    self.selectedTagName = nil
                                } label: {
                                    HStack(spacing: 4) {
                                        Text("Selected: \(selectedTagName)")
                                            .font(.system(size: 10, weight: .bold))
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.system(size: 10))
                                    }
                                    .foregroundColor(OmniTheme.highlight)
                                }
                                .buttonStyle(.plain)
                                .pointingHandCursor()
                            } else if let selectedTagName {
                                Text("Tag: \(selectedTagName)")
                                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(OmniTheme.textPrimary)
                            } else {
                                Text("None selected (Character page count only)")
                                    .font(.system(size: 10))
                                    .foregroundColor(OmniTheme.textMuted)
                            }
                        }

                        if !isEditing {
                            TextField("Search taxonomy or custom tags…", text: $tagSearchQuery)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5))
                                .foregroundColor(OmniTheme.textPrimary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.65)))
                                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                            HStack(spacing: 0) {
                                ScrollView {
                                    VStack(spacing: 2) {
                                        ForEach(categoryGroups) { grp in
                                            let active = activeCategoryId == grp.category.id
                                            Button {
                                                activeCategoryId = grp.category.id
                                            } label: {
                                                HStack {
                                                    Text(grp.category.displayName)
                                                        .font(.system(size: 10.5, weight: active ? .bold : .medium))
                                                        .lineLimit(1)
                                                    Spacer()
                                                    Text("\(grp.tags.count)")
                                                        .font(.system(size: 9, design: .monospaced))
                                                        .foregroundColor(OmniTheme.textMuted)
                                                }
                                                .foregroundColor(active ? .white : OmniTheme.textSecondary)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 5)
                                                .background(RoundedRectangle(cornerRadius: 6).fill(active ? OmniTheme.burgundy.opacity(0.85) : Color.clear))
                                            }
                                            .buttonStyle(.plain)
                                            .pointingHandCursor()
                                        }
                                    }
                                    .padding(6)
                                }
                                .frame(width: 190)

                                Rectangle().fill(OmniTheme.borderSubtle).frame(width: 1)

                                ScrollView {
                                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 6)], spacing: 6) {
                                        ForEach(activeCategoryTags) { tag in
                                            let picked = selectedTagName?.caseInsensitiveCompare(tag.name) == .orderedSame
                                            Button {
                                                selectedTagName = picked ? nil : tag.name
                                            } label: {
                                                Text(tag.name)
                                                    .font(.system(size: 10.5, weight: picked ? .bold : .medium))
                                                    .foregroundColor(picked ? .white : OmniTheme.textPrimary)
                                                    .lineLimit(1)
                                                    .frame(maxWidth: .infinity)
                                                    .padding(.horizontal, 8)
                                                    .padding(.vertical, 6)
                                                    .background(RoundedRectangle(cornerRadius: 6).fill(picked ? OmniTheme.redGradient : LinearGradient(colors: [OmniTheme.bgCard.opacity(0.65)], startPoint: .top, endPoint: .bottom)))
                                                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(picked ? OmniTheme.highlight : OmniTheme.borderSubtle, lineWidth: 0.8))
                                            }
                                            .buttonStyle(.plain)
                                            .pointingHandCursor()
                                        }
                                    }
                                    .padding(8)
                                }
                            }
                            .frame(height: 185)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.35)))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                        }
                    }

                    // Required Pages Counter & Note
                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("REQUIRED PLACED PAGES")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                            HStack(spacing: 6) {
                                quickStepButton("-10") { requiredCount = max(1, requiredCount - 10) }
                                quickStepButton("-1") { requiredCount = max(1, requiredCount - 1) }
                                Text("\(requiredCount)")
                                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .frame(width: 44, alignment: .center)
                                quickStepButton("+1") { requiredCount = min(500, requiredCount + 1) }
                                quickStepButton("+5") { requiredCount = min(500, requiredCount + 5) }
                                quickStepButton("+10") { requiredCount = min(500, requiredCount + 10) }
                            }
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("NOTE (OPTIONAL)")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                            TextField("Dramaturgy note or reminder…", text: $noteText)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5))
                                .foregroundColor(OmniTheme.textPrimary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.65)))
                                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                        }
                    }
                }
                .padding(18)
            }

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            HStack {
                Button("Cancel") {
                    dismiss()
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(OmniTheme.textSecondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.6)))
                .pointingHandCursor()

                Spacer()

                Button {
                    if let existing = existingQuota {
                        vaultStore.updateStoryQuota(
                            id: existing.id,
                            requiredCount: requiredCount,
                            leadOnly: leadOnly,
                            note: noteText
                        )
                    } else {
                        vaultStore.upsertStoryQuota(
                            chapterId: selectedChapterId,
                            characterId: selectedCharacterId,
                            tagName: selectedTagName,
                            requiredCount: requiredCount,
                            leadOnly: leadOnly,
                            note: noteText
                        )
                    }
                    dismiss()
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.check, size: 11, color: .white)
                        Text(isEditing ? "Save Changes" : "Save Story Quota")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(canSave ? AnyShapeStyle(OmniTheme.redGradient) : AnyShapeStyle(OmniTheme.bgCard.opacity(0.5))))
                }
                .buttonStyle(.plain)
                .disabled(!canSave)
                .opacity(canSave ? 1.0 : 0.45)
                .pointingHandCursor()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .frame(width: 680, height: 540)
        .background(OmniTheme.bgDeep)
    }

    private func quickStepButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.75)))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }
}
