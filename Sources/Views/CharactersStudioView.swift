import SwiftUI

public struct CharactersStudioView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    public let w3Store: Workspace3Store?

    @State private var showCreateForm: Bool = false
    @State private var newName: String = ""
    @State private var newSpecies: String = ""
    @State private var newRole: String = ""
    @State private var newNotes: String = ""
    @State private var selectedGalleryTag: String? = nil

    public init(vaultStore: VaultStore, navState: NavigationState, w3Store: Workspace3Store? = nil) {
        self.vaultStore = vaultStore
        self.navState = navState
        self.w3Store = w3Store
    }

    public var body: some View {
        Group {
            if navState.activeSubTab.id == "characters.overview" {
                CharactersOverviewView(vaultStore: vaultStore, navState: navState)
            } else {
                rosterBody
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
    }

    private var rosterBody: some View {
        VStack(spacing: 0) {
            topBar

            Rectangle()
                .fill(OmniTheme.borderSubtle)
                .frame(height: 1)

            if showCreateForm {
                createCharacterForm
                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
            }

            if vaultStore.characters.isEmpty {
                emptyCharactersState
            } else {
                HStack(spacing: 0) {
                    characterListColumn

                    Rectangle()
                        .fill(OmniTheme.borderSubtle)
                        .frame(width: 1)

                    if let selected = vaultStore.selectedCharacter {
                        selectedCharacterDetail(selected)
                    } else {
                        Spacer()
                    }
                }
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            OmniIcon(.characters, size: 14, color: OmniTheme.highlight, hasGlow: true)

            Text("CHARACTERS & CAST (\(vaultStore.characters.count))")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .tracking(1.4)
                .foregroundColor(OmniTheme.textPrimary)

            Spacer()

            Button {
                withAnimation(.smooth(duration: 0.2)) {
                    showCreateForm.toggle()
                }
            } label: {
                HStack(spacing: 6) {
                    OmniIcon(.plus, size: 11, color: .white)
                    Text("New Character")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.redGradient))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.highlight.opacity(0.7), lineWidth: 1.0))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var createCharacterForm: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                TextField("Name (e.g. Lilith)", text: $newName)
                    .textFieldStyle(.plain)
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.7)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))

                TextField("Species (e.g. Demon / Furry)", text: $newSpecies)
                    .textFieldStyle(.plain)
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.7)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))

                TextField("Role (e.g. Protagonist)", text: $newRole)
                    .textFieldStyle(.plain)
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.7)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))

                Button("Create") {
                    if let created = vaultStore.createCharacter(name: newName, species: newSpecies, role: newRole, notes: newNotes) {
                        vaultStore.selectedCharacterId = created.id
                        newName = ""; newSpecies = ""; newRole = ""; newNotes = ""
                        showCreateForm = false
                    }
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                .pointingHandCursor()

                Button("Cancel") {
                    showCreateForm = false
                }
                .buttonStyle(.plain)
                .font(.system(size: 12))
                .foregroundColor(OmniTheme.textSecondary)
                .pointingHandCursor()
            }
        }
        .padding(14)
        .background(OmniTheme.bgDeep.opacity(0.45))
    }

    private var characterListColumn: some View {
        ScrollView {
            LazyVStack(spacing: 8) {
                ForEach(vaultStore.characters) { char in
                    let isSelected = vaultStore.selectedCharacterId == char.id
                    let count = vaultStore.assetCount(forCharacterId: char.id)
                    let portraitAsset = portrait(for: char)

                    Button {
                        vaultStore.selectedCharacterId = char.id
                        selectedGalleryTag = nil
                    } label: {
                        HStack(spacing: 10) {
                            Group {
                                if let portraitAsset {
                                    ComicPageThumbnailView(cacheKey: portraitAsset.id, fileURL: portraitAsset.fileURL, maxPixelSize: 180, cornerRadius: 8)
                                } else {
                                    ZStack {
                                        OmniTheme.burgundy.opacity(0.55)
                                        Text(String(char.name.prefix(1)).uppercased())
                                            .font(.system(size: 16, weight: .bold, design: .rounded))
                                            .foregroundColor(OmniTheme.highlight)
                                    }
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                }
                            }
                            .frame(width: 36, height: 54)
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.highlight.opacity(0.4), lineWidth: 0.9))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(char.name)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(1)
                                Text([char.species, char.role].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.system(size: 10.5))
                                    .foregroundColor(OmniTheme.textMuted)
                                    .lineLimit(1)
                            }

                            Spacer()

                            Text("\(count)")
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundColor(isSelected ? .white : OmniTheme.highlight)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(isSelected ? OmniTheme.highlight.opacity(0.4) : OmniTheme.bgDeep.opacity(0.65)))
                        }
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(isSelected ? OmniTheme.burgundy.opacity(0.55) : OmniTheme.bgDeep.opacity(0.35))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .stroke(isSelected ? OmniTheme.highlight.opacity(0.6) : OmniTheme.borderSubtle, lineWidth: 1.0)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 11))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }
            .padding(12)
        }
        .frame(width: 250)
    }

    @ViewBuilder
    private func selectedCharacterDetail(_ char: VaultCharacter) -> some View {
        let charAssets = vaultStore.assets(for: char)
        let uniqueTags = Array(Set(charAssets.flatMap(\.tags))).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
        let displayed = selectedGalleryTag == nil ? charAssets : charAssets.filter { asset in
            asset.tags.contains { $0.caseInsensitiveCompare(selectedGalleryTag!) == .orderedSame }
        }

        VStack(spacing: 0) {
            HStack(spacing: 12) {
                if let portraitAsset = portrait(for: char) {
                    ComicPageThumbnailView(cacheKey: portraitAsset.id, fileURL: portraitAsset.fileURL, maxPixelSize: 240, cornerRadius: 9)
                        .frame(width: 44, height: 66)
                        .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.highlight.opacity(0.6), lineWidth: 1.2))
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(char.name)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(OmniTheme.textPrimary)
                    Text("\(charAssets.count) images in Vault" + (char.species.isEmpty ? "" : " · \(char.species)"))
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textSecondary)
                }

                Spacer()

                Button {
                    vaultStore.clearVaultFilters()
                    vaultStore.filterCharacterId = char.id
                    navState.openSubTab("vault.assets", in: .vault)
                } label: {
                    HStack(spacing: 5) {
                        OmniIcon(.vault, size: 11, color: OmniTheme.highlight)
                        Text("Filter in Vault")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
            .padding(16)

            if navState.isWorkspace3Enhanced, let w3Store {
                W3CharacterConsistencyCard(vaultStore: vaultStore, w2Store: w3Store.w2Store, character: char)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
            }

            if !uniqueTags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        tagFilterChip(title: "All (\(charAssets.count))", active: selectedGalleryTag == nil) {
                            selectedGalleryTag = nil
                        }
                        ForEach(uniqueTags, id: \.self) { tag in
                            tagFilterChip(title: "#\(tag)", active: selectedGalleryTag == tag) {
                                selectedGalleryTag = (selectedGalleryTag == tag) ? nil : tag
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
                }
            }

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            if displayed.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Text("No Vault images assigned to \(char.name) yet.")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(OmniTheme.textSecondary)
                    Text("Assign images to this character in Triage, Auto-Tag, or Vault and they will appear here immediately.")
                        .font(.system(size: 12))
                        .foregroundColor(OmniTheme.textMuted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 380)
                    Spacer()
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 195), spacing: 12)], spacing: 12) {
                        ForEach(displayed) { asset in
                            let isPortrait = char.portraitAssetId == asset.id
                            VStack(alignment: .leading, spacing: 6) {
                                ComicPageThumbnailView(
                                    cacheKey: asset.id,
                                    fileURL: asset.fileURL,
                                    maxPixelSize: 560,
                                    cornerRadius: 10
                                )
                                .overlay(alignment: .topTrailing) {
                                    if isPortrait {
                                        Text("PORTRAIT")
                                            .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 3)
                                            .background(Capsule().fill(OmniTheme.statusSuccess))
                                            .padding(6)
                                    }
                                }
                                Text(asset.filename)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(1)
                            }
                            .padding(8)
                            .background(RoundedRectangle(cornerRadius: 12).fill(OmniTheme.bgDeep.opacity(0.5)))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(isPortrait ? OmniTheme.statusSuccess.opacity(0.75) : OmniTheme.borderSubtle, lineWidth: 1.0))
                            .onTapGesture(count: 2) {
                                vaultStore.quickLookAsset = asset
                            }
                            .onTapGesture {
                                vaultStore.selectVaultAsset(asset)
                            }
                            .onDrag {
                                NSItemProvider(object: asset.fileURL as NSURL)
                            }
                            .contextMenu {
                                Button("Quick Look") {
                                    vaultStore.quickLookAsset = asset
                                }
                                Button("Set as Character Portrait") {
                                    vaultStore.setCharacterPortrait(character: char, asset: asset)
                                }
                                Button(vaultStore.externalEditorButtonTitle) {
                                    vaultStore.editAssetInAffinity(asset)
                                }
                                Button("Reveal in Finder") {
                                    vaultStore.revealInFinder(asset.fileURL)
                                }
                            }
                            .pointingHandCursor()
                        }
                    }
                    .padding(16)
                }
            }
        }
    }

    private var emptyCharactersState: some View {
        VStack(spacing: 14) {
            Spacer()
            OmniIcon(.characters, size: 30, color: OmniTheme.highlight, hasGlow: true)
            Text("No Characters Created Yet")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundColor(OmniTheme.textPrimary)
            Text("Create your main characters (e.g. Lilith or Furry Character X) so Auto-Tag and Triage can match images right on import.")
                .font(.system(size: 12.5))
                .foregroundColor(OmniTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            Button {
                showCreateForm = true
            } label: {
                Text("+ Create First Character")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.redGradient))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func portrait(for char: VaultCharacter) -> VaultAsset? {
        if let pid = char.portraitAssetId, let match = vaultStore.assets.first(where: { $0.id == pid }) {
            return match
        }
        return vaultStore.assets(for: char).first
    }

    private func tagFilterChip(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: active ? .semibold : .medium))
                .foregroundColor(active ? .white : OmniTheme.textSecondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(Capsule().fill(active ? OmniTheme.burgundy.opacity(0.85) : OmniTheme.bgDeep.opacity(0.5)))
                .overlay(Capsule().stroke(active ? OmniTheme.highlight.opacity(0.65) : OmniTheme.borderSubtle, lineWidth: 0.9))
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }
}
