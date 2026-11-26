import SwiftUI

public struct CategorizedTagPickerView: View {
    @ObservedObject var vaultStore: VaultStore
    let title: String
    let selectedTags: Set<String>
    let onToggle: (String) -> Void
    let onCreateCustomTag: ((String, String) -> Void)?

    @State private var searchQuery: String = ""
    @State private var expandedCategoryIds: Set<String> = []
    @State private var newTagName: String = ""
    @State private var newTagCategory: String = "custom"
    @FocusState private var isSearchFocused: Bool

    public init(
        vaultStore: VaultStore,
        title: String = "SELECT TAGS",
        selectedTags: Set<String>,
        onToggle: @escaping (String) -> Void,
        onCreateCustomTag: ((String, String) -> Void)? = nil
    ) {
        self.vaultStore = vaultStore
        self.title = title
        self.selectedTags = selectedTags
        self.onToggle = onToggle
        self.onCreateCustomTag = onCreateCustomTag
    }

    private var isSearching: Bool {
        !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var groups: [VaultStore.TagGroup] {
        vaultStore.groupedTags(matching: searchQuery)
    }

    private var totalShownTags: Int {
        groups.reduce(0) { $0 + $1.tags.count }
    }

    private func isTagSelected(_ name: String) -> Bool {
        selectedTags.contains { $0.caseInsensitiveCompare(name) == .orderedSame }
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 8) {
                OmniIcon(.tag, size: 12, color: OmniTheme.highlight, hasGlow: true)
                Text(title)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textPrimary)

                Spacer()

                Text("\(totalShownTags) Tags")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)

                Button(allExpanded ? "Collapse All" : "Expand All") {
                    withAnimation(.smooth(duration: 0.18)) {
                        if allExpanded {
                            expandedCategoryIds.removeAll()
                        } else {
                            expandedCategoryIds = Set(groups.map { $0.category.id })
                        }
                    }
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(OmniTheme.highlight)
                .pointingHandCursor()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            // Search Bar
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundColor(OmniTheme.highlight)

                TextField("Search 530+ tags (e.g. castle, standing)…", text: $searchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundColor(OmniTheme.textPrimary)
                    .focused($isSearchFocused)

                if !searchQuery.isEmpty {
                    Button {
                        searchQuery = ""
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
            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.75)))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
            .padding(.horizontal, 14)
            .padding(.bottom, 10)

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            // Categorized Accordions
            if groups.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    OmniIcon(.search, size: 22, color: OmniTheme.textMuted)
                    Text("No tags found matching \"\(searchQuery)\"")
                        .font(.system(size: 12))
                        .foregroundColor(OmniTheme.textMuted)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(groups) { group in
                            categoryAccordion(group)
                        }
                    }
                    .padding(12)
                }
            }

            if let onCreateCustomTag {
                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

                HStack(spacing: 6) {
                    TextField("New custom tag…", text: $newTagName)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.75)))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                        .onSubmit {
                            submitCustomTag(onCreateCustomTag)
                        }

                    Picker("", selection: $newTagCategory) {
                        ForEach(TagTaxonomy.categories) { cat in
                            Text(cat.displayName).tag(cat.id)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 135)

                    Button("Create") {
                        submitCustomTag(onCreateCustomTag)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                    .pointingHandCursor()
                }
                .padding(10)
                .background(OmniTheme.bgDeep.opacity(0.45))
            }
        }
        .frame(width: 420, height: 490)
        .background(OmniTheme.obsidian)
        .onAppear {
            DispatchQueue.main.async {
                isSearchFocused = true
            }
        }
    }

    private var allExpanded: Bool {
        !groups.isEmpty && groups.allSatisfy { expandedCategoryIds.contains($0.category.id) || isSearching }
    }

    private func categoryAccordion(_ group: VaultStore.TagGroup) -> some View {
        let cat = group.category
        let isExpanded = isSearching || expandedCategoryIds.contains(cat.id)
        let activeCount = group.tags.filter { isTagSelected($0.name) }.count

        return VStack(spacing: 0) {
            Button {
                withAnimation(.smooth(duration: 0.18)) {
                    if expandedCategoryIds.contains(cat.id) {
                        expandedCategoryIds.remove(cat.id)
                    } else {
                        expandedCategoryIds.insert(cat.id)
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(OmniTheme.textSecondary)
                        .frame(width: 12)

                    Image(systemName: cat.iconName)
                        .font(.system(size: 12))
                        .foregroundColor(OmniTheme.highlight)

                    Text(cat.displayName)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)
                        .lineLimit(1)

                    Text(cat.isSingleSelect ? "SINGLE" : "MULTI")
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .foregroundColor(cat.isSingleSelect ? OmniTheme.highlight : OmniTheme.textMuted)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(cat.isSingleSelect ? OmniTheme.burgundy.opacity(0.6) : OmniTheme.bgCard.opacity(0.7)))

                    Spacer()

                    if activeCount > 0 {
                        Text("\(activeCount) aktiv")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(OmniTheme.highlight))
                    }

                    Text("\(group.tags.count)")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .pointingHandCursor()

            if isExpanded {
                Divider().overlay(OmniTheme.borderSubtle)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                    ForEach(group.tags) { tag in
                        let selected = isTagSelected(tag.name)
                        let iconName: String = {
                            if cat.isSingleSelect {
                                return selected ? "largecircle.fill.circle" : "circle"
                            }
                            return selected ? "checkmark.square.fill" : "square"
                        }()

                        Button {
                            onToggle(tag.name)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: iconName)
                                    .font(.system(size: 11))
                                    .foregroundColor(selected ? OmniTheme.highlight : OmniTheme.textMuted)
                                Text(tag.name)
                                    .font(.system(size: 11, weight: selected ? .semibold : .regular))
                                    .foregroundColor(selected ? .white : OmniTheme.textSecondary)
                                    .lineLimit(1)
                                Spacer()
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(selected ? OmniTheme.burgundy.opacity(0.65) : OmniTheme.bgCard.opacity(0.42))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .stroke(selected ? OmniTheme.highlight.opacity(0.55) : Color.clear, lineWidth: 0.8)
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }
                .padding(8)
            }
        }
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(OmniTheme.bgDeep.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
    }

    private func submitCustomTag(_ callback: (String, String) -> Void) {
        let trimmed = newTagName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        callback(trimmed, newTagCategory)
        newTagName = ""
    }
}
