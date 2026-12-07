import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - 1. Inline Chapter Length Badge in Story Tree

public struct W3ChapterTreeGuardrailBadge: View {
    @ObservedObject var w3Store: Workspace3Store
    public let chapter: StoryChapter
    public let placedCount: Int

    public init(w3Store: Workspace3Store, chapter: StoryChapter, placedCount: Int) {
        self.w3Store = w3Store
        self.chapter = chapter
        self.placedCount = placedCount
    }

    public var body: some View {
        let diag = w3Store.guardrailsReport.diagnostic(forChapterId: chapter.id)
            ?? Workspace3GuardrailsEngine.assessChapter(
                chapter: chapter,
                placedCount: placedCount,
                guardrail: w3Store.chapterGuardrailsById[chapter.id],
                config: w3Store.w2Store.projectConfig
            )

        if diag.severity != .standard {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 10))
                .foregroundColor(diag.severity == .overMax ? OmniTheme.highlight : OmniTheme.statusWarning)
                .help(diag.message ?? "Chapter exceeds standard length")
        }
    }
}

// MARK: - 2. Beat Mode Strip (Placed Pages | Candidates + Soft Warnings + Copy Prompt)

public struct W3BeatHeaderModeStrip: View {
    @ObservedObject var w3Store: Workspace3Store
    public let beat: StoryBeat
    public let placedCount: Int

    public init(w3Store: Workspace3Store, beat: StoryBeat, placedCount: Int) {
        self.w3Store = w3Store
        self.beat = beat
        self.placedCount = placedCount
    }

    public var body: some View {
        let candidatesCount = w3Store.candidates(forBeatId: beat.id).count
        let warnings = w3Store.warnings(for: beat)

        HStack(spacing: 10) {
            OmniSegmentedPicker(
                selection: $w3Store.isBeatCandidatesMode,
                options: [
                    (false, "Placed Pages (\(placedCount))"),
                    (true, "Candidates (\(candidatesCount))")
                ],
                fontSize: 10.5,
                compact: true
            )
            .frame(width: 252)

            if !warnings.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(warnings) { warning in
                            W2PillBadge(
                                warning.badgeLabel,
                                color: warning.isElevated ? OmniTheme.statusWarning : OmniTheme.textMuted,
                                icon: warning.isElevated ? "exclamationmark.triangle.fill" : nil
                            )
                            .help(warning.detail)
                        }
                    }
                }
            } else {
                W2PillBadge("Spec Clean", color: OmniTheme.statusSuccess, icon: "checkmark.circle.fill")
            }

            Spacer(minLength: 8)

            Button {
                w3Store.copyPromptToPasteboard(for: beat)
            } label: {
                HStack(spacing: 5) {
                    OmniIcon(.copy, size: 10.5, color: .white)
                    Text("Copy 7-Block Prompt")
                        .font(.system(size: 10.5, weight: .bold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(OmniTheme.bgDeep.opacity(0.32))
    }
}

/// Compact soft-warning banner rendered in Workspace 1 only when actionable beat warnings exist.
public struct W1BeatSoftWarningsStrip: View {
    @ObservedObject var w3Store: Workspace3Store
    public let beat: StoryBeat

    public init(w3Store: Workspace3Store, beat: StoryBeat) {
        self.w3Store = w3Store
        self.beat = beat
    }

    public var body: some View {
        let actionable = w3Store.warnings(for: beat).filter {
            $0.id == "multi_char" || $0.id == "missing_spec"
        }

        if !actionable.isEmpty {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 10.5))
                        .foregroundColor(OmniTheme.statusWarning)

                    Text("Safeguards:")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textSecondary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 5) {
                            ForEach(actionable) { warning in
                                W2PillBadge(
                                    warning.badgeLabel,
                                    color: warning.isElevated ? OmniTheme.statusWarning : OmniTheme.textMuted
                                )
                                .help(warning.detail)
                            }
                        }
                    }

                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .background(OmniTheme.bgDeep.opacity(0.28))

                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
            }
        }
    }
}

// MARK: - 3. In-Beat Candidates Workbench (Non-Destructive Versioning + Compare + Winner -> Place)

public struct W3BeatCandidatesWorkbenchView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var w3Store: Workspace3Store
    public let beat: StoryBeat

    @State private var isDropTargeted: Bool = false
    @State private var showPickFromVault: Bool = false
    @State private var rejectionDraft: String = ""

    public init(vaultStore: VaultStore, w3Store: Workspace3Store, beat: StoryBeat) {
        self.vaultStore = vaultStore
        self.w3Store = w3Store
        self.beat = beat
    }

    public var body: some View {
        let candidates = w3Store.candidates(forBeatId: beat.id)

        VStack(spacing: 12) {
            toolbar(candidates: candidates)

            if w3Store.isCompareMode {
                compareGrid(candidates: candidates)
            } else {
                galleryGrid(candidates: candidates)
            }

            if let active = w3Store.activeSelectedCandidate, active.beatId == beat.id {
                selectedCandidateFooterBar(candidate: active)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isDropTargeted ? OmniTheme.highlight : Color.clear, lineWidth: 2.0)
        )
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            W2FileDropHelper.handleDrop(providers: providers) { urls in
                w3Store.importCandidateFiles(urls: urls, for: beat)
            }
        }
        .sheet(isPresented: $showPickFromVault) {
            let existingAssetIds = Set(candidates.compactMap(\.assetId))
            W2PickFromVaultSheet(
                vaultStore: vaultStore,
                title: "Attach Vault Asset to '\(beat.title)'",
                subtitle: "Link an existing project asset as a candidate version (v1, v2, …) without moving or overwriting files.",
                excludedAssetIds: existingAssetIds
            ) { asset in
                w3Store.attachVaultAssetAsCandidate(asset, for: beat)
            }
        }
        .onAppear { syncRejectionDraft() }
        .onChange(of: w3Store.selectedCandidateId) { _, _ in syncRejectionDraft() }
    }

    private func syncRejectionDraft() {
        rejectionDraft = w3Store.activeSelectedCandidate?.rejectionNote ?? ""
    }

    private func toolbar(candidates: [W3BeatCandidate]) -> some View {
        HStack(spacing: 10) {
            OmniSegmentedPicker(
                selection: $w3Store.isCompareMode,
                options: [
                    (false, "Gallery (\(candidates.count))"),
                    (true, "Compare (\(w3Store.compareCandidateIds.count)/4)")
                ],
                fontSize: 10.5,
                compact: true
            )
            .frame(width: 235)

            if !w3Store.compareCandidateIds.isEmpty {
                Button("Clear Compare") {
                    w3Store.compareCandidateIds.removeAll()
                    w3Store.isCompareMode = false
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(OmniTheme.textSecondary)
                .pointingHandCursor()
            }

            Spacer()

            Button {
                showPickFromVault = true
            } label: {
                HStack(spacing: 5) {
                    OmniIcon(.vault, size: 10.5, color: OmniTheme.textPrimary)
                    Text("Pick from Vault…")
                }
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.75)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()

            Button {
                w3Store.openCandidateFilePicker(for: beat)
            } label: {
                HStack(spacing: 5) {
                    OmniIcon(.plus, size: 10.5, color: .white)
                    Text("Import Candidate Versions…")
                }
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
        }
    }

    @ViewBuilder
    private func galleryGrid(candidates: [W3BeatCandidate]) -> some View {
        if candidates.isEmpty {
            W2EmptyStateView(
                icon: .photo,
                title: "Drop Candidate Versions for '\(beat.title)'",
                message: "Drop renders here or click Import Candidate Versions… Every image is saved safely as v1, v2, v3… without overwriting previous trials. Selecting a winner places or upgrades it directly in this Story Beat.",
                actionTitle: "Import Candidate Versions…"
            ) {
                w3Store.openCandidateFilePicker(for: beat)
            }
        } else {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 185, maximum: 235), spacing: 12)], spacing: 12) {
                    ForEach(candidates) { cand in
                        let isSelectedCard = w3Store.activeSelectedCandidate?.id == cand.id
                        let inCompare = w3Store.compareCandidateIds.contains(cand.id)

                        VStack(alignment: .leading, spacing: 8) {
                            ZStack(alignment: .topLeading) {
                                ComicPageThumbnailView(
                                    cacheKey: "w3cand-\(cand.id)",
                                    fileURL: cand.fileURL,
                                    maxPixelSize: 420,
                                    cornerRadius: 8
                                )
                                .frame(height: 205)
                                .onTapGesture(count: 2) {
                                    w3Store.openQuickLook(for: cand)
                                }

                                HStack {
                                    W2PillBadge("v\(cand.versionNumber)", color: cand.isSelected ? OmniTheme.statusSuccess : OmniTheme.highlight)
                                    Spacer()
                                    if cand.isSelected {
                                        W2PillBadge("PLACED WINNER", color: OmniTheme.statusSuccess, icon: "checkmark.circle.fill")
                                    } else if cand.isRejected {
                                        W2PillBadge("REJECTED", color: OmniTheme.crimson)
                                    }
                                }
                                .padding(7)
                            }

                            HStack {
                                Text(cand.originalFilename)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(1)
                                Spacer()
                                if cand.width > 0 {
                                    Text("\(cand.width)×\(cand.height)")
                                        .font(.system(size: 9.5, design: .monospaced))
                                        .foregroundColor(OmniTheme.textMuted)
                                }
                            }

                            HStack(spacing: 6) {
                                Button(cand.isSelected ? "Placed ✓" : "Select & Place") {
                                    w3Store.selectCandidateAsWinner(cand)
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundColor(cand.isSelected ? OmniTheme.statusSuccess : .white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(cand.isSelected ? AnyShapeStyle(OmniTheme.statusSuccess.opacity(0.18)) : AnyShapeStyle(OmniTheme.redGradient))
                                )
                                .pointingHandCursor()

                                Spacer()

                                Button {
                                    w3Store.toggleCompareCandidate(cand.id)
                                } label: {
                                    Text(inCompare ? "In Compare" : "+ Compare")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundColor(inCompare ? OmniTheme.accentTeal : OmniTheme.textSecondary)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 5)
                                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.7)))
                                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(inCompare ? OmniTheme.accentTeal.opacity(0.6) : OmniTheme.borderSubtle, lineWidth: 0.8))
                                }
                                .buttonStyle(.plain)
                                .pointingHandCursor()
                            }
                        }
                        .padding(9)
                        .glassCard(cornerRadius: 11, isSelected: isSelectedCard)
                        .contentShape(RoundedRectangle(cornerRadius: 11))
                        .onTapGesture {
                            w3Store.selectCandidate(cand.id)
                        }
                    }
                }
                .padding(2)
            }
        }
    }

    @ViewBuilder
    private func compareGrid(candidates: [W3BeatCandidate]) -> some View {
        let targets: [W3BeatCandidate] = w3Store.compareCandidateIds.isEmpty
            ? Array(candidates.prefix(2))
            : w3Store.compareCandidateIds.compactMap { id in candidates.first(where: { $0.id == id }) }

        if targets.isEmpty {
            W2EmptyStateView(
                icon: .photo,
                title: "Select Up to 4 Candidates to Compare",
                message: "Switch back to Gallery and mark candidates with '+ Compare'."
            )
        } else {
            ScrollView {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(targets) { cand in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                W2PillBadge("v\(cand.versionNumber)", color: OmniTheme.highlight)
                                if cand.isSelected {
                                    W2PillBadge("PLACED", color: OmniTheme.statusSuccess)
                                }
                                Spacer()
                                Button("Pick & Place") {
                                    w3Store.selectCandidateAsWinner(cand)
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
                                .pointingHandCursor()
                            }

                            ComicPageThumbnailView(
                                cacheKey: "w3cand-\(cand.id)",
                                fileURL: cand.fileURL,
                                maxPixelSize: 720,
                                cornerRadius: 9
                            )
                            .onTapGesture(count: 2) {
                                w3Store.openQuickLook(for: cand)
                            }

                            Text(cand.originalFilename)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)
                                .lineLimit(1)
                            if let seed = cand.seed, !seed.isEmpty {
                                Text("Seed: \(seed)")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(OmniTheme.textSecondary)
                            }
                            if !cand.rejectionNote.isEmpty {
                                Text("Rejected: \(cand.rejectionNote)")
                                    .font(.system(size: 10))
                                    .foregroundColor(OmniTheme.crimson)
                            }
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .top)
                        .glassCard(cornerRadius: 11, isSelected: cand.isSelected)
                    }
                }
            }
        }
    }

    private func selectedCandidateFooterBar(candidate: W3BeatCandidate) -> some View {
        HStack(spacing: 10) {
            W2PillBadge("v\(candidate.versionNumber)", color: OmniTheme.highlight)

            TextField("Rejection note (e.g. extra finger, off-model hair, wrong lighting)…", text: $rejectionDraft)
                .textFieldStyle(.plain)
                .font(.system(size: 11))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

            Button(candidate.isRejected ? "Clear Reject" : "Mark Rejected") {
                w3Store.setCandidateRejection(
                    candidate,
                    isRejected: !candidate.isRejected,
                    note: rejectionDraft
                )
            }
            .buttonStyle(.plain)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundColor(candidate.isRejected ? OmniTheme.statusSuccess : OmniTheme.crimson)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
            .pointingHandCursor()

            Button("+ Char Ref") {
                w3Store.promoteCandidateToCharacterReference(candidate)
            }
            .buttonStyle(.plain)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundColor(OmniTheme.textPrimary)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
            .pointingHandCursor()

            Button("QuickLook") {
                w3Store.openQuickLook(for: candidate)
            }
            .buttonStyle(.plain)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundColor(OmniTheme.highlight)
            .pointingHandCursor()
        }
        .padding(10)
        .glassCard(cornerRadius: 10)
    }
}

// MARK: - 4. Inspector Card: 7-Block Prompt Builder & Beat Variables

public struct W3BeatPromptInspectorSection: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var w3Store: Workspace3Store
    @ObservedObject var w2Store: Workspace2Store
    public let beat: StoryBeat

    @State private var draft: W3BeatSpec
    @State private var showSecondary: Bool = false

    public init(
        vaultStore: VaultStore,
        w3Store: Workspace3Store,
        w2Store: Workspace2Store,
        beat: StoryBeat
    ) {
        self.vaultStore = vaultStore
        self.w3Store = w3Store
        self.w2Store = w2Store
        self.beat = beat
        self._draft = State(initialValue: w3Store.beatSpec(for: beat))
    }

    public var body: some View {
        let chapterBeats = vaultStore.beats(forChapterId: beat.chapterId)
        let beatIndex = chapterBeats.firstIndex(where: { $0.id == beat.id }) ?? 0
        let adapted = draft.toW2PageAdapter(for: beat, chapterPageIndex: beatIndex)
        let assembled = Workspace2PromptBuilder.build(
            page: adapted,
            projectConfig: w2Store.projectConfig,
            primaryCharacterProfile: adapted.primaryCharacterId.flatMap { w2Store.characterProfilesById[$0] },
            primaryCharacter: adapted.primaryCharacterId.flatMap { vaultStore.charactersById[$0] },
            secondaryCharacterNames: adapted.secondaryCharacterIds.compactMap { vaultStore.charactersById[$0]?.name }
        )

        OmniCollapsibleCard(
            id: "w3.inspector.beatPromptBuilder",
            title: "W3: 7-BLOCK PROMPT BUILDER",
            icon: .prompts,
            iconColor: OmniTheme.highlight,
            defaultExpanded: true,
            padding: 12,
            cornerRadius: 12,
            fillOpacity: 0.45,
            borderColor: OmniTheme.borderSubtle,
            titleColor: OmniTheme.textPrimary
        ) {
            Button {
                w3Store.saveBeatSpec(draft)
            } label: {
                Text("Save Spec")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
        } content: {
            VStack(alignment: .leading, spacing: 8) {
                fieldLabel("PRIMARY CHARACTER (REC: 1)")
                OmniDropdownMenu(
                    selection: $draft.primaryCharacterId,
                    options: [OmniDropdownOption<String?>(nil, label: "None Selected")]
                        + vaultStore.characters.map { OmniDropdownOption<String?>($0.id, label: $0.name) },
                    placeholder: "Select Primary Character"
                )

                DisclosureGroup("Co-Stars & Safeguard Flags", isExpanded: $showSecondary) {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(vaultStore.characters.filter { $0.id != draft.primaryCharacterId }) { char in
                            Toggle(char.name, isOn: Binding(
                                get: { draft.secondaryCharacterIds.contains(char.id) },
                                set: { enabled in
                                    if enabled {
                                        if !draft.secondaryCharacterIds.contains(char.id) {
                                            draft.secondaryCharacterIds.append(char.id)
                                        }
                                    } else {
                                        draft.secondaryCharacterIds.removeAll { $0 == char.id }
                                    }
                                }
                            ))
                            .toggleStyle(.checkbox)
                            .font(.system(size: 10.5))
                        }

                        Divider().background(OmniTheme.borderSubtle)
                        Toggle("Flag: >1 Character", isOn: $draft.hasMultipleCharactersFlag).toggleStyle(.checkbox).font(.system(size: 10.5))
                        Toggle("Flag: Recurring Props", isOn: $draft.hasPropsFlag).toggleStyle(.checkbox).font(.system(size: 10.5))
                        Toggle("Flag: Complex Background", isOn: $draft.complexBackgroundFlag).toggleStyle(.checkbox).font(.system(size: 10.5))
                        Toggle("Spread Splash Composition", isOn: $draft.isSpreadSplash).toggleStyle(.checkbox).font(.system(size: 10.5))
                    }
                    .padding(.top, 4)
                }
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(OmniTheme.textSecondary)

                fieldLabel("SCENE DESCRIPTION (OVERRIDES BEAT DESC)")
                smallEditor(text: $draft.sceneDescription, placeholder: beat.description.isEmpty ? "Visual action in this beat…" : beat.description, height: 48)

                fieldLabel("POSE & PHYSICAL ACTION")
                smallEditor(text: $draft.poseAction, placeholder: "Stance, hands, dynamic posture…", height: 42)

                fieldLabel("EXPRESSION")
                smallTextField(text: $draft.expression, placeholder: "e.g. tense jaw, calm stare")

                fieldLabel("CAMERA & COMPOSITION")
                smallTextField(text: $draft.cameraShot, placeholder: "e.g. low-angle medium shot")

                fieldLabel("BACKGROUND PREFERENCE")
                OmniDropdownMenu(
                    selection: $draft.backgroundPreference,
                    options: W2BackgroundPreference.allCases.map { ($0, $0.displayName) }
                )

                fieldLabel("TRANSITION CUT")
                OmniDropdownMenu(
                    selection: $draft.transitionCut,
                    options: W2SceneTransitionCut.allCases.map { ($0, $0.displayName) }
                )

                fieldLabel("WHAT CHANGES FROM PREVIOUS BEAT?")
                smallEditor(text: $draft.changeFromPrevious, placeholder: "Visual progression vs previous beat…", height: 38)

                fieldLabel("[SPECIAL INSTRUCTIONS]")
                smallTextField(text: $draft.specialInstructions, placeholder: "Optional per-beat tokens")

                Divider().background(OmniTheme.borderSubtle)

                HStack {
                    Text("ASSEMBLED PROMPT")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.highlight)
                    Spacer()
                    if assembled.isOverridden {
                        W2PillBadge("OVERRIDDEN", color: OmniTheme.statusWarning)
                    }
                    Button {
                        w3Store.saveBeatSpec(draft, showConfirmation: false)
                        w3Store.copyPromptToPasteboard(for: beat)
                    } label: {
                        HStack(spacing: 4) {
                            OmniIcon(.copy, size: 9.5, color: .white)
                            Text("Copy")
                        }
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }

                VStack(alignment: .leading, spacing: 5) {
                    ForEach(assembled.blocks) { block in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(block.tag)
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.highlight)
                            Text(block.content)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(OmniTheme.textPrimary)
                                .textSelection(.enabled)
                        }
                    }
                }
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.75)))

                HStack {
                    fieldLabel("MANUAL OVERRIDE")
                    Spacer()
                    if assembled.isOverridden {
                        Button("Reset to Auto") {
                            draft.promptOverride = nil
                            w3Store.saveBeatSpec(draft)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(OmniTheme.highlight)
                        .pointingHandCursor()
                    }
                }
                smallEditor(
                    text: Binding(
                        get: { draft.promptOverride ?? "" },
                        set: { draft.promptOverride = $0.isEmpty ? nil : $0 }
                    ),
                    placeholder: "Optional override prompt…",
                    height: 54
                )
            }
        }
        .onChange(of: beat.id) { _, _ in
            draft = w3Store.beatSpec(for: beat)
        }
        .onChange(of: w3Store.beatSpecs) { _, _ in
            if let synced = w3Store.beatSpecsById[beat.id] {
                draft = synced
            }
        }
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
            .foregroundColor(OmniTheme.textMuted)
    }

    private func smallTextField(text: Binding<String>, placeholder: String) -> some View {
        TextField(placeholder, text: text)
            .textFieldStyle(.plain)
            .font(.system(size: 11))
            .foregroundColor(OmniTheme.textPrimary)
            .padding(6)
            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.75)))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
    }

    private func smallEditor(text: Binding<String>, placeholder: String, height: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            if text.wrappedValue.isEmpty {
                Text(placeholder)
                    .font(.system(size: 10.5))
                    .foregroundColor(OmniTheme.textMuted.opacity(0.65))
                    .padding(6)
            }
            TextEditor(text: text)
                .font(.system(size: 10.5))
                .foregroundColor(OmniTheme.textPrimary)
                .scrollContentBackground(.hidden)
                .padding(2)
        }
        .frame(height: height)
        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.75)))
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
    }
}

// MARK: - 5. Inspector Card: Chapter Length Guardrail (10-12p Std / 16p Max)

public struct W3ChapterGuardrailInspectorSection: View {
    @ObservedObject var w3Store: Workspace3Store
    @ObservedObject var w2Store: Workspace2Store
    public let chapter: StoryChapter
    public let placedCount: Int

    @State private var draft: W3ChapterGuardrail

    public init(
        w3Store: Workspace3Store,
        w2Store: Workspace2Store,
        chapter: StoryChapter,
        placedCount: Int
    ) {
        self.w3Store = w3Store
        self.w2Store = w2Store
        self.chapter = chapter
        self.placedCount = placedCount
        self._draft = State(initialValue: w3Store.guardrail(forChapterId: chapter.id))
    }

    public var body: some View {
        let diag = Workspace3GuardrailsEngine.assessChapter(
            chapter: chapter,
            placedCount: placedCount,
            guardrail: draft,
            config: w2Store.projectConfig
        )

        OmniCollapsibleCard(
            id: "w3.inspector.chapterGuardrail",
            title: "CHAPTER LENGTH GUARDRAIL",
            icon: .shield,
            iconColor: diag.severity == .standard ? OmniTheme.statusSuccess : OmniTheme.statusWarning,
            defaultExpanded: diag.severity != .standard,
            padding: 12,
            cornerRadius: 12,
            fillOpacity: 0.45,
            borderColor: diag.severity == .overMax ? OmniTheme.highlight.opacity(0.45) : OmniTheme.borderSubtle,
            titleColor: OmniTheme.textPrimary
        ) {
            Button("Save") {
                w3Store.saveChapterGuardrail(draft)
            }
            .buttonStyle(.plain)
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.burgundy))
            .pointingHandCursor()
        } content: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Effective: \(diag.effectivePageCount)p (\(placedCount) placed / \(chapter.targetPages) target)")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(OmniTheme.textPrimary)
                    Spacer()
                }

                if let msg = diag.message {
                    Text(msg)
                        .font(.system(size: 10.5))
                        .foregroundColor(diag.severity == .overMax ? OmniTheme.highlight : OmniTheme.statusWarning)
                }

                HStack {
                    Text("Standard")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                    Spacer()
                    OmniStepper(value: $draft.standardMaxPages, in: 4...24, step: 2, showsValue: true, valueText: "\(draft.standardMaxPages)p")
                }

                HStack {
                    Text("Max Warn")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                    Spacer()
                    OmniStepper(value: $draft.hardWarnMaxPages, in: draft.standardMaxPages...40, step: 2, showsValue: true, valueText: "\(draft.hardWarnMaxPages)p")
                }

                if diag.severity == .overMax {
                    TextField("Over-limit justification…", text: $draft.overLimitJustification)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(7)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.8))
                }
            }
        }
        .onChange(of: chapter.id) { _, _ in
            draft = w3Store.guardrail(forChapterId: chapter.id)
        }
    }
}

// MARK: - 6. Story Overview Status Card (Guardrails & T-14 Summary Across Real Chapters)

public struct W3OverviewGuardrailsCard: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    @ObservedObject var w3Store: Workspace3Store

    public init(vaultStore: VaultStore, navState: NavigationState, w3Store: Workspace3Store) {
        self.vaultStore = vaultStore
        self.navState = navState
        self.w3Store = w3Store
    }

    public var body: some View {
        let report = w3Store.guardrailsReport
        let includeW3Only = navState.isWorkspace3Enhanced
        let visibleBeatAlerts: [W3FlaggedBeatItem] = {
            if includeW3Only { return report.flaggedBeats }
            return report.flaggedBeats.compactMap { item in
                let filtered = item.warnings.filter { $0.id == "multi_char" || $0.id == "missing_spec" }
                return filtered.isEmpty ? nil : W3FlaggedBeatItem(beat: item.beat, chapter: item.chapter, warnings: filtered)
            }
        }()
        let hasAlerts = !report.overStandardChapters.isEmpty
            || !report.overMaxChapters.isEmpty
            || !visibleBeatAlerts.isEmpty
            || (includeW3Only && report.charactersMissingBaselineCount > 0)

        OmniCollapsibleCard(
            id: "w3.story.overview.guardrails",
            title: includeW3Only ? "WORKSPACE 3 BLUEPRINT SAFEGUARDS & T-14 GATE" : "PRODUCTION SAFEGUARDS & T-14 GATE",
            icon: .shield,
            iconColor: hasAlerts ? OmniTheme.statusWarning : OmniTheme.statusSuccess,
            defaultExpanded: true,
            padding: 14,
            cornerRadius: 13,
            fillOpacity: 0.55,
            borderColor: hasAlerts ? OmniTheme.statusWarning.opacity(0.38) : OmniTheme.statusSuccess.opacity(0.35),
            titleColor: OmniTheme.textPrimary
        ) {
            Button {
                vaultStore.publishOverviewMode = .schedule
                navState.openSubTab("publish.overview", in: .publish)
            } label: {
                W2PillBadge(report.tMinus14Status.headline, color: OmniTheme.highlight)
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .help(report.tMinus14Status.detail)
        } content: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    W2PillBadge("Over 12p: \(report.overStandardChapters.count)", color: report.overStandardChapters.isEmpty ? OmniTheme.statusSuccess : OmniTheme.statusWarning)
                    W2PillBadge("Over Max: \(report.overMaxChapters.count)", color: report.overMaxChapters.isEmpty ? OmniTheme.statusSuccess : OmniTheme.highlight)
                    W2PillBadge(">1 Char Beats: \(report.multiCharBeatCount)", color: report.multiCharBeatCount == 0 ? OmniTheme.textSecondary : OmniTheme.statusWarning)
                    if includeW3Only {
                        W2PillBadge("Complex BG: \(report.complexBgBeatCount)", color: report.complexBgBeatCount == 0 ? OmniTheme.textSecondary : OmniTheme.statusWarning)
                        W2PillBadge("Char Baselines Missing: \(report.charactersMissingBaselineCount)", color: report.charactersMissingBaselineCount == 0 ? OmniTheme.statusSuccess : OmniTheme.statusWarning)
                    } else {
                        W2PillBadge("Empty Beat Desc: \(report.missingSpecBeatCount)", color: report.missingSpecBeatCount == 0 ? OmniTheme.statusSuccess : OmniTheme.textSecondary)
                    }
                }

                let overChapters = report.overMaxChapters + report.overStandardChapters
                if !overChapters.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(overChapters.prefix(4)) { diag in
                            if let chapter = vaultStore.storyChapters.first(where: { $0.id == diag.chapterId }) {
                                Button {
                                    vaultStore.selectedChapterId = chapter.id
                                    vaultStore.selectedBeatId = vaultStore.beats(forChapterId: chapter.id).first?.id
                                    navState.openSubTab("story.chapters", in: .story)
                                } label: {
                                    HStack(spacing: 8) {
                                        Text(chapter.title)
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(OmniTheme.textPrimary)
                                            .lineLimit(1)
                                        Spacer()
                                        W2PillBadge(
                                            diag.severity == .overMax ? "Over Max (\(diag.effectivePageCount)p)" : ">12p (\(diag.effectivePageCount)p)",
                                            color: diag.severity == .overMax ? OmniTheme.highlight : OmniTheme.statusWarning
                                        )
                                        Image(systemName: "arrow.right.circle")
                                            .font(.system(size: 11))
                                            .foregroundColor(OmniTheme.highlight)
                                    }
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 6)
                                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.6)))
                                }
                                .buttonStyle(.plain)
                                .pointingHandCursor()
                            }
                        }
                    }
                }

                if !visibleBeatAlerts.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(visibleBeatAlerts.prefix(5)) { item in
                            Button {
                                vaultStore.selectedChapterId = item.chapter.id
                                vaultStore.selectedBeatId = item.beat.id
                                navState.openSubTab("story.chapters", in: .story)
                            } label: {
                                HStack(spacing: 8) {
                                    Text("\(item.chapter.title) › \(item.beat.title)")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(OmniTheme.textPrimary)
                                        .lineLimit(1)
                                    Spacer()
                                    ForEach(item.warnings.prefix(2)) { warn in
                                        W2PillBadge(warn.badgeLabel, color: warn.isElevated ? OmniTheme.statusWarning : OmniTheme.textMuted)
                                    }
                                    Image(systemName: "arrow.right.circle")
                                        .font(.system(size: 11))
                                        .foregroundColor(OmniTheme.highlight)
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.6)))
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                        }
                    }
                }
            }
        }
    }
}
