import SwiftUI
import UniformTypeIdentifiers

// MARK: - 1. Characters Studio Card: Prompt Consistency Lock & Approved Reference Sheets

public struct W3CharacterConsistencyCard: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var w2Store: Workspace2Store
    public let character: VaultCharacter

    @State private var profileDraft: W2CharacterProfile
    @State private var showPickFromVault: Bool = false
    @State private var isDropTargeted: Bool = false

    public init(
        vaultStore: VaultStore,
        w2Store: Workspace2Store,
        character: VaultCharacter
    ) {
        self.vaultStore = vaultStore
        self.w2Store = w2Store
        self.character = character
        self._profileDraft = State(
            initialValue: w2Store.characterProfilesById[character.id]
                ?? W2CharacterProfile(characterId: character.id, projectId: vaultStore.selectedProject?.id ?? "")
        )
    }

    public var body: some View {
        OmniCollapsibleCard(
            id: "w3.character.consistencyLock",
            title: "W3: PROMPT CONSISTENCY LOCK & APPROVED REFERENCE SHEETS",
            icon: .prompts,
            iconColor: OmniTheme.highlight,
            defaultExpanded: true,
            padding: 13,
            cornerRadius: 12,
            fillOpacity: 0.45,
            borderColor: OmniTheme.borderSubtle,
            titleColor: OmniTheme.textPrimary
        ) {
            Button("Save Prompt Lock") {
                w2Store.saveCharacter(character: character, profile: profileDraft)
            }
            .buttonStyle(.plain)
            .font(.system(size: 10.5, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
            .pointingHandCursor()
        } content: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    labeledInput("VISUAL IDENTITY SUMMARY", text: $profileDraft.visualIdentitySummary, placeholder: "Hair silhouette, eyes, coat/armor proportions…")
                    labeledInput("SIGNATURE PROPS", text: $profileDraft.signatureProps, placeholder: "Katana, glasses, satchel…")
                }

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("[CHARACTER BASE] (INJECTED INTO BEAT PROMPTS)")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.highlight)
                        TextEditor(text: $profileDraft.promptBaseline)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(OmniTheme.textPrimary)
                            .scrollContentBackground(.hidden)
                            .frame(height: 62)
                            .padding(6)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("[CONSTRAINTS] (DO-NOT-DRIFT RULES)")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)
                        TextEditor(text: $profileDraft.promptConstraints)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(OmniTheme.textPrimary)
                            .scrollContentBackground(.hidden)
                            .frame(height: 62)
                            .padding(6)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                    }
                }

                HStack {
                    Text("APPROVED REFERENCE SHEETS (\(profileDraft.approvedReferenceAssetIds.count))")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textSecondary)
                    Spacer()

                    Button("Pick from Vault…") {
                        showPickFromVault = true
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.75)))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                    .pointingHandCursor()

                    Button("+ Import Sheets…") {
                        w2Store.openReferenceFilePicker(forCharacterId: character.id)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.burgundy))
                    .pointingHandCursor()
                }

                if profileDraft.approvedReferenceAssetIds.isEmpty {
                    Text("Drop character sheets here or click Pick from Vault / Import Sheets to attach approved canonical visuals.")
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textMuted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5]))
                                .foregroundColor(isDropTargeted ? OmniTheme.highlight : OmniTheme.borderSubtle)
                        )
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(profileDraft.approvedReferenceAssetIds, id: \.self) { assetId in
                                if let asset = vaultStore.assetsById[assetId] {
                                    VStack(spacing: 4) {
                                        ComicPageThumbnailView(
                                            cacheKey: asset.id,
                                            fileURL: asset.fileURL,
                                            maxPixelSize: 200,
                                            cornerRadius: 7
                                        )
                                        .frame(width: 72, height: 96)
                                        .onTapGesture(count: 2) {
                                            vaultStore.quickLookAsset = asset
                                        }

                                        HStack(spacing: 6) {
                                            Button("Portrait") {
                                                vaultStore.setCharacterPortrait(character: character, asset: asset)
                                            }
                                            .buttonStyle(.plain)
                                            .font(.system(size: 9, weight: .semibold))
                                            .foregroundColor(character.portraitAssetId == asset.id ? OmniTheme.statusSuccess : OmniTheme.textSecondary)
                                            .pointingHandCursor()

                                            Button("×") {
                                                w2Store.removeReferenceAsset(characterId: character.id, assetId: asset.id)
                                            }
                                            .buttonStyle(.plain)
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundColor(OmniTheme.crimson)
                                            .pointingHandCursor()
                                        }
                                    }
                                    .padding(6)
                                    .glassCard(cornerRadius: 9)
                                }
                            }
                        }
                    }
                }
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            W2FileDropHelper.handleDrop(providers: providers) { urls in
                w2Store.importReferenceFiles(forCharacterId: character.id, urls: urls)
            }
        }
        .sheet(isPresented: $showPickFromVault) {
            W2PickFromVaultSheet(
                vaultStore: vaultStore,
                title: "Attach Reference Sheet for \(character.name)",
                subtitle: "Pick an approved visual sheet from your shared project Vault.",
                excludedAssetIds: Set(profileDraft.approvedReferenceAssetIds)
            ) { asset in
                w2Store.attachReferenceAsset(characterId: character.id, assetId: asset.id)
            }
        }
        .onChange(of: character.id) { _, _ in syncProfile() }
        .onChange(of: w2Store.characterProfiles) { _, _ in syncProfile() }
    }

    private func syncProfile() {
        profileDraft = w2Store.characterProfilesById[character.id]
            ?? W2CharacterProfile(characterId: character.id, projectId: vaultStore.selectedProject?.id ?? "")
    }

    private func labeledInput(_ label: String, text: Binding<String>, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
            TextField(placeholder, text: text)
                .textFieldStyle(.plain)
                .font(.system(size: 11))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.75)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 2. Publish Overview Card: T-14 Feature Freeze Gate, Deadline History & Global Prompt Defaults

public struct W3PublishTMinus14Card: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var w3Store: Workspace3Store
    @ObservedObject var w2Store: Workspace2Store
    public let plan: ProjectPublishPlan
    public let showPromptDefaults: Bool

    @State private var noteReasonDraft: String = ""
    @State private var showHistory: Bool = false
    @State private var isPromptDefaultsExpanded: Bool = false
    @State private var globalStyleDraft: String = ""
    @State private var globalConstraintsDraft: String = ""

    public init(
        vaultStore: VaultStore,
        w3Store: Workspace3Store,
        w2Store: Workspace2Store,
        plan: ProjectPublishPlan,
        showPromptDefaults: Bool = true
    ) {
        self.vaultStore = vaultStore
        self.w3Store = w3Store
        self.w2Store = w2Store
        self.plan = plan
        self.showPromptDefaults = showPromptDefaults
    }

    public var body: some View {
        let status = w3Store.tMinus14Status
        let tint: Color = {
            switch status.phase {
            case .unset: return OmniTheme.textMuted
            case .preFreeze: return OmniTheme.statusSuccess
            case .insideFreezeWindow: return OmniTheme.statusWarning
            case .pastDeadline: return OmniTheme.highlight
            }
        }()

        OmniCollapsibleCard(
            id: "w3.publish.tMinus14Gate",
            title: "T-14 FEATURE FREEZE GATE & DEADLINE HISTORY",
            icon: .shield,
            iconColor: tint,
            defaultExpanded: true,
            padding: 14,
            cornerRadius: 13,
            fillOpacity: 0.52,
            borderColor: tint.opacity(0.4),
            titleColor: OmniTheme.textPrimary
        ) {
            W2PillBadge(status.headline, color: tint, icon: "lock.shield")
        } content: {
            VStack(alignment: .leading, spacing: 10) {
                Text(status.detail)
                    .font(.system(size: 11.5))
                    .foregroundColor(status.phase == .insideFreezeWindow || status.phase == .pastDeadline ? tint : OmniTheme.textSecondary)

                HStack(spacing: 8) {
                    TextField("Reason for deadline adjustment or milestone note…", text: $noteReasonDraft)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(7)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                    Button("Log Deadline Note") {
                        var cfg = w2Store.projectConfig
                        let dateISO = plan.plannedPublishDate.map {
                            W2ProjectConfig.formatISODate(W2ProjectConfig.localCalendarDayStart(for: $0))
                        }
                        cfg.deadlineHistory.insert(
                            W2DeadlineHistoryEntry(
                                previousDeadline: cfg.targetDeadline,
                                newDeadline: dateISO ?? cfg.targetDeadline,
                                reason: noteReasonDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                    ? "Schedule review check-in"
                                    : noteReasonDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                            ),
                            at: 0
                        )
                        w2Store.updateProjectConfig(cfg)
                        noteReasonDraft = ""
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.burgundy))
                    .pointingHandCursor()
                }

                if !w2Store.projectConfig.deadlineHistory.isEmpty {
                    DisclosureGroup("Deadline History (\(w2Store.projectConfig.deadlineHistory.count))", isExpanded: $showHistory) {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(w2Store.projectConfig.deadlineHistory.prefix(8)) { entry in
                                HStack(spacing: 8) {
                                    Text("\(entry.previousDeadline ?? "Unset") → \(entry.newDeadline ?? "Cleared")")
                                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                        .foregroundColor(OmniTheme.textPrimary)
                                    Text("· \(entry.reason)")
                                        .font(.system(size: 10.5))
                                        .foregroundColor(OmniTheme.textSecondary)
                                    Spacer()
                                    Text(OmniFormatters.mediumDateTime(Date(timeIntervalSince1970: entry.changedAt)))
                                        .font(.system(size: 9.5, design: .monospaced))
                                        .foregroundColor(OmniTheme.textMuted)
                                }
                            }
                        }
                        .padding(.top, 4)
                    }
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(OmniTheme.textSecondary)
                }

                if showPromptDefaults {
                    DisclosureGroup("Global Prompt Builder Defaults ([STYLE] & [CONSTRAINTS])", isExpanded: $isPromptDefaultsExpanded) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("GLOBAL [STYLE]")
                                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                        .foregroundColor(OmniTheme.textMuted)
                                    TextEditor(text: $globalStyleDraft)
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .scrollContentBackground(.hidden)
                                        .frame(height: 50)
                                        .padding(5)
                                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("GLOBAL [CONSTRAINTS]")
                                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                        .foregroundColor(OmniTheme.textMuted)
                                    TextEditor(text: $globalConstraintsDraft)
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .scrollContentBackground(.hidden)
                                        .frame(height: 50)
                                        .padding(5)
                                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
                                }
                            }

                            HStack {
                                Spacer()
                                Button("Save Prompt Defaults") {
                                    var cfg = w2Store.projectConfig
                                    cfg.globalStylePrompt = globalStyleDraft
                                    cfg.globalConstraintsPrompt = globalConstraintsDraft
                                    w2Store.updateProjectConfig(cfg)
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
                                .pointingHandCursor()
                            }
                        }
                        .padding(.top, 6)
                    }
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(OmniTheme.textSecondary)
                }
            }
        }
        .onAppear { syncPromptDefaults() }
        .onChange(of: w2Store.projectConfig) { _, _ in syncPromptDefaults() }
    }

    private func syncPromptDefaults() {
        globalStyleDraft = w2Store.projectConfig.globalStylePrompt
        globalConstraintsDraft = w2Store.projectConfig.globalConstraintsPrompt
    }
}

// MARK: - 3. Titlebar Pill Segment (Live T-14 Gate Indicator)

public struct W3TitlebarTMinus14Segment: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var w3Store: Workspace3Store

    public init(navState: NavigationState, vaultStore: VaultStore, w3Store: Workspace3Store) {
        self.navState = navState
        self.vaultStore = vaultStore
        self.w3Store = w3Store
    }

    public var body: some View {
        let status = w3Store.tMinus14Status
        let color: Color = {
            switch status.phase {
            case .unset: return OmniTheme.textMuted
            case .preFreeze: return OmniTheme.statusSuccess
            case .insideFreezeWindow: return OmniTheme.statusWarning
            case .pastDeadline: return OmniTheme.highlight
            }
        }()

        Button {
            withAnimation(.smooth(duration: 0.2)) {
                vaultStore.publishOverviewMode = .schedule
                navState.openSubTab("publish.overview", in: .publish)
            }
        } label: {
            Text(status.headline)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(color)
                .lineLimit(1)
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .help(status.detail)
    }
}
