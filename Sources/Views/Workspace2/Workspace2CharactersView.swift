import SwiftUI
import UniformTypeIdentifiers

public struct Workspace2CharactersView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var w2Store: Workspace2Store

    @State private var showNewCharPopover: Bool = false
    @State private var newCharName: String = ""
    @State private var showPickFromVault: Bool = false
    @State private var isDropTargeted: Bool = false

    @State private var charDraft: VaultCharacter = VaultCharacter(id: "", name: "")
    @State private var profileDraft: W2CharacterProfile = W2CharacterProfile(characterId: "", projectId: "")

    public init(vaultStore: VaultStore, w2Store: Workspace2Store) {
        self.vaultStore = vaultStore
        self.w2Store = w2Store
    }

    public var body: some View {
        HStack(spacing: 12) {
            characterRosterSidebar
                .frame(width: 240)
                .frame(maxHeight: .infinity)

            characterDetailCanvas
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $showPickFromVault) {
            if let char = w2Store.selectedCharacter,
               let profile = w2Store.selectedCharacterProfile {
                W2PickFromVaultSheet(
                    vaultStore: vaultStore,
                    title: "Add Reference Sheet for \(char.name)",
                    subtitle: "Select an existing project Vault asset to lock as an approved character reference sheet.",
                    excludedAssetIds: Set(profile.approvedReferenceAssetIds)
                ) { asset in
                    w2Store.attachReferenceAsset(characterId: char.id, assetId: asset.id)
                }
            }
        }
        .onAppear { syncDraft() }
        .onChange(of: w2Store.selectedCharacterId) { _, _ in syncDraft() }
        .onChange(of: w2Store.characterProfiles) { _, _ in syncDraft() }
    }

    private func syncDraft() {
        guard let char = w2Store.selectedCharacter else { return }
        charDraft = char
        profileDraft = w2Store.selectedCharacterProfile ?? W2CharacterProfile(
            characterId: char.id,
            projectId: w2Store.activeProject?.id ?? ""
        )
    }

    // MARK: - Roster

    private var characterRosterSidebar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("CHARACTER CAST")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.1)
                    .foregroundColor(OmniTheme.textSecondary)

                Spacer()

                Button {
                    newCharName = ""
                    showNewCharPopover = true
                } label: {
                    HStack(spacing: 4) {
                        OmniIcon(.plus, size: 10, color: .white)
                        Text("New")
                            .font(.system(size: 10.5, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .popover(isPresented: $showNewCharPopover, arrowEdge: .bottom) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("New Character")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(OmniTheme.textPrimary)

                        TextField("Character name (shared across Vault)", text: $newCharName)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12))
                            .foregroundColor(OmniTheme.textPrimary)
                            .padding(8)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                            .onSubmit { createNewCharacter() }

                        HStack {
                            Spacer()
                            Button("Cancel") { showNewCharPopover = false }
                                .buttonStyle(.plain)
                                .font(.system(size: 11))
                                .foregroundColor(OmniTheme.textSecondary)
                            Button("Create") { createNewCharacter() }
                                .buttonStyle(.plain)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
                        }
                    }
                    .padding(12)
                    .frame(width: 260)
                    .background(OmniTheme.obsidian)
                    .preferredColorScheme(.dark)
                }
            }

            if vaultStore.characters.isEmpty {
                W2EmptyStateView(
                    icon: .characters,
                    title: "No Characters",
                    message: "Create a character first so Prompt Baselines and Reference Sheets stay consistent across pages."
                )
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(vaultStore.characters) { char in
                            let isSelected = w2Store.selectedCharacter?.id == char.id
                            let profile = w2Store.characterProfilesById[char.id]
                            let hasBaseline = !(profile?.promptBaseline.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
                            let refCount = profile?.approvedReferenceAssetIds.count ?? 0

                            Button {
                                w2Store.selectCharacter(char.id)
                            } label: {
                                HStack(spacing: 9) {
                                    if let pid = char.portraitAssetId, let asset = vaultStore.assetsById[pid] {
                                        AsyncThumbnailView(cacheKey: asset.id, fileURL: asset.fileURL, maxPixelSize: 120)
                                            .frame(width: 34, height: 34)
                                            .clipShape(RoundedRectangle(cornerRadius: 7))
                                    } else {
                                        RoundedRectangle(cornerRadius: 7)
                                            .fill(OmniTheme.bgDeep.opacity(0.8))
                                            .frame(width: 34, height: 34)
                                            .overlay(OmniIcon(.characters, size: 14, color: OmniTheme.textMuted))
                                    }

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(char.name)
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundColor(OmniTheme.textPrimary)
                                            .lineLimit(1)
                                        HStack(spacing: 5) {
                                            Text(hasBaseline ? "Baseline OK" : "No Baseline")
                                                .font(.system(size: 9.5, weight: .semibold))
                                                .foregroundColor(hasBaseline ? OmniTheme.statusSuccess : OmniTheme.statusWarning)
                                            Text("· \(refCount) ref\(refCount == 1 ? "" : "s")")
                                                .font(.system(size: 9.5, design: .monospaced))
                                                .foregroundColor(OmniTheme.textMuted)
                                        }
                                    }
                                    Spacer()
                                }
                                .padding(8)
                                .glassCard(cornerRadius: 9, isSelected: isSelected)
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                        }
                    }
                }
            }
        }
        .padding(14)
        .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
    }

    private func createNewCharacter() {
        let trimmed = newCharName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        _ = w2Store.createCharacter(name: trimmed)
        showNewCharPopover = false
    }

    // MARK: - Character Editor

    @ViewBuilder
    private var characterDetailCanvas: some View {
        if let selected = w2Store.selectedCharacter {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(selected.name)
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(OmniTheme.textPrimary)
                            Text("Visual consistency bible, fixed [CHARACTER BASE], and approved reference sheets")
                                .font(.system(size: 11.5))
                                .foregroundColor(OmniTheme.textSecondary)
                        }
                        Spacer()
                        Button {
                            w2Store.saveCharacter(character: charDraft, profile: profileDraft)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 11))
                                Text("Save Character")
                            }
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }

                    // Core Identity Fields
                    VStack(alignment: .leading, spacing: 10) {
                        Text("VISUAL IDENTITY")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.highlight)

                        HStack(spacing: 10) {
                            textInput(label: "NAME", text: $charDraft.name)
                            textInput(label: "ROLE", text: $charDraft.role)
                            textInput(label: "SPECIES / ARCHETYPE", text: $charDraft.species)
                        }

                        textInput(label: "VISUAL IDENTITY SUMMARY (EYES, HAIR, SILHOUETTE, OUTFIT)", text: $profileDraft.visualIdentitySummary)
                        textInput(label: "SIGNATURE PROPS / ACCESSORIES", text: $profileDraft.signatureProps)
                    }
                    .padding(14)
                    .glassCard(cornerRadius: 12)

                    // Fixed Prompt Locks
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("FIXED PROMPT BASELINE & CONSTRAINTS")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.highlight)
                            Spacer()
                            Text("Injected automatically into 7-Block Prompt Builder")
                                .font(.system(size: 10.5))
                                .foregroundColor(OmniTheme.textMuted)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("[CHARACTER BASE] — FIXED INVARIANT VISUAL TOKENS")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                            TextEditor(text: $profileDraft.promptBaseline)
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundColor(OmniTheme.textPrimary)
                                .scrollContentBackground(.hidden)
                                .frame(height: 82)
                                .padding(7)
                                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.85)))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("[CONSTRAINTS] — CHARACTER-SPECIFIC DO-NOT-DRIFT RULES")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                            TextEditor(text: $profileDraft.promptConstraints)
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundColor(OmniTheme.textPrimary)
                                .scrollContentBackground(.hidden)
                                .frame(height: 62)
                                .padding(7)
                                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.85)))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                        }
                    }
                    .padding(14)
                    .glassCard(cornerRadius: 12)

                    // Approved References Gallery
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("APPROVED REFERENCE SHEETS (\(profileDraft.approvedReferenceAssetIds.count))")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.highlight)

                            Spacer()

                            Button {
                                showPickFromVault = true
                            } label: {
                                HStack(spacing: 5) {
                                    OmniIcon(.vault, size: 11, color: OmniTheme.textPrimary)
                                    Text("Pick from Vault…")
                                }
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
                                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()

                            Button {
                                w2Store.openReferenceFilePicker(forCharacterId: selected.id)
                            } label: {
                                HStack(spacing: 5) {
                                    OmniIcon(.plus, size: 11, color: .white)
                                    Text("Import Images…")
                                }
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                        }

                        if profileDraft.approvedReferenceAssetIds.isEmpty {
                            HStack {
                                Image(systemName: "photo.on.rectangle.angled")
                                    .font(.system(size: 18))
                                    .foregroundColor(OmniTheme.highlight)
                                Text("Drop character model sheets here or import / pick from Vault to lock canonical visual references.")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(OmniTheme.textSecondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 26)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .strokeBorder(style: StrokeStyle(lineWidth: 1.2, dash: [6]))
                                    .foregroundColor(isDropTargeted ? OmniTheme.highlight : OmniTheme.borderSubtle)
                            )
                        } else {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 155, maximum: 190), spacing: 10)], spacing: 10) {
                                ForEach(profileDraft.approvedReferenceAssetIds, id: \.self) { assetId in
                                    if let asset = vaultStore.assetsById[assetId] {
                                        VStack(alignment: .leading, spacing: 6) {
                                            ComicPageThumbnailView(
                                                cacheKey: asset.id,
                                                fileURL: asset.fileURL,
                                                maxPixelSize: 320,
                                                cornerRadius: 8
                                            )
                                            .frame(height: 170)
                                            .onTapGesture(count: 2) {
                                                vaultStore.quickLookAsset = asset
                                            }

                                            Text(asset.filename)
                                                .font(.system(size: 10.5, weight: .semibold))
                                                .foregroundColor(OmniTheme.textPrimary)
                                                .lineLimit(1)

                                            HStack(spacing: 6) {
                                                Button("Portrait") {
                                                    vaultStore.setCharacterPortrait(character: charDraft, asset: asset)
                                                }
                                                .buttonStyle(.plain)
                                                .font(.system(size: 9.5, weight: .semibold))
                                                .foregroundColor(charDraft.portraitAssetId == asset.id ? OmniTheme.statusSuccess : OmniTheme.textSecondary)
                                                .pointingHandCursor()

                                                Spacer()

                                                Button("Remove") {
                                                    w2Store.removeReferenceAsset(characterId: selected.id, assetId: asset.id)
                                                }
                                                .buttonStyle(.plain)
                                                .font(.system(size: 9.5, weight: .semibold))
                                                .foregroundColor(OmniTheme.crimson)
                                                .pointingHandCursor()
                                            }
                                        }
                                        .padding(8)
                                        .glassCard(cornerRadius: 10)
                                    }
                                }
                            }
                        }
                    }
                    .padding(14)
                    .glassCard(cornerRadius: 12, isSelected: isDropTargeted)
                    .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                        W2FileDropHelper.handleDrop(providers: providers) { urls in
                            w2Store.importReferenceFiles(forCharacterId: selected.id, urls: urls)
                        }
                    }
                }
                .padding(18)
            }
            .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
        } else {
            W2EmptyStateView(
                icon: .characters,
                title: "Select or Create a Character",
                message: "Add characters to define invariant [CHARACTER BASE] prompts and approved reference sheets.",
                actionTitle: "New Character"
            ) {
                newCharName = ""
                showNewCharPopover = true
            }
            .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
        }
    }

    private func textInput(label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
            TextField("", text: text)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
