import SwiftUI

// MARK: - Shared Editable Element Pools Library View

public struct SceneLabPoolsView: View {
    @ObservedObject var slStore: SceneLabStore

    @State private var filterMode: String = "all" // all | favorites | custom | excluded
    @State private var newItemText: String = ""
    @State private var newItemTags: String = ""
    @State private var newItemWeight: Double = 1.0
    @State private var newItemAdult: Bool = false

    public init(slStore: SceneLabStore) {
        self.slStore = slStore
    }

    public var body: some View {
        HStack(spacing: 12) {
            // Left: Grouped Categories
            categorySidebar
                .frame(width: 248)
                .frame(maxHeight: .infinity)
                .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.56)

            // Right: Pool Items & Custom Composer
            VStack(spacing: 0) {
                topBar
                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
                addCustomItemBar
                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
                itemsList
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.56)
        }
    }

    private var categorySidebar: some View {
        let grouped = Dictionary(grouping: SLPoolCategory.allCases, by: \.groupName)
        let groupOrder = ["Factory Setting Pack", "Structure & Plot", "Premise & General"]

        return VStack(spacing: 0) {
            HStack {
                Text("ELEMENT POOLS")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(OmniTheme.textPrimary)
                Spacer()
                Text("\(slStore.allPoolItems.count)")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
            }
            .padding(12)
            .background(OmniTheme.bgDeep.opacity(0.32))

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(groupOrder, id: \.self) { groupName in
                        if let cats = grouped[groupName] {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(groupName.uppercased())
                                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(OmniTheme.textMuted)
                                    .padding(.horizontal, 8)

                                ForEach(cats) { cat in
                                    let count = slStore.allPoolItems.filter { $0.category == cat }.count
                                    let isSelected = slStore.selectedPoolCategory == cat
                                    Button {
                                        slStore.selectedPoolCategory = cat
                                    } label: {
                                        HStack {
                                            Text(cat.displayName)
                                                .font(.system(size: 11, weight: isSelected ? .bold : .medium))
                                                .foregroundColor(isSelected ? .white : OmniTheme.textSecondary)
                                                .lineLimit(1)
                                            Spacer()
                                            Text("\(count)")
                                                .font(.system(size: 9.5, design: .monospaced))
                                                .foregroundColor(isSelected ? OmniTheme.highlight : OmniTheme.textMuted)
                                        }
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 6)
                                        .background(RoundedRectangle(cornerRadius: 7).fill(isSelected ? OmniTheme.burgundy.opacity(0.7) : Color.clear))
                                    }
                                    .buttonStyle(.plain)
                                    .pointingHandCursor()
                                }
                            }
                        }
                    }
                }
                .padding(10)
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Text(slStore.selectedPoolCategory.displayName.uppercased())
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textPrimary)

            OmniSegmentedPicker(
                selection: $filterMode,
                options: [
                    ("all", "All"),
                    ("favorites", "Favorites"),
                    ("custom", "Custom"),
                    ("excluded", "Excluded")
                ],
                fontSize: 10.5,
                compact: true
            )
            .frame(width: 280)

            Spacer()

            Button("Import Pools JSON…") { slStore.importPoolsJSON() }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.7)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                .pointingHandCursor()

            Button("Export Pools JSON…") { slStore.exportPoolsJSON() }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.7)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                .pointingHandCursor()
        }
        .padding(12)
        .background(OmniTheme.bgDeep.opacity(0.32))
    }

    private var addCustomItemBar: some View {
        HStack(spacing: 8) {
            TextField("Add custom entry to \(slStore.selectedPoolCategory.displayName)…", text: $newItemText)
                .textFieldStyle(.plain)
                .font(.system(size: 11.5))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.75)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                .onSubmit { submitCustomItem() }

            TextField("Tags (optional)…", text: $newItemTags)
                .textFieldStyle(.plain)
                .font(.system(size: 11))
                .foregroundColor(OmniTheme.textSecondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .frame(width: 140)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))

            Toggle("Adult", isOn: $newItemAdult)
                .toggleStyle(.checkbox)
                .font(.system(size: 10.5))
                .foregroundColor(OmniTheme.textSecondary)

            Button("Add to Pool") {
                submitCustomItem()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
            .pointingHandCursor()
            .disabled(newItemText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }

    private var itemsList: some View {
        let items = filteredItems

        return Group {
            if items.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Text("No Pool Entries Match Filter")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)
                    Text("Add custom entries above or switch filters.")
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textMuted)
                    Spacer()
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 7) {
                        ForEach(items) { item in
                            HStack(spacing: 8) {
                                Button {
                                    slStore.togglePoolItemFavorite(item)
                                } label: {
                                    Image(systemName: item.isFavorite ? "star.fill" : "star")
                                        .font(.system(size: 11.5))
                                        .foregroundColor(item.isFavorite ? OmniTheme.statusWarning : OmniTheme.textMuted)
                                }
                                .buttonStyle(.plain)

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(item.text)
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundColor(item.isExcluded ? OmniTheme.textMuted : OmniTheme.textPrimary)
                                            .strikethrough(item.isExcluded)

                                        if !item.isBuiltIn {
                                            Text("CUSTOM")
                                                .font(.system(size: 8, weight: .bold, design: .monospaced))
                                                .foregroundColor(OmniTheme.highlight)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(Capsule().fill(OmniTheme.burgundy.opacity(0.45)))
                                        }
                                        if item.isAdultThemed {
                                            Text("ADULT")
                                                .font(.system(size: 8, weight: .bold, design: .monospaced))
                                                .foregroundColor(OmniTheme.statusWarning)
                                        }
                                    }

                                    if !item.tags.isEmpty {
                                        Text(item.tags.joined(separator: " · "))
                                            .font(.system(size: 10))
                                            .foregroundColor(OmniTheme.textMuted)
                                    }
                                }

                                Spacer()

                                Stepper(String(format: "W %.1f", item.weight), value: Binding(
                                    get: { item.weight },
                                    set: { slStore.updatePoolItemWeight(item, weight: $0) }
                                ), in: 0.2...5.0, step: 0.2)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(OmniTheme.textSecondary)

                                Button(item.isExcluded ? "Include" : "Exclude") {
                                    slStore.togglePoolItemExcluded(item)
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(item.isExcluded ? OmniTheme.statusSuccess : OmniTheme.textMuted)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 4)
                                .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.bgDeep.opacity(0.65)))
                                .pointingHandCursor()

                                if !item.isBuiltIn {
                                    Button {
                                        slStore.deleteCustomPoolItem(item)
                                    } label: {
                                        OmniIcon(.trash, size: 11, color: OmniTheme.crimson)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.48)))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle.opacity(0.75), lineWidth: 0.7))
                        }
                    }
                    .padding(12)
                }
            }
        }
    }

    private var filteredItems: [SLPoolItem] {
        let query = slStore.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return slStore.allPoolItems.filter { item in
            guard item.category == slStore.selectedPoolCategory else { return false }
            switch filterMode {
            case "favorites": if !item.isFavorite { return false }
            case "custom": if item.isBuiltIn { return false }
            case "excluded": if !item.isExcluded { return false }
            default: break
            }
            if !query.isEmpty {
                let hay = "\(item.text) \(item.tags.joined(separator: " "))".lowercased()
                if !hay.contains(query) { return false }
            }
            return true
        }
    }

    private func submitCustomItem() {
        let tags = newItemTags
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        slStore.addCustomPoolItem(
            category: slStore.selectedPoolCategory,
            text: newItemText,
            tags: tags,
            weight: newItemWeight,
            isAdultThemed: newItemAdult
        )
        newItemText = ""
        newItemTags = ""
    }
}
