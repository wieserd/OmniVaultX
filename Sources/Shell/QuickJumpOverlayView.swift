import SwiftUI

public struct QuickJumpOverlayView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var vaultStore: VaultStore

    @State private var query: String = ""
    @State private var selectedIndex: Int = 0
    @State private var hoveredItemId: String? = nil
    @FocusState private var isSearchFocused: Bool

    public init(navState: NavigationState, vaultStore: VaultStore) {
        self.navState = navState
        self.vaultStore = vaultStore
    }

    private var filteredItems: [QuickJumpItem] {
        navState.quickJumpItems(
            query: query,
            projects: vaultStore.projects,
            characters: vaultStore.characters,
            tags: vaultStore.tags,
            hasStoryChapters: !vaultStore.storyChapters.isEmpty,
            onSelectProject: { project in
                vaultStore.selectedProjectId = project.id
            },
            onSelectCharacter: { character in
                vaultStore.clearVaultFilters()
                vaultStore.filterCharacterId = character.id
            },
            onFilterTag: { tagName in
                vaultStore.clearVaultFilters()
                vaultStore.filterTags.insert(tagName)
            }
        )
    }

    public var body: some View {
        ZStack {
            Color.black.opacity(0.45)
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(.smooth(duration: 0.18)) {
                        navState.isQuickJumpOpen = false
                    }
                }

            VStack(spacing: 0) {
                searchHeader

                Rectangle()
                    .fill(OmniTheme.borderSubtle)
                    .frame(height: 1)

                resultsList
            }
            .frame(width: 560)
            .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.88)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 1.0)
            )
            .shadow(color: OmniTheme.highlight.opacity(0.18), radius: 26, y: 12)
        }
        .onAppear {
            selectedIndex = 0
            DispatchQueue.main.async {
                isSearchFocused = true
            }
        }
        .onChange(of: query) { _, _ in
            selectedIndex = 0
        }
        .onKeyPress(.upArrow) {
            moveSelection(-1)
            return .handled
        }
        .onKeyPress(.downArrow) {
            moveSelection(1)
            return .handled
        }
    }

    private var searchHeader: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(OmniTheme.highlight)

            TextField("Jump to studio, character, tag, or project…", text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(OmniTheme.textPrimary)
                .focused($isSearchFocused)
                .onSubmit {
                    executeSelected()
                }

            Text("ESC")
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textSecondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(OmniTheme.bgDeep.opacity(0.8))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .stroke(OmniTheme.borderSubtle, lineWidth: 0.8)
                )
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 15)
    }

    private var resultsList: some View {
        let items = filteredItems
        return Group {
            if items.isEmpty {
                VStack(spacing: 8) {
                    OmniIcon(.search, size: 22, color: OmniTheme.textMuted)
                    Text("No matching results")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(OmniTheme.textMuted)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 4) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                                quickJumpRow(item: item, isSelected: index == selectedIndex)
                                    .id(item.id)
                                    .onTapGesture {
                                        trigger(item)
                                    }
                            }
                        }
                        .padding(10)
                    }
                    .frame(maxHeight: 340)
                    .onChange(of: selectedIndex) { _, newIndex in
                        if items.indices.contains(newIndex) {
                            withAnimation(.smooth(duration: 0.12)) {
                                proxy.scrollTo(items[newIndex].id, anchor: .center)
                            }
                        }
                    }
                }
            }
        }
    }

    private func quickJumpRow(item: QuickJumpItem, isSelected: Bool) -> some View {
        let isHovered = hoveredItemId == item.id

        return HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? OmniTheme.burgundy.opacity(0.75) : OmniTheme.bgCard.opacity(0.55))
                    .frame(width: 30, height: 30)

                OmniIcon(
                    item.icon,
                    size: 14,
                    color: isSelected ? OmniTheme.highlight : OmniTheme.textSecondary,
                    hasGlow: isSelected
                )
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(OmniTheme.textPrimary)

                Text(item.subtitle)
                    .font(.system(size: 10.5))
                    .foregroundColor(OmniTheme.textMuted)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(item.category)
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .foregroundColor(isSelected ? OmniTheme.highlight : OmniTheme.textMuted)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                    Capsule()
                        .fill(isSelected ? OmniTheme.burgundy.opacity(0.55) : OmniTheme.bgDeep.opacity(0.65))
                )

            if let shortcut = item.shortcut {
                Text(shortcut)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(OmniTheme.textSecondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2.5)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(OmniTheme.bgDeep.opacity(0.75))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .stroke(OmniTheme.borderSubtle, lineWidth: 0.8)
                    )
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(
                    isSelected
                        ? OmniTheme.burgundy.opacity(0.45)
                        : (isHovered ? Color.white.opacity(0.05) : Color.clear)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(isSelected ? OmniTheme.highlight.opacity(0.45) : Color.clear, lineWidth: 1.0)
        )
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .onHover { hovering in
            hoveredItemId = hovering ? item.id : (hoveredItemId == item.id ? nil : hoveredItemId)
        }
        .pointingHandCursor()
    }

    private func moveSelection(_ delta: Int) {
        let count = filteredItems.count
        guard count > 0 else { return }
        selectedIndex = (selectedIndex + delta + count) % count
    }

    private func executeSelected() {
        let items = filteredItems
        guard items.indices.contains(selectedIndex) else { return }
        trigger(items[selectedIndex])
    }

    private func trigger(_ item: QuickJumpItem) {
        withAnimation(.smooth(duration: 0.2)) {
            item.action()
            navState.isQuickJumpOpen = false
        }
    }
}
