import SwiftUI

public struct Workspace2InspectorView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var w2Store: Workspace2Store
    public let report: W2DiagnosticsReport

    public init(
        navState: NavigationState,
        vaultStore: VaultStore,
        w2Store: Workspace2Store,
        report: W2DiagnosticsReport
    ) {
        self.navState = navState
        self.vaultStore = vaultStore
        self.w2Store = w2Store
        self.report = report
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                OmniIcon(navState.w2ActiveTab.icon, size: 13, color: OmniTheme.highlight)
                Text(inspectorHeaderTitle)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textPrimary)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch navState.w2ActiveTab {
                    case .planner:
                        if let page = w2Store.selectedPage {
                            W2PageInspectorContent(vaultStore: vaultStore, w2Store: w2Store, page: page)
                        } else {
                            emptyInspectorNote("Select or create a page in the Planner to edit its scene variables and 7-block Prompt Builder.")
                        }
                    case .candidates:
                        W2CandidateInspectorContent(vaultStore: vaultStore, w2Store: w2Store)
                    case .characters:
                        W2CharacterInspectorContent(vaultStore: vaultStore, w2Store: w2Store)
                    case .dashboard, .qc:
                        W2SummaryInspectorContent(navState: navState, w2Store: w2Store, report: report)
                    case .settings:
                        EmptyView()
                    }
                }
                .padding(14)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.62)
    }

    private var inspectorHeaderTitle: String {
        switch navState.w2ActiveTab {
        case .planner: return "PAGE SPEC & PROMPT"
        case .candidates: return "CANDIDATE INSPECTOR"
        case .characters: return "CHARACTER BASELINE"
        case .dashboard: return "T-14 & PIPELINE"
        case .qc: return "SAFEGUARD SUMMARY"
        case .settings: return "SETTINGS"
        }
    }

    private func emptyInspectorNote(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11.5))
            .foregroundColor(OmniTheme.textSecondary)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(cornerRadius: 10)
    }
}

// MARK: - Planner Inspector (Page Spec + 7-Block Prompt Builder)

private struct W2PageInspectorContent: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var w2Store: Workspace2Store
    let page: W2Page

    @State private var draft: W2Page
    @State private var showSecondaryChars: Bool = false

    init(vaultStore: VaultStore, w2Store: Workspace2Store, page: W2Page) {
        self.vaultStore = vaultStore
        self.w2Store = w2Store
        self.page = page
        self._draft = State(initialValue: page)
    }

    var body: some View {
        let assembled = Workspace2PromptBuilder.build(
            page: draft,
            projectConfig: w2Store.projectConfig,
            primaryCharacterProfile: draft.primaryCharacterId.flatMap { w2Store.characterProfilesById[$0] },
            primaryCharacter: draft.primaryCharacterId.flatMap { vaultStore.charactersById[$0] },
            secondaryCharacterNames: draft.secondaryCharacterIds.compactMap { vaultStore.charactersById[$0]?.name }
        )
        let warnings = Workspace2DiagnosticsEngine.warnings(for: draft)

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("PAGE \(draft.pageNumber) · SPREAD \(draft.spreadNumber)")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.highlight)

                Spacer()

                Button("Save Spec") {
                    w2Store.updatePage(draft)
                    vaultStore.showToast("Saved Page \(draft.pageNumber) spec.")
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
                .pointingHandCursor()
            }

            if !warnings.isEmpty {
                FlowLayoutWarnings(warnings: warnings)
            }

            specFieldGroup {
                fieldLabel("PRIMARY CHARACTER (RECOMMENDED: 1)")
                OmniDropdownMenu(
                    selection: $draft.primaryCharacterId,
                    options: [OmniDropdownOption<String?>(nil, label: "None Selected")]
                        + vaultStore.characters.map { OmniDropdownOption<String?>($0.id, label: $0.name) },
                    placeholder: "Select Primary Character"
                )

                DisclosureGroup("Secondary Characters & Complexity Flags", isExpanded: $showSecondaryChars) {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(vaultStore.characters.filter { $0.id != draft.primaryCharacterId }) { char in
                            let isIncluded = draft.secondaryCharacterIds.contains(char.id)
                            Toggle(char.name, isOn: Binding(
                                get: { isIncluded },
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
                            .font(.system(size: 11))
                        }

                        Divider().background(OmniTheme.borderSubtle)

                        Toggle("Flag: >1 Character in Scene", isOn: $draft.hasMultipleCharactersFlag)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11))
                        Toggle("Flag: Recurring / Risk Props", isOn: $draft.hasPropsFlag)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11))
                        Toggle("Flag: Complex Background", isOn: $draft.complexBackgroundFlag)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11))
                        Toggle("Spread Splash Page", isOn: $draft.isSpreadSplash)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11))
                    }
                    .padding(.top, 6)
                }
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(OmniTheme.textSecondary)
            }

            specFieldGroup {
                fieldLabel("SCENE DESCRIPTION")
                multilineEditor(text: $draft.sceneDescription, placeholder: "What happens visually in this frame?", height: 58)

                fieldLabel("POSE & PHYSICAL ACTION")
                multilineEditor(text: $draft.poseAction, placeholder: "Stance, gesture, hand position, momentum…", height: 48)

                fieldLabel("EXPRESSION")
                TextField("e.g. tense jaw, narrowed eyes", text: $draft.expression)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(7)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                fieldLabel("CAMERA / COMPOSITION")
                TextField("e.g. low-angle medium close-up, off-center left", text: $draft.cameraShot)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(7)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
            }

            specFieldGroup {
                fieldLabel("BACKGROUND PREFERENCE")
                OmniDropdownMenu(
                    selection: $draft.backgroundPreference,
                    options: W2BackgroundPreference.allCases.map { ($0, $0.displayName) }
                )

                fieldLabel("TRANSITION CUT FROM PREVIOUS PAGE")
                OmniDropdownMenu(
                    selection: $draft.transitionCut,
                    options: W2SceneTransitionCut.allCases.map { ($0, $0.displayName) }
                )

                fieldLabel("WHAT CHANGES FROM PREVIOUS PAGE?")
                multilineEditor(text: $draft.changeFromPrevious, placeholder: "Mandatory visual progression vs Page \(max(1, draft.pageNumber - 1))…", height: 44)

                fieldLabel("STORY FOCUS / BEAT NOTE")
                TextField("Beat objective for this page", text: $draft.focusNote)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(7)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                fieldLabel("[SPECIAL INSTRUCTIONS] (OPTIONAL)")
                TextField("Additional per-page prompt constraints", text: $draft.specialInstructions)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(7)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
            }

            // Live 7-Block Prompt Builder Card
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    OmniIcon(.prompts, size: 12, color: OmniTheme.highlight)
                    Text("7-BLOCK PROMPT BUILDER")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textPrimary)
                    Spacer()
                    if assembled.isOverridden {
                        W2PillBadge("OVERRIDDEN", color: OmniTheme.statusWarning)
                    }
                    Button {
                        w2Store.updatePage(draft)
                        w2Store.copyPromptToPasteboard(for: draft)
                    } label: {
                        HStack(spacing: 4) {
                            OmniIcon(.copy, size: 10, color: .white)
                            Text("Copy")
                                .font(.system(size: 10.5, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }

                ForEach(assembled.blocks) { block in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(block.tag)
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.highlight)
                        Text(block.content)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(OmniTheme.textPrimary)
                            .textSelection(.enabled)
                    }
                    .padding(7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
                }

                HStack {
                    fieldLabel("MANUAL OVERRIDE (OPTIONAL)")
                    Spacer()
                    if assembled.isOverridden {
                        Button("Reset to Auto") {
                            draft.promptOverride = nil
                            w2Store.updatePage(draft)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(OmniTheme.highlight)
                        .pointingHandCursor()
                    }
                }

                multilineEditor(
                    text: Binding(
                        get: { draft.promptOverride ?? "" },
                        set: { draft.promptOverride = $0.isEmpty ? nil : $0 }
                    ),
                    placeholder: "Leave blank to use auto-generated 7-block prompt…",
                    height: 68
                )
            }
            .padding(11)
            .glassCard(cornerRadius: 11)
        }
        .onChange(of: page) { _, newValue in
            draft = newValue
        }
    }

    private func specFieldGroup<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            content()
        }
        .padding(10)
        .glassCard(cornerRadius: 10)
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 9, weight: .bold, design: .monospaced))
            .tracking(0.8)
            .foregroundColor(OmniTheme.textMuted)
    }

    private func multilineEditor(text: Binding<String>, placeholder: String, height: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            if text.wrappedValue.isEmpty {
                Text(placeholder)
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textMuted.opacity(0.65))
                    .padding(7)
            }
            TextEditor(text: text)
                .font(.system(size: 11))
                .foregroundColor(OmniTheme.textPrimary)
                .scrollContentBackground(.hidden)
                .padding(3)
        }
        .frame(height: height)
        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
    }
}

private struct FlowLayoutWarnings: View {
    let warnings: [W2PageWarning]

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                ForEach(warnings.prefix(3)) { warning in
                    W2PillBadge(
                        warning.badgeLabel,
                        color: warning.isElevated ? OmniTheme.statusWarning : OmniTheme.textSecondary,
                        icon: "exclamationmark.triangle.fill"
                    )
                    .help(warning.detail)
                }
            }
            if warnings.count > 3 {
                HStack(spacing: 5) {
                    ForEach(warnings.dropFirst(3)) { warning in
                        W2PillBadge(
                            warning.badgeLabel,
                            color: warning.isElevated ? OmniTheme.statusWarning : OmniTheme.textSecondary,
                            icon: "exclamationmark.triangle.fill"
                        )
                        .help(warning.detail)
                    }
                }
            }
        }
    }
}

// MARK: - Candidates Inspector

private struct W2CandidateInspectorContent: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var w2Store: Workspace2Store

    @State private var rejectionNoteDraft: String = ""
    @State private var notesDraft: String = ""

    var body: some View {
        if let candidate = w2Store.selectedCandidate {
            VStack(alignment: .leading, spacing: 12) {
                ComicPageThumbnailView(
                    cacheKey: "w2cand-\(candidate.id)",
                    fileURL: candidate.fileURL,
                    maxPixelSize: 560,
                    cornerRadius: 10
                )
                .frame(maxWidth: .infinity)
                .onTapGesture(count: 2) {
                    w2Store.openQuickLook(for: candidate)
                }

                HStack {
                    W2PillBadge("v\(candidate.versionNumber)", color: OmniTheme.highlight)
                    if candidate.isSelected {
                        W2PillBadge("SELECTED WINNER", color: OmniTheme.statusSuccess, icon: "checkmark.circle.fill")
                    } else if candidate.isRejected {
                        W2PillBadge("REJECTED", color: OmniTheme.crimson, icon: "xmark.circle.fill")
                    }
                    Spacer()
                    Button("QuickLook") {
                        w2Store.openQuickLook(for: candidate)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(OmniTheme.highlight)
                    .pointingHandCursor()
                }

                HStack(spacing: 8) {
                    Button {
                        w2Store.markCandidateAsSelected(candidate)
                    } label: {
                        Text(candidate.isSelected ? "Selected Winner" : "Set as Winner")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 7)
                                    .fill(candidate.isSelected ? AnyShapeStyle(OmniTheme.statusSuccess.opacity(0.7)) : AnyShapeStyle(OmniTheme.redGradient))
                            )
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()

                    Button {
                        w2Store.promoteCandidateToCharacterReference(candidate)
                    } label: {
                        Text("+ Char Ref")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }

                VStack(alignment: .leading, spacing: 6) {
                    metaRow("File", candidate.originalFilename)
                    metaRow("Dimensions", candidate.width > 0 ? "\(candidate.width) × \(candidate.height)" : "Unknown")
                    metaRow("Size", OmniFormatters.fileBytes(candidate.fileSize))
                    if !candidate.sha256.isEmpty {
                        metaRow("SHA-256", String(candidate.sha256.prefix(12)) + "…")
                    }
                    if let model = candidate.modelName, !model.isEmpty {
                        metaRow("Model", model)
                    }
                    if let seed = candidate.seed, !seed.isEmpty {
                        metaRow("Seed", seed)
                    }
                }
                .padding(10)
                .glassCard(cornerRadius: 10)

                VStack(alignment: .leading, spacing: 6) {
                    Text("REJECTION & REVIEW NOTES")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)

                    TextField("Why was this candidate rejected (optional)?", text: $rejectionNoteDraft)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(7)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                    HStack {
                        Button(candidate.isRejected ? "Clear Reject" : "Mark Rejected") {
                            w2Store.setCandidateRejection(
                                candidate,
                                isRejected: !candidate.isRejected,
                                note: rejectionNoteDraft
                            )
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(candidate.isRejected ? OmniTheme.statusSuccess : OmniTheme.crimson)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.75)))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                        .pointingHandCursor()

                        Spacer()

                        Button("Save Notes") {
                            w2Store.updateCandidateNotes(candidate, notes: notesDraft)
                            if candidate.isRejected {
                                w2Store.setCandidateRejection(candidate, isRejected: true, note: rejectionNoteDraft)
                            }
                            vaultStore.showToast("Saved candidate notes.")
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.burgundy))
                        .pointingHandCursor()
                    }

                    TextField("General notes on lighting, hands, framing…", text: $notesDraft)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(7)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                }
                .padding(10)
                .glassCard(cornerRadius: 10)

                if !candidate.promptUsed.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("CAPTURED PROMPT")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)
                        Text(candidate.promptUsed)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(OmniTheme.textSecondary)
                            .textSelection(.enabled)
                    }
                    .padding(10)
                    .glassCard(cornerRadius: 10)
                }
            }
            .onAppear {
                rejectionNoteDraft = candidate.rejectionNote
                notesDraft = candidate.notes
            }
            .onChange(of: candidate.id) { _, _ in
                rejectionNoteDraft = candidate.rejectionNote
                notesDraft = candidate.notes
            }
        } else {
            Text("Select or drop a candidate version to inspect resolution, seed, SHA-256, prompt, and winner status.")
                .font(.system(size: 11.5))
                .foregroundColor(OmniTheme.textSecondary)
                .padding(12)
                .glassCard(cornerRadius: 10)
        }
    }

    private func metaRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
            Spacer()
            Text(value)
                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                .foregroundColor(OmniTheme.textPrimary)
                .lineLimit(1)
        }
    }
}

// MARK: - Character Inspector

private struct W2CharacterInspectorContent: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var w2Store: Workspace2Store

    var body: some View {
        if let char = w2Store.selectedCharacter,
           let profile = w2Store.selectedCharacterProfile {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    if let pid = char.portraitAssetId, let asset = vaultStore.assetsById[pid] {
                        AsyncThumbnailView(cacheKey: asset.id, fileURL: asset.fileURL, maxPixelSize: 180)
                            .frame(width: 52, height: 52)
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                    } else {
                        RoundedRectangle(cornerRadius: 9)
                            .fill(OmniTheme.burgundy.opacity(0.4))
                            .frame(width: 52, height: 52)
                            .overlay(OmniIcon(.characters, size: 18, color: OmniTheme.highlight))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(char.name)
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(OmniTheme.textPrimary)
                        Text(char.role.isEmpty ? "Primary / Cast Member" : char.role)
                            .font(.system(size: 11))
                            .foregroundColor(OmniTheme.textSecondary)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("[CHARACTER BASE] PREVIEW")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.highlight)
                    Text(profile.promptBaseline.isEmpty ? "Missing Prompt Baseline — set visual traits in Characters view." : profile.promptBaseline)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(profile.promptBaseline.isEmpty ? OmniTheme.statusWarning : OmniTheme.textPrimary)
                        .textSelection(.enabled)
                }
                .padding(10)
                .glassCard(cornerRadius: 10)

                VStack(alignment: .leading, spacing: 6) {
                    Text("APPROVED REFERENCE SHEETS")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                    Text("\(profile.approvedReferenceAssetIds.count) approved reference sheet\(profile.approvedReferenceAssetIds.count == 1 ? "" : "s")")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(profile.approvedReferenceAssetIds.isEmpty ? OmniTheme.statusWarning : OmniTheme.statusSuccess)
                }
                .padding(10)
                .glassCard(cornerRadius: 10)
            }
        } else {
            Text("Create or select a character to inspect their prompt baseline and reference count.")
                .font(.system(size: 11.5))
                .foregroundColor(OmniTheme.textSecondary)
                .padding(12)
                .glassCard(cornerRadius: 10)
        }
    }
}

// MARK: - Dashboard / QC Summary Inspector

private struct W2SummaryInspectorContent: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var w2Store: Workspace2Store
    let report: W2DiagnosticsReport

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("T-14 PRODUCTION GATE")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
                Text(report.tMinus14Status.headline)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(OmniTheme.textPrimary)
                Text(report.tMinus14Status.detail)
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textSecondary)
            }
            .padding(11)
            .glassCard(cornerRadius: 10)

            VStack(alignment: .leading, spacing: 7) {
                Text("AUTOMATIC SAFEGUARDS")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)

                safeguardRow("Chapters > 12p Standard", count: report.overStandardChapterCount, tab: .planner)
                safeguardRow("Chapters > 16p Max", count: report.overMaxChapterCount, tab: .planner)
                safeguardRow("Missing Page Specs", count: report.missingSpecPages, tab: .planner)
                safeguardRow(">1 Character Pages", count: report.multiCharRiskPages, tab: .planner)
                safeguardRow("Complex BG Pages", count: report.complexBackgroundRiskPages, tab: .planner)
                safeguardRow("Missing Char Baselines", count: report.charactersMissingBaselineCount, tab: .characters)
            }
            .padding(11)
            .glassCard(cornerRadius: 10)
        }
    }

    private func safeguardRow(_ label: String, count: Int, tab: W2Tab) -> some View {
        Button {
            navState.selectW2Tab(tab)
        } label: {
            HStack {
                Text(label)
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textSecondary)
                Spacer()
                Text("\(count)")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(count > 0 ? OmniTheme.statusWarning : OmniTheme.statusSuccess)
            }
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }
}
