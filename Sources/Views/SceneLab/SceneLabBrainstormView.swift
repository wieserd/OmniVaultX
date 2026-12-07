import SwiftUI

public struct SceneLabBrainstormView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var slStore: SceneLabStore

    @State private var isEditingOriginalInput: Bool = false
    @State private var originalInputDraft: String = ""
    @State private var showProjectRulesEditor: Bool = false
    @State private var projectRulesDraft: String = ""

    @State private var quickFragmentText: String = ""
    @State private var quickFragmentType: SLElementType = .concept
    @State private var studioSubMode: String = "develop" // develop | skeleton | sequence

    public init(navState: NavigationState, slStore: SceneLabStore) {
        self.navState = navState
        self.slStore = slStore
    }

    public var body: some View {
        VStack(spacing: 10) {
            // Top Mode Strip: Develop & Branch | Scene Skeleton | Sequence Chain
            HStack(spacing: 12) {
                Text("STRUCTURE BUILDER · ENGINE 02")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(OmniTheme.textPrimary)

                OmniSegmentedPicker(
                    selection: $studioSubMode,
                    options: [
                        ("develop", "Develop & Branch"),
                        ("skeleton", "Scene Skeleton"),
                        ("sequence", "Sequence Chain")
                    ],
                    fontSize: 11,
                    compact: true
                )
                .frame(width: 340)

                Spacer()

                Button("🎲 Open Premise Roulette") {
                    navState.selectSLTab(.roulette)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(OmniTheme.highlight)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.burgundy.opacity(0.32)))
                .pointingHandCursor()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .obsidianGlassPanel(cornerRadius: 12, fillOpacity: 0.56)

            Group {
                switch studioSubMode {
                case "skeleton":
                    SceneLabSceneSkeletonBuilderView(navState: navState, slStore: slStore)
                case "sequence":
                    SceneLabSequenceChainBuilderView(navState: navState, slStore: slStore)
                default:
                    HStack(spacing: 12) {
                        // Left: Initial Input + Quick Entry + Branch Explorer
                        VStack(spacing: 0) {
                            originalInputSection
                            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
                            quickAddBar
                            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
                            branchFilterAndBreadcrumbs
                            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
                            elementsBranchList
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.56)

                        // Right: Generation Engine Controls & Suggestions
                        SceneLabGenerationPanel(navState: navState, slStore: slStore)
                            .frame(width: 400)
                            .frame(maxHeight: .infinity)
                            .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.56)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear { syncProjectDrafts() }
        .onChange(of: slStore.selectedProjectId) { _, _ in syncProjectDrafts() }
    }

    // MARK: - Original Input (Immutable unless explicitly edited)

    private var originalInputSection: some View {
        let project = slStore.selectedProject

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("ORIGINAL IDEAS")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textPrimary)

                Text(isEditingOriginalInput ? "UNLOCKED" : "PRESERVED VERBATIM")
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundColor(isEditingOriginalInput ? OmniTheme.statusWarning : Color(hex: "#38BDF8"))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill((isEditingOriginalInput ? OmniTheme.statusWarning : Color(hex: "#38BDF8")).opacity(0.15)))

                Spacer()

                Button(showProjectRulesEditor ? "Hide Rules" : "Rules") {
                    showProjectRulesEditor.toggle()
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(OmniTheme.textSecondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.6)))
                .pointingHandCursor()

                Button {
                    if isEditingOriginalInput, var proj = slStore.selectedProject {
                        proj.initialIdeas = originalInputDraft
                        slStore.updateProject(proj, silent: true)
                    } else {
                        originalInputDraft = slStore.selectedProject?.initialIdeas ?? ""
                    }
                    isEditingOriginalInput.toggle()
                } label: {
                    Text(isEditingOriginalInput ? "Lock & Save" : "Edit Original")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(isEditingOriginalInput ? .white : OmniTheme.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 6).fill(isEditingOriginalInput ? OmniTheme.burgundy.opacity(0.75) : OmniTheme.bgDeep.opacity(0.6)))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Button {
                    if isEditingOriginalInput, var proj = slStore.selectedProject {
                        proj.initialIdeas = originalInputDraft
                        slStore.updateProject(proj, silent: true)
                        isEditingOriginalInput = false
                    }
                    slStore.analyzeInitialIdeas()
                } label: {
                    HStack(spacing: 4) {
                        OmniIcon(.scan, size: 10.5, color: .white)
                        Text("Analyze Input")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4.5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }

            if isEditingOriginalInput {
                TextEditor(text: $originalInputDraft)
                    .font(.system(size: 12))
                    .foregroundColor(OmniTheme.textPrimary)
                    .scrollContentBackground(.hidden)
                    .frame(height: 84)
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.72)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.statusWarning.opacity(0.55), lineWidth: 0.9))
            } else {
                let raw = (project?.initialIdeas ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if raw.isEmpty {
                    HStack {
                        Text("No initial fragments yet. Click 'Edit Original' to paste a paragraph/list or add ideas directly below.")
                            .font(.system(size: 11.5))
                            .foregroundColor(OmniTheme.textMuted)
                        Spacer()
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.45)))
                } else {
                    Text(raw)
                        .font(.system(size: 12))
                        .foregroundColor(OmniTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .lineLimit(4)
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.48)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle.opacity(0.75), lineWidth: 0.8))
                }
            }

            if showProjectRulesEditor {
                VStack(alignment: .leading, spacing: 5) {
                    Text("PROJECT RULES & CONSTRAINTS")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                    HStack(spacing: 8) {
                        TextField("Optional rules (e.g. 'no magic', 'keep physical corridors consistent')…", text: $projectRulesDraft)
                            .textFieldStyle(.plain)
                            .font(.system(size: 11.5))
                            .foregroundColor(OmniTheme.textPrimary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.7)))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                            .onSubmit { saveRules() }
                        Button("Save Rules") { saveRules() }
                            .buttonStyle(.plain)
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5.5)
                            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.burgundy.opacity(0.85)))
                            .pointingHandCursor()
                    }
                }
            }

            if !slStore.lastAnalysisAmbiguities.isEmpty || !slStore.lastAnalysisMissingNotes.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(slStore.lastAnalysisAmbiguities + slStore.lastAnalysisMissingNotes, id: \.self) { note in
                        Text("• \(note)")
                            .font(.system(size: 10.5))
                            .foregroundColor(OmniTheme.statusWarning)
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(12)
        .background(OmniTheme.bgDeep.opacity(0.28))
    }

    // MARK: - Quick Fragment Entry

    private var quickAddBar: some View {
        HStack(spacing: 8) {
            Picker("Type", selection: $quickFragmentType) {
                ForEach(SLElementType.allCases) { t in
                    Text(t.displayName).tag(t)
                }
            }
            .labelsHidden()
            .frame(width: 122)

            TextField(
                slStore.focusedBranchRoot != nil
                    ? "Add child idea under '\(slStore.focusedBranchRoot!.name)'…"
                    : "Write any story fragment, character, room, or question…",
                text: $quickFragmentText
            )
            .textFieldStyle(.plain)
            .font(.system(size: 12))
            .foregroundColor(OmniTheme.textPrimary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6.5)
            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.75)))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
            .onSubmit { submitFragment() }

            Button("Add Idea") {
                submitFragment()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 11)
            .padding(.vertical, 6.5)
            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
            .pointingHandCursor()
            .disabled(quickFragmentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }

    // MARK: - Breadcrumbs & Filters

    private var branchFilterAndBreadcrumbs: some View {
        let crumbs = slStore.breadcrumbs(for: slStore.focusedBranchRootId)

        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Button("All Root Ideas") {
                    slStore.focusedBranchRootId = nil
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: crumbs.isEmpty ? .bold : .medium))
                .foregroundColor(crumbs.isEmpty ? OmniTheme.highlight : OmniTheme.textSecondary)
                .pointingHandCursor()

                ForEach(crumbs) { crumb in
                    Image(systemName: "chevron.right")
                        .font(.system(size: 8.5))
                        .foregroundColor(OmniTheme.textMuted)
                    Button(crumb.name) {
                        slStore.focusedBranchRootId = crumb.id
                        slStore.selectedElementId = crumb.id
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: crumb.id == crumbs.last?.id ? .bold : .medium))
                    .foregroundColor(crumb.id == crumbs.last?.id ? OmniTheme.highlight : OmniTheme.textSecondary)
                    .lineLimit(1)
                    .pointingHandCursor()
                }

                Spacer()

                if slStore.focusedBranchRootId != nil {
                    Button("↑ Up One Level") {
                        slStore.focusedBranchRootId = slStore.focusedBranchRoot?.parentId
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(OmniTheme.textSecondary)
                    .pointingHandCursor()
                }
            }

            HStack(spacing: 6) {
                statusFilterChip("All", status: nil)
                statusFilterChip("Accepted", status: .accepted)
                statusFilterChip("Unresolved", status: .unresolved)
                statusFilterChip("Locked", status: .locked)
                statusFilterChip("Rejected", status: .rejected)

                Spacer()

                Menu {
                    Button("All Types") { slStore.filterType = nil }
                    Divider()
                    ForEach(SLElementType.allCases) { t in
                        Button(t.displayName) { slStore.filterType = t }
                    }
                } label: {
                    Text(slStore.filterType?.displayName ?? "All Types")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(OmniTheme.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.6)))
                }
                .menuStyle(.borderlessButton)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(OmniTheme.bgCard.opacity(0.32))
    }

    private func statusFilterChip(_ label: String, status: SLBranchStatus?) -> some View {
        let isSelected = slStore.filterStatus == status
        return Button(label) {
            slStore.filterStatus = status
        }
        .buttonStyle(.plain)
        .font(.system(size: 10, weight: isSelected ? .bold : .medium))
        .foregroundColor(isSelected ? .white : OmniTheme.textSecondary)
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(RoundedRectangle(cornerRadius: 6).fill(isSelected ? OmniTheme.burgundy.opacity(0.75) : OmniTheme.bgDeep.opacity(0.55)))
        .pointingHandCursor()
    }

    // MARK: - Elements & Branch Cards

    private var elementsBranchList: some View {
        let filtered = filteredElements

        return Group {
            if filtered.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Text(slStore.elements.isEmpty ? "No Story Elements Yet" : "No Matching Branches")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)
                    Text(slStore.elements.isEmpty
                         ? "Enter initial fragments above and click Analyze Input, or add single ideas anytime."
                         : "Try clearing a filter or stepping back up the breadcrumb bar.")
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textMuted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 340)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(filtered) { element in
                            SceneLabElementBranchCard(slStore: slStore, element: element)
                        }
                    }
                    .padding(12)
                }
            }
        }
    }

    private var filteredElements: [SLStoryElement] {
        let query = slStore.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let focusId = slStore.focusedBranchRootId

        return slStore.elements.filter { el in
            if let focusId, query.isEmpty {
                if el.parentId != focusId { return false }
            } else if focusId == nil && query.isEmpty && slStore.filterStatus == nil && slStore.filterType == nil {
                // Show roots and up to depth 1 clearly, or all top-level items when no search active
                if let pid = el.parentId, slStore.elements.contains(where: { $0.id == pid && $0.parentId != nil }) {
                    return false
                }
            }

            if let fStatus = slStore.filterStatus {
                if el.status != fStatus { return false }
            } else if el.status == .rejected {
                // Hide rejected items by default unless explicitly filtered
                return false
            }

            if let fType = slStore.filterType, el.type != fType {
                return false
            }

            if !query.isEmpty {
                let haystack = "\(el.name) \(el.description) \(el.notes) \(el.tags.joined(separator: " "))".lowercased()
                if !haystack.contains(query) { return false }
            }
            return true
        }
    }

    private func submitFragment() {
        let trimmed = quickFragmentText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        _ = slStore.addManualElement(
            name: trimmed,
            type: quickFragmentType,
            parentId: slStore.focusedBranchRootId,
            status: .unresolved
        )
        quickFragmentText = ""
    }

    private func saveRules() {
        guard var project = slStore.selectedProject else { return }
        project.projectRules = projectRulesDraft
        slStore.updateProject(project, silent: false)
    }

    private func syncProjectDrafts() {
        originalInputDraft = slStore.selectedProject?.initialIdeas ?? ""
        projectRulesDraft = slStore.selectedProject?.projectRules ?? ""
        isEditingOriginalInput = false
    }
}

// MARK: - Element / Branch Card

private struct SceneLabElementBranchCard: View {
    @ObservedObject var slStore: SceneLabStore
    let element: SLStoryElement

    var body: some View {
        let isSelected = slStore.selectedElementId == element.id
        let isChild = element.parentId != nil && slStore.focusedBranchRootId == nil
        let childCount = slStore.childCount(of: element.id)

        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 7) {
                Image(systemName: element.type.sfSymbol)
                    .font(.system(size: 11))
                    .foregroundColor(Color(hex: element.type.colorHex))

                Text(element.name)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(OmniTheme.textPrimary)
                    .lineLimit(2)

                Spacer()

                Text(element.type.displayName)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(Color(hex: element.type.colorHex))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color(hex: element.type.colorHex).opacity(0.14)))

                Text(element.source.badgeLabel)
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundColor(Color(hex: element.source.colorHex))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color(hex: element.source.colorHex).opacity(0.14)))

                Text(element.status.displayName)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(Color(hex: element.status.colorHex))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color(hex: element.status.colorHex).opacity(0.16)))
            }

            if !element.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(element.description)
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textSecondary)
                    .lineLimit(3)
            }

            HStack(spacing: 6) {
                if element.status != .accepted && element.status != .locked {
                    smallActionChip("Accept", tint: OmniTheme.statusSuccess) {
                        slStore.setElementStatus(element, status: .accepted)
                    }
                }
                if element.status != .rejected {
                    smallActionChip("Reject", tint: OmniTheme.crimson) {
                        slStore.setElementStatus(element, status: .rejected)
                    }
                } else {
                    smallActionChip("Restore", tint: OmniTheme.textSecondary) {
                        slStore.setElementStatus(element, status: .unresolved)
                    }
                }

                smallActionChip(element.isInOutline ? "In Outline ✓" : "+ Outline", tint: element.isInOutline ? Color(hex: "#38BDF8") : OmniTheme.textSecondary) {
                    slStore.toggleElementInOutline(element)
                }

                smallActionChip("Expand ✨", tint: OmniTheme.highlight) {
                    slStore.generateSuggestions(for: element)
                }

                Spacer()

                if childCount > 0 {
                    Button("Branches (\(childCount)) →") {
                        slStore.focusedBranchRootId = element.id
                        slStore.selectedElementId = element.id
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(OmniTheme.highlight)
                    .pointingHandCursor()
                }
            }
        }
        .padding(10)
        .padding(.leading, isChild ? 12 : 0)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(isSelected ? OmniTheme.burgundy.opacity(0.32) : OmniTheme.bgDeep.opacity(0.5))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(isSelected ? OmniTheme.highlight.opacity(0.6) : OmniTheme.borderSubtle, lineWidth: isSelected ? 1.2 : 0.8)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            slStore.selectedElementId = element.id
        }
    }

    private func smallActionChip(_ title: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.plain)
            .font(.system(size: 10, weight: .semibold))
            .foregroundColor(tint)
            .padding(.horizontal, 7)
            .padding(.vertical, 3.5)
            .background(RoundedRectangle(cornerRadius: 5).fill(tint.opacity(0.12)))
            .pointingHandCursor()
    }
}

// MARK: - Generation Controls & Suggestions Panel

private struct SceneLabGenerationPanel: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var slStore: SceneLabStore

    @State private var showTuningSliders: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Text("GENERATION ENGINE")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.3)
                        .foregroundColor(OmniTheme.textPrimary)

                    Spacer()

                    Text("LOCAL OFFLINE RULES")
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.statusSuccess)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(OmniTheme.statusSuccess.opacity(0.15)))
                }

                // Target indicator
                HStack(spacing: 6) {
                    Text("Target:")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(OmniTheme.textMuted)
                    Text(slStore.selectedElement?.name ?? "Entire Project (\(slStore.selectedProject?.title ?? ""))")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(OmniTheme.highlight)
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.6)))

                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("EXPANSION MODE")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)
                        Picker("Mode", selection: $slStore.generationMode) {
                            ForEach(SLGenerationMode.allCases) { mode in
                                Text(mode.displayName).tag(mode)
                            }
                        }
                        .labelsHidden()
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text("PRESET")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)
                        Picker("Preset", selection: Binding(
                            get: { slStore.generationControls.preset },
                            set: { slStore.generationControls.applyPreset($0) }
                        )) {
                            ForEach(SLGenerationPreset.allCases) { preset in
                                Text(preset.displayName).tag(preset)
                            }
                        }
                        .labelsHidden()
                    }
                }

                Text(slStore.generationMode.shortPromptHint)
                    .font(.system(size: 10.5))
                    .foregroundColor(OmniTheme.textMuted)

                HStack(spacing: 8) {
                    Stepper("Count: \(slStore.generationControls.suggestionCount)", value: $slStore.generationControls.suggestionCount, in: 2...8)
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(OmniTheme.textSecondary)

                    Spacer()

                    Button(showTuningSliders ? "Hide Weights" : "Tuning") {
                        showTuningSliders.toggle()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(OmniTheme.textSecondary)
                    .pointingHandCursor()
                }

                if showTuningSliders {
                    VStack(spacing: 4) {
                        tuningSlider("Creativity", value: $slStore.generationControls.creativity)
                        tuningSlider("Coherence", value: $slStore.generationControls.coherence)
                        tuningSlider("Novelty", value: $slStore.generationControls.novelty)
                        tuningSlider("Relevance", value: $slStore.generationControls.relevance)
                        tuningSlider("Conflict", value: $slStore.generationControls.conflictWeight)
                        tuningSlider("Darkness", value: $slStore.generationControls.darkness)
                        Toggle("Adult Themes", isOn: $slStore.generationControls.adultThemesEnabled)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 10.5))
                            .foregroundColor(OmniTheme.textSecondary)
                    }
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.48)))
                }

                Button {
                    slStore.generateSuggestions()
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.sparkle, size: 12, color: .white)
                        Text(slStore.isGenerating ? "Generating…" : "Generate Suggestions")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .disabled(slStore.isGenerating)
            }
            .padding(12)
            .background(OmniTheme.bgDeep.opacity(0.28))

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            // Suggestions Feed
            if slStore.suggestions.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Text("No Active Suggestions")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)
                    Text("Pick an element or mode and click Generate Suggestions. Accepted ideas become story branches; rejected ideas stay suppressed.")
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textMuted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                    Spacer()
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 9) {
                        ForEach(slStore.suggestions) { candidate in
                            SceneLabSuggestionCard(slStore: slStore, candidate: candidate)
                        }
                    }
                    .padding(12)
                }
            }
        }
    }

    private func tuningSlider(_ label: String, value: Binding<Double>) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
                .frame(width: 70, alignment: .leading)
            Slider(value: value, in: 0...1)
            Text(String(format: "%.0f%%", value.wrappedValue * 100))
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(OmniTheme.textSecondary)
                .frame(width: 34, alignment: .trailing)
        }
    }
}

private struct SceneLabSuggestionCard: View {
    @ObservedObject var slStore: SceneLabStore
    let candidate: SLSuggestionCandidate

    @State private var isEditing: Bool = false
    @State private var titleDraft: String
    @State private var detailDraft: String

    init(slStore: SceneLabStore, candidate: SLSuggestionCandidate) {
        self.slStore = slStore
        self.candidate = candidate
        _titleDraft = State(initialValue: candidate.title)
        _detailDraft = State(initialValue: candidate.detail)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Text(candidate.category.rawValue.uppercased())
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundColor(Color(hex: "#A855F7"))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color(hex: "#A855F7").opacity(0.16)))

                Text(candidate.suggestedType.displayName)
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundColor(Color(hex: candidate.suggestedType.colorHex))

                Spacer()

                Text(String(format: "Score %.2f", candidate.totalScore))
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
            }

            if isEditing {
                TextField("Title", text: $titleDraft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.75)))
                TextEditor(text: $detailDraft)
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textSecondary)
                    .scrollContentBackground(.hidden)
                    .frame(height: 58)
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.75)))
            } else {
                Text(candidate.title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(OmniTheme.textPrimary)

                Text(candidate.detail)
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textSecondary)
            }

            Text(candidate.rationale)
                .font(.system(size: 9.5, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)

            HStack(spacing: 6) {
                Button("Accept") {
                    slStore.acceptSuggestion(
                        candidate,
                        customTitle: isEditing ? titleDraft : nil,
                        customDetail: isEditing ? detailDraft : nil,
                        addToOutline: false
                    )
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.statusSuccess.opacity(0.8)))
                .pointingHandCursor()

                Button("+ Outline") {
                    slStore.acceptSuggestion(
                        candidate,
                        customTitle: isEditing ? titleDraft : nil,
                        customDetail: isEditing ? detailDraft : nil,
                        addToOutline: true
                    )
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(Color(hex: "#38BDF8"))
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color(hex: "#38BDF8").opacity(0.15)))
                .pointingHandCursor()

                Button("Expand") {
                    slStore.acceptSuggestion(
                        candidate,
                        customTitle: isEditing ? titleDraft : nil,
                        customDetail: isEditing ? detailDraft : nil,
                        addToOutline: false,
                        expandImmediately: true
                    )
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(OmniTheme.highlight)
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.burgundy.opacity(0.35)))
                .pointingHandCursor()

                Button(isEditing ? "Preview" : "Edit") {
                    isEditing.toggle()
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(OmniTheme.textSecondary)
                .pointingHandCursor()

                Menu("Refine") {
                    ForEach(SLCardRefinementAction.allCases) { act in
                        Button(act.rawValue) {
                            slStore.refineSuggestionCandidate(candidate, action: act)
                        }
                    }
                    Divider()
                    Button("Copy Text") {
                        slStore.copySuggestionToClipboard(candidate)
                    }
                }
                .menuStyle(.borderlessButton)
                .font(.system(size: 10, weight: .semibold))

                Spacer()

                Button("Reject") {
                    slStore.rejectSuggestion(candidate)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(OmniTheme.crimson)
                .pointingHandCursor()
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.bgDeep.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
    }
}

// MARK: - Scene Skeleton Builder (Engine 02 Section 13)

private struct SceneLabSceneSkeletonBuilderView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var slStore: SceneLabStore

    @State private var customFocusInput: String = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text("SCENE SKELETON EXPANDER")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textPrimary)

                Picker("Beats", selection: $slStore.sceneSkeletonPreset) {
                    ForEach(SLSceneBeatPreset.allCases) { preset in
                        Text(preset.displayName).tag(preset)
                    }
                }
                .labelsHidden()
                .frame(width: 110)

                TextField("Optional focus scene / situation (or uses selected element)…", text: $customFocusInput)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5.5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.75)))

                Button("Generate Skeleton") {
                    slStore.generateSceneSkeleton(customInput: customFocusInput)
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                .pointingHandCursor()

                Button("Send Beats to Outline →") {
                    slStore.commitSceneSkeletonToOutline()
                    navState.selectSLTab(.outline)
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(OmniTheme.statusSuccess)
                .disabled(slStore.sceneSkeletonBeats.isEmpty)
            }
            .padding(12)
            .background(OmniTheme.bgDeep.opacity(0.32))

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            if slStore.sceneSkeletonBeats.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Text("Configurable Scene Beat Skeletons (3 / 5 / 7 / 9 Beats)")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)
                    Text("Builds an Entry → Objective → Action → Trigger → Reaction → Complication → Decision → Result → Exit skeleton from your selected element and pools.")
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textMuted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 460)
                    Spacer()
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(slStore.sceneSkeletonBeats) { beat in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 8) {
                                    Text("BEAT \(beat.beatNumber) · \(beat.roleLabel.uppercased())")
                                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                        .foregroundColor(OmniTheme.highlight)
                                    Spacer()
                                }
                                Text(beat.title)
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                Text(beat.summary)
                                    .font(.system(size: 11))
                                    .foregroundColor(OmniTheme.textSecondary)
                            }
                            .padding(11)
                            .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgDeep.opacity(0.5)))
                            .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                        }
                    }
                    .frame(maxWidth: 820)
                    .frame(maxWidth: .infinity)
                    .padding(14)
                }
            }
        }
        .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.56)
    }
}

// MARK: - 8-Step Sequence Chain Builder (Engine 02 Sections 9 & 14)

private struct SceneLabSequenceChainBuilderView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var slStore: SceneLabStore

    @State private var customFocusInput: String = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text("8-STEP CAUSAL SEQUENCE BUILDER")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textPrimary)

                TextField("Anchor event or scene fragment (optional)…", text: $customFocusInput)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5.5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.75)))

                Button("Build Chain") {
                    slStore.generateSequenceChain(customInput: customFocusInput)
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                .pointingHandCursor()

                Button("+ Transition") {
                    slStore.appendTransitionToSequence()
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(OmniTheme.textSecondary)
                .disabled(slStore.sequenceChainSteps.count < 2)

                Button("+ Ending") {
                    slStore.appendEndingToSequence()
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(OmniTheme.textSecondary)
                .disabled(slStore.sequenceChainSteps.isEmpty)

                Button("Send Chain to Outline →") {
                    slStore.commitSequenceChainToOutline()
                    navState.selectSLTab(.outline)
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(OmniTheme.statusSuccess)
                .disabled(slStore.sequenceChainSteps.isEmpty)
            }
            .padding(12)
            .background(OmniTheme.bgDeep.opacity(0.32))

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            if slStore.sequenceChainSteps.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Text("Input → Context → Trigger → Development → Conflict → Decision → Consequence → Next")
                        .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textPrimary)
                    Text("Generates an ordered causal chain anchored to your selected element and pools, ready to extend or push to the Outline.")
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textMuted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 480)
                    Spacer()
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(slStore.sequenceChainSteps) { step in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 8) {
                                    Text("\(step.stepOrder). \(step.stageLabel.uppercased())")
                                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                        .foregroundColor(Color(hex: step.suggestedType.colorHex))
                                    Text("[\(step.suggestedType.displayName)]")
                                        .font(.system(size: 9, design: .monospaced))
                                        .foregroundColor(OmniTheme.textMuted)
                                    Spacer()
                                }
                                Text(step.title)
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                Text(step.detail)
                                    .font(.system(size: 11))
                                    .foregroundColor(OmniTheme.textSecondary)
                            }
                            .padding(11)
                            .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgDeep.opacity(0.5)))
                            .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                        }
                    }
                    .frame(maxWidth: 820)
                    .frame(maxWidth: .infinity)
                    .padding(14)
                }
            }
        }
        .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.56)
    }
}
