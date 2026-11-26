import SwiftUI

// MARK: - 1. Hard-Blocked Template Requirements Checklist Sheet

public struct StoryTemplateBlockedSheet: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    let state: PendingTemplateValidationState

    @State private var newTagCategoryId: String = "custom"

    public init(
        vaultStore: VaultStore,
        navState: NavigationState,
        state: PendingTemplateValidationState
    ) {
        self.vaultStore = vaultStore
        self.navState = navState
        self.state = state
    }

    public var body: some View {
        let report = state.report

        VStack(spacing: 0) {
            // Header
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(OmniTheme.highlight)

                VStack(alignment: .leading, spacing: 2) {
                    Text("\(state.action.verbLabel.uppercased()) BLOCKED")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .tracking(1.3)
                        .foregroundColor(OmniTheme.highlight)
                    Text("'\(report.templateName)' cannot be imported or applied until all missing cast and tag requirements exist in this project.")
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textSecondary)
                }

                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if !report.characterResults.isEmpty {
                        requiredCastSection(report: report)
                    }

                    if !report.tagIssues.isEmpty {
                        unknownTagsSection(report: report)
                    }

                    if !report.ruleIssues.isEmpty {
                        ruleIssuesSection(report: report)
                    }
                }
                .padding(18)
            }

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            // Footer
            HStack(spacing: 10) {
                if report.missingOrInsufficientCount > 0 {
                    Button {
                        vaultStore.blockedTemplateValidation = nil
                        navState.openSubTab("characters.roster", in: .characters)
                    } label: {
                        HStack(spacing: 6) {
                            OmniIcon(.characters, size: 12, color: .white)
                            Text("Open Characters Roster")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }

                Spacer()

                Button("Close") {
                    vaultStore.blockedTemplateValidation = nil
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.7)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                .pointingHandCursor()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .frame(width: 640, height: 500)
        .background(OmniTheme.bgDeep)
    }

    private func requiredCastSection(report: StoryTemplateValidationReport) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("REQUIRED CAST (\(report.characterResults.count))")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(OmniTheme.textSecondary)
                Spacer()
                Text("\(report.matchedCharacterCount) matched · \(report.missingOrInsufficientCount) blocked")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(report.missingOrInsufficientCount > 0 ? OmniTheme.highlight : OmniTheme.statusSuccess)
            }

            VStack(spacing: 6) {
                ForEach(report.characterResults) { res in
                    let badge: (symbol: String, label: String, color: Color) = {
                        switch res.matchKind {
                        case .exactName, .exactSpecies:
                            return ("checkmark.circle.fill", "MATCHED", OmniTheme.statusSuccess)
                        case .ambiguous:
                            return ("questionmark.circle.fill", "PICK MATCH", OmniTheme.statusWarning)
                        case .missing:
                            return ("xmark.octagon.fill", "MISSING", OmniTheme.highlight)
                        case .insufficientDistinct:
                            return ("exclamationmark.octagon.fill", "CONFLICT", OmniTheme.highlight)
                        }
                    }()

                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: badge.symbol)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(badge.color)
                            .padding(.top, 1)

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(res.slot.displayLabel)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(OmniTheme.textPrimary)

                                if let role = res.slot.role, !role.isEmpty {
                                    Text(role)
                                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                        .foregroundColor(OmniTheme.textMuted)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(OmniTheme.bgDeep.opacity(0.75)))
                                }

                                Spacer()

                                Text(badge.label)
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundColor(badge.color)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(badge.color.opacity(0.16)))
                            }

                            Text(res.detail)
                                .font(.system(size: 11))
                                .foregroundColor(res.isBlockingError ? OmniTheme.textPrimary : OmniTheme.textSecondary)
                        }
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgCard.opacity(0.58)))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(badge.color.opacity(0.45), lineWidth: 0.9))
                }
            }
        }
    }

    private func unknownTagsSection(report: StoryTemplateValidationReport) -> some View {
        let uniqueMissingTags = Array(
            Dictionary(
                report.tagIssues.map { ($0.rawTagName.lowercased(), $0.rawTagName) },
                uniquingKeysWith: { first, _ in first }
            ).values
        ).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
        let assignableCategories = TagTaxonomy.categories.filter { $0.id != "combination" && $0.id != "workflow" }

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("UNKNOWN TAGS IN QUOTAS (\(report.tagIssues.count))")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(OmniTheme.highlight)
                Spacer()
                Text("\(uniqueMissingTags.count) unique missing")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
            }

            VStack(spacing: 6) {
                ForEach(report.tagIssues) { issue in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Image(systemName: "tag.slash.fill")
                                .font(.system(size: 12))
                                .foregroundColor(OmniTheme.highlight)
                            Text("'\(issue.rawTagName)'")
                                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textPrimary)
                            Text("in \(issue.scopeLabel)")
                                .font(.system(size: 10.5))
                                .foregroundColor(OmniTheme.textMuted)
                            Spacer()
                        }
                        if !issue.suggestions.isEmpty {
                            Text("Possible typo? Closest known tags: \(issue.suggestions.joined(separator: ", "))")
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(OmniTheme.statusWarning)
                        } else {
                            Text("Tag does not exist in the taxonomy or project tag library.")
                                .font(.system(size: 10.5))
                                .foregroundColor(OmniTheme.textSecondary)
                        }
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgCard.opacity(0.58)))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.9))
                }
            }

            // Comfort action: create intentional new tags in 1 click after checking suggestions
            HStack(spacing: 10) {
                Text("New tag category:")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(OmniTheme.textSecondary)

                Picker("", selection: $newTagCategoryId) {
                    ForEach(assignableCategories) { cat in
                        Text(cat.displayName).tag(cat.id)
                    }
                }
                .labelsHidden()
                .frame(width: 190)

                Spacer()

                Button {
                    if vaultStore.createMissingTemplateTagsAndRetry(for: state, categoryId: newTagCategoryId) {
                        navState.openSubTab("story.chapters", in: .story)
                    }
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.plus, size: 11, color: .white)
                        Text("Create \(uniqueMissingTags.count) Missing Tag(s) & Re-check")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.burgundy.opacity(0.92)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.highlight.opacity(0.65), lineWidth: 0.9))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgCard.opacity(0.42)))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
        }
    }

    private func ruleIssuesSection(report: StoryTemplateValidationReport) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("INVALID QUOTA DEFINITIONS (\(report.ruleIssues.count))")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(1.2)
                .foregroundColor(OmniTheme.highlight)

            VStack(spacing: 6) {
                ForEach(report.ruleIssues) { issue in
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundColor(OmniTheme.highlight)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(issue.scopeLabel)
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                            Text(issue.message)
                                .font(.system(size: 11))
                                .foregroundColor(OmniTheme.textPrimary)
                        }
                        Spacer()
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgCard.opacity(0.58)))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.9))
                }
            }
        }
    }
}

// MARK: - 2. Disambiguation Picker Sheet (Multiple Species Matches)

public struct StoryTemplateDisambiguationSheet: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    let state: PendingTemplateValidationState
    var onAppliedToStory: (() -> Void)? = nil

    @State private var selectedBySlotKey: [String: String] = [:]

    public init(
        vaultStore: VaultStore,
        navState: NavigationState,
        state: PendingTemplateValidationState,
        onAppliedToStory: (() -> Void)? = nil
    ) {
        self.vaultStore = vaultStore
        self.navState = navState
        self.state = state
        self.onAppliedToStory = onAppliedToStory

        var initial = state.report.autoCharacterMapping
        var usedCharIds = Set(initial.values)
        for res in state.report.characterResults where res.matchKind == .ambiguous {
            let key = res.slot.key.lowercased()
            if let firstUnused = res.candidates.first(where: { !usedCharIds.contains($0.id) }) {
                initial[key] = firstUnused.id
                usedCharIds.insert(firstUnused.id)
            } else if let fallback = res.candidates.first {
                initial[key] = fallback.id
            }
        }
        _selectedBySlotKey = State(initialValue: initial)
    }

    private var duplicateAssignedCharacterIds: Set<String> {
        let allSlotKeys = state.report.characterResults.map { $0.slot.key.lowercased() }
        var seen: Set<String> = []
        var dups: Set<String> = []
        for k in allSlotKeys {
            guard let cid = selectedBySlotKey[k], !cid.isEmpty else { continue }
            if !seen.insert(cid).inserted {
                dups.insert(cid)
            }
        }
        return dups
    }

    private var isMappingValidAndDistinct: Bool {
        let allSlotKeys = state.report.characterResults.map { $0.slot.key.lowercased() }
        guard duplicateAssignedCharacterIds.isEmpty else { return false }
        return allSlotKeys.allSatisfy { key in
            guard let cid = selectedBySlotKey[key] else { return false }
            return !cid.isEmpty
        }
    }

    public var body: some View {
        let ambiguousResults = state.report.characterResults.filter { $0.matchKind == .ambiguous }
        let autoResults = state.report.characterResults.filter(\.isResolved)

        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "person.2.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(OmniTheme.statusWarning)

                VStack(alignment: .leading, spacing: 2) {
                    Text("ASSIGN MATCHING PROJECT CHARACTERS")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .tracking(1.2)
                        .foregroundColor(OmniTheme.textPrimary)
                    Text("Multiple characters in your project match template roles in '\(state.report.templateName)'. Assign each role to a distinct character.")
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textSecondary)
                }

                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("NEEDS SELECTION (\(ambiguousResults.count))")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(1.1)
                            .foregroundColor(OmniTheme.statusWarning)

                        ForEach(ambiguousResults) { res in
                            let slotKey = res.slot.key.lowercased()
                            let chosenId = selectedBySlotKey[slotKey] ?? ""
                            let isDup = duplicateAssignedCharacterIds.contains(chosenId)

                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(res.slot.displayLabel)
                                        .font(.system(size: 12.5, weight: .bold))
                                        .foregroundColor(OmniTheme.textPrimary)
                                    if let role = res.slot.role, !role.isEmpty {
                                        Text(role)
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundColor(OmniTheme.textMuted)
                                    }
                                    if isDup {
                                        Text("Cannot assign the same character to two template roles.")
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundColor(OmniTheme.highlight)
                                    }
                                }

                                Spacer()

                                Picker("", selection: Binding(
                                    get: { selectedBySlotKey[slotKey] ?? res.candidates.first?.id ?? "" },
                                    set: { selectedBySlotKey[slotKey] = $0 }
                                )) {
                                    ForEach(res.candidates) { char in
                                        let speciesSuffix = char.species.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                            ? ""
                                            : " (\(char.species))"
                                        Text("\(char.name)\(speciesSuffix)").tag(char.id)
                                    }
                                }
                                .labelsHidden()
                                .frame(width: 220)
                            }
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgCard.opacity(0.6)))
                            .overlay(
                                RoundedRectangle(cornerRadius: 9)
                                    .stroke(isDup ? OmniTheme.highlight.opacity(0.7) : OmniTheme.statusWarning.opacity(0.45), lineWidth: 0.9)
                            )
                        }
                    }

                    if !autoResults.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("AUTO-MATCHED (\(autoResults.count))")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .tracking(1.1)
                                .foregroundColor(OmniTheme.statusSuccess)

                            ForEach(autoResults) { res in
                                HStack(spacing: 8) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 12))
                                        .foregroundColor(OmniTheme.statusSuccess)
                                    Text(res.slot.displayLabel)
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundColor(OmniTheme.textPrimary)
                                    Image(systemName: "arrow.right")
                                        .font(.system(size: 10))
                                        .foregroundColor(OmniTheme.textMuted)
                                    Text(res.matchedCharacter?.name ?? "—")
                                        .font(.system(size: 11.5, weight: .bold))
                                        .foregroundColor(OmniTheme.statusSuccess)
                                    Spacer()
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.4)))
                            }
                        }
                    }
                }
                .padding(18)
            }

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            HStack(spacing: 10) {
                Button("Cancel") {
                    vaultStore.disambiguationTemplateValidation = nil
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
                    let applied = vaultStore.completeDisambiguatedTemplateAction(state, manualMapping: selectedBySlotKey)
                    if applied {
                        onAppliedToStory?()
                        navState.openSubTab("story.chapters", in: .story)
                    }
                } label: {
                    HStack(spacing: 6) {
                        OmniIcon(.check, size: 11, color: .white)
                        Text("Confirm & \(state.action.verbLabel)")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(isMappingValidAndDistinct ? AnyShapeStyle(OmniTheme.redGradient) : AnyShapeStyle(OmniTheme.bgCard.opacity(0.5))))
                }
                .buttonStyle(.plain)
                .disabled(!isMappingValidAndDistinct)
                .opacity(isMappingValidAndDistinct ? 1.0 : 0.45)
                .pointingHandCursor()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .frame(width: 580, height: 470)
        .background(OmniTheme.bgDeep)
    }
}

// MARK: - 3. Existing Story Import Action Prompt (Replace / Append / Save Only)

public struct StoryTemplateImportActionSheet: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    let choice: PendingImportedTemplateChoice
    var onAppliedToStory: (() -> Void)? = nil

    public init(
        vaultStore: VaultStore,
        navState: NavigationState,
        choice: PendingImportedTemplateChoice,
        onAppliedToStory: (() -> Void)? = nil
    ) {
        self.vaultStore = vaultStore
        self.navState = navState
        self.choice = choice
        self.onAppliedToStory = onAppliedToStory
    }

    public var body: some View {
        let doc = choice.document
        let quotaCount = doc.totalQuotaRuleCount

        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                OmniIcon(.storyTemplate, size: 16, color: OmniTheme.highlight, hasGlow: true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("TEMPLATE IMPORTED & SAVED")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .tracking(1.2)
                        .foregroundColor(OmniTheme.statusSuccess)
                    Text(doc.template.name)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)
                }
                Spacer()
            }

            Text("This project already has chapters or placed pages. How would you like to use '\(doc.template.name)' (\(doc.sections.count) chapter(s), \(quotaCount) quota rule(s))?")
                .font(.system(size: 12))
                .foregroundColor(OmniTheme.textSecondary)

            VStack(spacing: 8) {
                Button {
                    if vaultStore.completeImportedTemplateChoice(choice, mode: .append) {
                        onAppliedToStory?()
                        navState.openSubTab("story.chapters", in: .story)
                    }
                } label: {
                    HStack {
                        OmniIcon(.plus, size: 12, color: .white)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Append to Current Story")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(.white)
                            Text("Adds new chapters & beats at the bottom, attaches chapter quotas, and sums story-wide quotas.")
                                .font(.system(size: 10.5))
                                .foregroundColor(.white.opacity(0.82))
                        }
                        Spacer()
                    }
                    .padding(11)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Button {
                    if vaultStore.completeImportedTemplateChoice(choice, mode: .replace) {
                        onAppliedToStory?()
                        navState.openSubTab("story.chapters", in: .story)
                    }
                } label: {
                    HStack {
                        OmniIcon(.refresh, size: 12, color: OmniTheme.statusWarning)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Replace Current Story")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(OmniTheme.textPrimary)
                            Text("Replaces existing chapters, beats, placements, and story quotas (Vault images stay intact).")
                                .font(.system(size: 10.5))
                                .foregroundColor(OmniTheme.textSecondary)
                        }
                        Spacer()
                    }
                    .padding(11)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgCard.opacity(0.75)))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.statusWarning.opacity(0.5), lineWidth: 0.9))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Button {
                    _ = vaultStore.completeImportedTemplateChoice(choice, mode: .saveOnly)
                } label: {
                    HStack {
                        OmniIcon(.check, size: 12, color: OmniTheme.textSecondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Keep in Gallery Only")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)
                            Text("Keep saved in Story → Templates without modifying the active Story.")
                                .font(.system(size: 10.5))
                                .foregroundColor(OmniTheme.textMuted)
                        }
                        Spacer()
                    }
                    .padding(11)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgCard.opacity(0.45)))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
        }
        .padding(18)
        .frame(width: 490)
        .background(OmniTheme.bgDeep)
    }
}
