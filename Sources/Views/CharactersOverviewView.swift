import SwiftUI

public struct CharactersOverviewView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState

    @State private var showDefineQuotasModal: Bool = false

    private let leftCharColWidth: CGFloat = 196
    private let tagColWidth: CGFloat = 104

    public init(vaultStore: VaultStore, navState: NavigationState) {
        self.vaultStore = vaultStore
        self.navState = navState
    }

    public var body: some View {
        let report = vaultStore.characterQuotaOverviewReport

        VStack(spacing: 0) {
            headerBar(report: report)
            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            if vaultStore.characters.isEmpty {
                emptyNoCharactersState
            } else if report.totalQuotaRules == 0 {
                emptyNoQuotasState
            } else {
                switch vaultStore.characterOverviewActiveTab {
                case .allQuotas:
                    allQuotasView(report: report)
                case .category(let categoryId):
                    if let summary = report.categorySummary(categoryId: categoryId) {
                        categoryDetailView(summary: summary, report: report)
                    } else {
                        allQuotasView(report: report)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $showDefineQuotasModal) {
            let seedCat: String = {
                if case .category(let catId) = vaultStore.characterOverviewActiveTab {
                    return catId
                }
                return "pose"
            }()
            DefineCharacterQuotasModalView(
                vaultStore: vaultStore,
                initialCharacterId: vaultStore.selectedCharacterId,
                initialCategoryId: seedCat
            )
        }
    }

    // MARK: - Header Bar (Dynamic Mini Tabs + Scope Controls + Define Quotas)

    private func headerBar(report: CharacterQuotaOverviewReport) -> some View {
        HStack(spacing: 8) {
            OmniIcon(.storyboard, size: 14, color: OmniTheme.highlight, hasGlow: true)

            if report.totalQuotaRules > 0 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 2) {
                        miniTabButton(
                            title: "All Quotas (\(report.metQuotaRules)/\(report.totalQuotaRules))",
                            active: vaultStore.characterOverviewActiveTab == .allQuotas
                        ) {
                            withAnimation(.smooth(duration: 0.16)) {
                                vaultStore.characterOverviewActiveTab = .allQuotas
                            }
                        }

                        ForEach(report.activeCategories) { cat in
                            let isActive = vaultStore.characterOverviewActiveTab == .category(categoryId: cat.categoryId)
                            miniTabButton(
                                title: "\(cat.shortTabTitle) \(cat.metRuleCount)/\(cat.totalRuleCount)",
                                active: isActive,
                                isComplete: cat.totalMissingCount == 0
                            ) {
                                withAnimation(.smooth(duration: 0.16)) {
                                    vaultStore.characterOverviewActiveTab = .category(categoryId: cat.categoryId)
                                    vaultStore.characterOverviewSelection = .categorySummary(categoryId: cat.categoryId)
                                }
                            }
                        }
                    }
                    .padding(2)
                }
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.75)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
            } else {
                Text("CHARACTER QUOTAS OVERVIEW")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(OmniTheme.textSecondary)
                Spacer()
            }

            if report.totalQuotaRules > 0 {
                // Scope Segmented Switch
                HStack(spacing: 2) {
                    ForEach(CharacterQuotaCountScope.allCases) { scope in
                        let selected = vaultStore.characterQuotaCountScope == scope
                        Button {
                            vaultStore.characterQuotaCountScope = scope
                        } label: {
                            Text(scope.label)
                                .font(.system(size: 10, weight: selected ? .bold : .medium))
                                .foregroundColor(selected ? .white : OmniTheme.textSecondary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 4)
                                .background(RoundedRectangle(cornerRadius: 6).fill(selected ? OmniTheme.burgundy.opacity(0.85) : Color.clear))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }
                .padding(2)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))

                Button {
                    vaultStore.characterQuotaLeadOnly.toggle()
                } label: {
                    Text("Lead Only")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(vaultStore.characterQuotaLeadOnly ? .white : OmniTheme.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(vaultStore.characterQuotaLeadOnly ? OmniTheme.burgundy.opacity(0.75) : OmniTheme.bgDeep.opacity(0.6)))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(vaultStore.characterQuotaLeadOnly ? OmniTheme.highlight.opacity(0.55) : OmniTheme.borderSubtle, lineWidth: 0.9))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help("Toggle whether Co-Star appearances count toward character quotas")

                Button {
                    vaultStore.characterQuotaMissingOnly.toggle()
                } label: {
                    Text("Missing Only")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(vaultStore.characterQuotaMissingOnly ? .black : OmniTheme.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(vaultStore.characterQuotaMissingOnly ? OmniTheme.statusWarning : OmniTheme.bgDeep.opacity(0.6)))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                if case .category = vaultStore.characterOverviewActiveTab {
                    HStack(spacing: 2) {
                        ForEach(CharacterQuotaLayoutMode.allCases) { mode in
                            let active = vaultStore.characterQuotaLayoutMode == mode
                            Button {
                                vaultStore.characterQuotaLayoutMode = mode
                            } label: {
                                Text(mode.label)
                                    .font(.system(size: 10, weight: active ? .bold : .medium))
                                    .foregroundColor(active ? .white : OmniTheme.textSecondary)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 4)
                                    .background(RoundedRectangle(cornerRadius: 6).fill(active ? OmniTheme.burgundy.opacity(0.8) : Color.clear))
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                        }
                    }
                    .padding(2)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                }

                Menu {
                    Button("Copy Missing Shot List") {
                        vaultStore.copyCharacterMissingQuotaShotList()
                    }
                    Button("Export Quota Report (.md)…") {
                        vaultStore.exportCharacterQuotaReportMarkdown()
                    }
                } label: {
                    HStack(spacing: 4) {
                        OmniIcon(.externalLink, size: 10.5, color: OmniTheme.textPrimary)
                        Text("Export")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .pointingHandCursor()
            }

            if !vaultStore.characters.isEmpty {
                Button {
                    showDefineQuotasModal = true
                } label: {
                    HStack(spacing: 5) {
                        OmniIcon(.plus, size: 10.5, color: .white)
                        Text("Define Quotas")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func miniTabButton(
        title: String,
        active: Bool,
        isComplete: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 10.5, weight: active ? .bold : .semibold))
                    .foregroundColor(active ? .white : OmniTheme.textSecondary)
                if isComplete {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 9))
                        .foregroundColor(active ? .white : OmniTheme.statusSuccess)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 6).fill(active ? OmniTheme.highlight.opacity(0.85) : Color.clear))
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    // MARK: - All Quotas Summary View

    private func allQuotasView(report: CharacterQuotaOverviewReport) -> some View {
        let pct = Int(round(report.overallFulfillmentPercent))
        let pctColor: Color = report.totalMissingCount == 0
            ? OmniTheme.statusSuccess
            : (pct >= 60 ? OmniTheme.statusWarning : OmniTheme.highlight)

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Overall Banner
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("OVERALL QUOTA FULFILLMENT")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .tracking(1.1)
                            .foregroundColor(OmniTheme.textMuted)
                        Text("\(pct)%")
                            .font(.system(size: 30, weight: .heavy, design: .monospaced))
                            .foregroundColor(pctColor)
                        Text("\(report.metQuotaRules)/\(report.totalQuotaRules) rules met")
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(OmniTheme.textSecondary)
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 11).fill(OmniTheme.bgCard.opacity(0.65)))
                    .overlay(RoundedRectangle(cornerRadius: 11).stroke(pctColor.opacity(0.45), lineWidth: 0.9))

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            summaryPill(label: "FULFILLED", value: "\(report.totalFulfilledCappedCount)/\(report.totalRequiredCount) pages", tint: OmniTheme.statusSuccess)
                            summaryPill(label: "MISSING", value: "\(report.totalMissingCount) needed", tint: report.totalMissingCount > 0 ? OmniTheme.statusWarning : OmniTheme.statusSuccess)
                            summaryPill(label: "ACTIVE CATEGORIES", value: "\(report.activeCategories.count)", tint: OmniTheme.highlight)
                            summaryPill(label: "SCOPE", value: "\(report.scope.label)\(report.leadOnly ? " · Lead" : "")", tint: OmniTheme.textPrimary)
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(OmniTheme.bgCard.opacity(0.7))
                                Capsule()
                                    .fill(pctColor)
                                    .frame(width: max(report.totalFulfilledCappedCount > 0 ? 6 : 0, geo.size.width * CGFloat(report.overallFulfillmentPercent / 100.0)))
                            }
                        }
                        .frame(height: 8)
                    }
                    Spacer()
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 13).fill(OmniTheme.bgDeep.opacity(0.55)))
                .overlay(RoundedRectangle(cornerRadius: 13).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))

                // Active Category Cards
                VStack(alignment: .leading, spacing: 10) {
                    Text("ACTIVE QUOTA CATEGORIES (\(report.activeCategories.count))")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.2)
                        .foregroundColor(OmniTheme.textSecondary)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 220, maximum: 320), spacing: 10)], spacing: 10) {
                        ForEach(report.activeCategories) { cat in
                            let tint: Color = cat.totalMissingCount == 0
                                ? OmniTheme.statusSuccess
                                : (cat.fulfillmentPercent >= 50 ? OmniTheme.statusWarning : OmniTheme.highlight)

                            Button {
                                withAnimation(.smooth(duration: 0.16)) {
                                    vaultStore.characterOverviewActiveTab = .category(categoryId: cat.categoryId)
                                    vaultStore.characterOverviewSelection = .categorySummary(categoryId: cat.categoryId)
                                }
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(cat.displayName)
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundColor(OmniTheme.textPrimary)
                                        Spacer()
                                        Text(String(format: "%.0f%%", cat.fulfillmentPercent))
                                            .font(.system(size: 12, weight: .heavy, design: .monospaced))
                                            .foregroundColor(tint)
                                    }

                                    GeometryReader { geo in
                                        ZStack(alignment: .leading) {
                                            Capsule().fill(OmniTheme.bgDeep.opacity(0.8))
                                            Capsule()
                                                .fill(tint)
                                                .frame(width: max(cat.totalFulfilledCappedCount > 0 ? 4 : 0, geo.size.width * CGFloat(cat.fulfillmentPercent / 100.0)))
                                        }
                                    }
                                    .frame(height: 6)

                                    HStack {
                                        Text("\(cat.metRuleCount)/\(cat.totalRuleCount) met · \(cat.tagNames.count) tag(s)")
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundColor(OmniTheme.textSecondary)
                                        Spacer()
                                        if cat.totalMissingCount > 0 {
                                            Text("-\(cat.totalMissingCount)")
                                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                                .foregroundColor(OmniTheme.statusWarning)
                                        }
                                    }
                                }
                                .padding(11)
                                .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.bgCard.opacity(0.48)))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(tint.opacity(0.35), lineWidth: 0.9))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                        }
                    }
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 13).fill(OmniTheme.bgDeep.opacity(0.5)))
                .overlay(RoundedRectangle(cornerRadius: 13).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))

                // By Character Fulfillment Table
                VStack(alignment: .leading, spacing: 10) {
                    Text("CAST FULFILLMENT BREAKDOWN")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.2)
                        .foregroundColor(OmniTheme.textSecondary)

                    let rollups = vaultStore.characterQuotaMissingOnly
                        ? report.characterRollups.filter { $0.totalMissingCount > 0 }
                        : report.characterRollups

                    if rollups.isEmpty {
                        Text("No unmet quotas for any character under current filters.")
                            .font(.system(size: 11.5))
                            .foregroundColor(OmniTheme.statusSuccess)
                    } else {
                        VStack(spacing: 6) {
                            ForEach(rollups) { rollup in
                                characterRollupRow(rollup)
                            }
                        }
                    }
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 13).fill(OmniTheme.bgDeep.opacity(0.5)))
                .overlay(RoundedRectangle(cornerRadius: 13).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
            }
            .padding(16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func summaryPill(label: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
            Text(value)
                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                .foregroundColor(tint)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.5)))
    }

    private func characterRollupRow(_ rollup: CharacterQuotaCharacterRollup) -> some View {
        let selected = vaultStore.characterOverviewSelection == .characterSummary(characterId: rollup.character.id)
        let portrait = rollup.character.portraitAssetId.flatMap { vaultStore.asset(forId: $0) }
        let tint: Color = rollup.totalRuleCount == 0
            ? OmniTheme.textMuted
            : (rollup.totalMissingCount == 0 ? OmniTheme.statusSuccess : (rollup.fulfillmentPercent >= 50 ? OmniTheme.statusWarning : OmniTheme.highlight))

        return Button {
            vaultStore.characterOverviewSelection = .characterSummary(characterId: rollup.character.id)
        } label: {
            HStack(spacing: 10) {
                if let portrait {
                    AsyncThumbnailView(cacheKey: portrait.id, fileURL: portrait.fileURL, maxPixelSize: 120)
                        .frame(width: 32, height: 32)
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                } else {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(OmniTheme.burgundy.opacity(0.5))
                        .frame(width: 32, height: 32)
                        .overlay(
                            Text(String(rollup.character.name.prefix(1)).uppercased())
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(OmniTheme.highlight)
                        )
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(rollup.character.name)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)
                    Text(rollup.totalRuleCount == 0 ? "No quotas defined · \(rollup.totalScopedAssets) scoped asset(s)" : "\(rollup.metRuleCount)/\(rollup.totalRuleCount) quotas met · \(rollup.totalScopedAssets) scoped")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                }
                .frame(width: 210, alignment: .leading)

                if rollup.totalRuleCount > 0 {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(OmniTheme.bgDeep.opacity(0.85))
                            Capsule()
                                .fill(tint)
                                .frame(width: max(rollup.totalFulfilledCappedCount > 0 ? 4 : 0, geo.size.width * CGFloat(rollup.fulfillmentPercent / 100.0)))
                        }
                    }
                    .frame(height: 7)

                    Text(String(format: "%.0f%%", rollup.fulfillmentPercent))
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(tint)
                        .frame(width: 44, alignment: .trailing)

                    Text(rollup.totalMissingCount > 0 ? "Need \(rollup.totalMissingCount)" : "Complete ✓")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundColor(tint)
                        .frame(width: 82, alignment: .trailing)
                } else {
                    Spacer()
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 9).fill(selected ? OmniTheme.burgundy.opacity(0.32) : OmniTheme.bgCard.opacity(0.42)))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(selected ? OmniTheme.highlight : OmniTheme.borderSubtle, lineWidth: selected ? 1.4 : 0.8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    // MARK: - Category Mini-Tab View (Matrix or Cards)

    private func categoryDetailView(
        summary: CharacterQuotaCategorySummary,
        report: CharacterQuotaOverviewReport
    ) -> some View {
        let missingOnly = vaultStore.characterQuotaMissingOnly

        let visibleTags: [String] = missingOnly
            ? summary.tagNames.filter { tagName in
                summary.statuses.contains { $0.tagName.caseInsensitiveCompare(tagName) == .orderedSame && !$0.isMet }
            }
            : summary.tagNames

        let visibleRollups: [CharacterQuotaCharacterRollup] = report.characterRollups.filter { rollup in
            let hasInCategory = rollup.quotaStatuses.contains { $0.categoryId == summary.categoryId }
            guard hasInCategory else { return false }
            if !missingOnly { return true }
            return rollup.quotaStatuses.contains { $0.categoryId == summary.categoryId && !$0.isMet }
        }

        return VStack(spacing: 0) {
            categoryBanner(summary: summary)
            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            if visibleTags.isEmpty || visibleRollups.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 30))
                        .foregroundColor(OmniTheme.statusSuccess)
                    Text("All Quotas Met in \(summary.displayName)")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(OmniTheme.textPrimary)
                    Text("Every configured tag quota in this category currently meets its target under \(report.scope.label).")
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textSecondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if vaultStore.characterQuotaLayoutMode == .matrix {
                categoryMatrixView(summary: summary, tags: visibleTags, rollups: visibleRollups, report: report)
            } else {
                categoryCardsView(summary: summary, rollups: visibleRollups, missingOnly: missingOnly)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func categoryBanner(summary: CharacterQuotaCategorySummary) -> some View {
        let tint: Color = summary.totalMissingCount == 0
            ? OmniTheme.statusSuccess
            : (summary.fulfillmentPercent >= 50 ? OmniTheme.statusWarning : OmniTheme.highlight)

        return HStack(spacing: 12) {
            Text(summary.displayName.uppercased())
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textPrimary)

            Text(summary.isSingleSelect ? "SINGLE-SELECT (1 PER IMAGE)" : "MULTI-SELECT")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.highlight)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Capsule().fill(OmniTheme.burgundy.opacity(0.45)))

            Text("\(summary.metRuleCount)/\(summary.totalRuleCount) met · \(summary.totalFulfilledCappedCount)/\(summary.totalRequiredCount) pages · Missing \(summary.totalMissingCount)")
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundColor(OmniTheme.textSecondary)

            Spacer()

            Text(String(format: "%.0f%%", summary.fulfillmentPercent))
                .font(.system(size: 13, weight: .heavy, design: .monospaced))
                .foregroundColor(tint)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(OmniTheme.bgDeep.opacity(0.35))
    }

    private func categoryMatrixView(
        summary: CharacterQuotaCategorySummary,
        tags: [String],
        rollups: [CharacterQuotaCharacterRollup],
        report: CharacterQuotaOverviewReport
    ) -> some View {
        ScrollView(.vertical) {
            HStack(alignment: .top, spacing: 0) {
                // Sticky Character Column
                VStack(spacing: 0) {
                    Text("CHARACTER")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                        .padding(.horizontal, 12)
                        .frame(width: leftCharColWidth, height: 44, alignment: .leading)
                        .background(OmniTheme.bgDeep.opacity(0.75))
                        .overlay(alignment: .bottom) {
                            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
                        }

                    ForEach(Array(rollups.enumerated()), id: \.element.id) { idx, rollup in
                        let catStatuses = rollup.quotaStatuses.filter { $0.categoryId == summary.categoryId }
                        let catMet = catStatuses.filter(\.isMet).count
                        let portrait = rollup.character.portraitAssetId.flatMap { vaultStore.asset(forId: $0) }
                        let selected = vaultStore.characterOverviewSelection == .characterSummary(characterId: rollup.character.id)

                        Button {
                            vaultStore.characterOverviewSelection = .characterSummary(characterId: rollup.character.id)
                        } label: {
                            HStack(spacing: 8) {
                                if let portrait {
                                    AsyncThumbnailView(cacheKey: portrait.id, fileURL: portrait.fileURL, maxPixelSize: 100)
                                        .frame(width: 26, height: 26)
                                        .clipShape(RoundedRectangle(cornerRadius: 6))
                                } else {
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(OmniTheme.burgundy.opacity(0.5))
                                        .frame(width: 26, height: 26)
                                        .overlay(
                                            Text(String(rollup.character.name.prefix(1)).uppercased())
                                                .font(.system(size: 11, weight: .bold))
                                                .foregroundColor(OmniTheme.highlight)
                                        )
                                }

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(rollup.character.name)
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundColor(OmniTheme.textPrimary)
                                        .lineLimit(1)
                                    Text("\(catMet)/\(catStatuses.count) met")
                                        .font(.system(size: 9.5, design: .monospaced))
                                        .foregroundColor(OmniTheme.textMuted)
                                }
                                Spacer()
                            }
                            .padding(.horizontal, 10)
                            .frame(width: leftCharColWidth, height: 50)
                            .background(selected ? OmniTheme.burgundy.opacity(0.32) : (idx.isMultiple(of: 2) ? OmniTheme.bgCard.opacity(0.32) : OmniTheme.bgDeep.opacity(0.24)))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }

                Rectangle().fill(OmniTheme.borderSubtle).frame(width: 1)

                // Horizontal Tag Quota Columns
                ScrollView(.horizontal, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 0) {
                            ForEach(tags, id: \.self) { tagName in
                                Text("#\(tagName)")
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(OmniTheme.textSecondary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 4)
                                    .frame(width: tagColWidth, height: 44)
                                    .background(OmniTheme.bgDeep.opacity(0.75))
                                    .overlay(alignment: .bottom) {
                                        Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
                                    }
                            }
                        }

                        ForEach(Array(rollups.enumerated()), id: \.element.id) { idx, rollup in
                            HStack(spacing: 0) {
                                ForEach(tags, id: \.self) { tagName in
                                    matrixCell(
                                        characterId: rollup.character.id,
                                        tagName: tagName,
                                        status: report.status(characterId: rollup.character.id, tagName: tagName),
                                        rowIndex: idx
                                    )
                                }
                            }
                        }
                    }
                }
            }
            .padding(14)
        }
    }

    @ViewBuilder
    private func matrixCell(
        characterId: String,
        tagName: String,
        status: CharacterTagQuotaStatus?,
        rowIndex: Int
    ) -> some View {
        let rowBg = rowIndex.isMultiple(of: 2) ? OmniTheme.bgCard.opacity(0.22) : OmniTheme.bgDeep.opacity(0.16)

        if let status {
            let selected = vaultStore.characterOverviewSelection == .quotaCell(characterId: characterId, tagName: status.tagName)
            let tint: Color = status.isMet
                ? OmniTheme.statusSuccess
                : (status.existingCount > 0 ? OmniTheme.statusWarning : OmniTheme.highlight)

            Button {
                vaultStore.characterOverviewSelection = .quotaCell(characterId: characterId, tagName: status.tagName)
            } label: {
                VStack(spacing: 2) {
                    Text("\(status.existingCount) / \(status.requiredCount)")
                        .font(.system(size: 11.5, weight: .heavy, design: .monospaced))
                        .foregroundColor(tint)
                    Text(status.isMet ? "✓" : "-\(status.remainingCount)")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(tint.opacity(0.9))
                }
                .frame(width: tagColWidth - 8, height: 40)
                .background(RoundedRectangle(cornerRadius: 7).fill(tint.opacity(selected ? 0.28 : 0.12)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(selected ? OmniTheme.highlight : tint.opacity(0.4), lineWidth: selected ? 1.5 : 0.8))
            }
            .buttonStyle(.plain)
            .frame(width: tagColWidth, height: 50)
            .background(rowBg)
            .pointingHandCursor()
        } else {
            Text("—")
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted.opacity(0.35))
                .frame(width: tagColWidth, height: 50)
                .background(rowBg)
        }
    }

    private func categoryCardsView(
        summary: CharacterQuotaCategorySummary,
        rollups: [CharacterQuotaCharacterRollup],
        missingOnly: Bool
    ) -> some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 275, maximum: 380), spacing: 12)], spacing: 12) {
                ForEach(rollups) { rollup in
                    let statuses = rollup.quotaStatuses.filter { status in
                        status.categoryId == summary.categoryId && (!missingOnly || !status.isMet)
                    }
                    let portrait = rollup.character.portraitAssetId.flatMap { vaultStore.asset(forId: $0) }

                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            if let portrait {
                                AsyncThumbnailView(cacheKey: portrait.id, fileURL: portrait.fileURL, maxPixelSize: 100)
                                    .frame(width: 28, height: 28)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                            }
                            Text(rollup.character.name)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(OmniTheme.textPrimary)
                            Spacer()
                            Text("\(statuses.filter(\.isMet).count)/\(statuses.count) met")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textSecondary)
                        }

                        Divider().overlay(OmniTheme.borderSubtle)

                        VStack(spacing: 7) {
                            ForEach(statuses) { status in
                                let selected = vaultStore.characterOverviewSelection == .quotaCell(characterId: rollup.character.id, tagName: status.tagName)
                                let tint: Color = status.isMet
                                    ? OmniTheme.statusSuccess
                                    : (status.existingCount > 0 ? OmniTheme.statusWarning : OmniTheme.highlight)

                                Button {
                                    vaultStore.characterOverviewSelection = .quotaCell(characterId: rollup.character.id, tagName: status.tagName)
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Text("#\(status.tagName)")
                                                .font(.system(size: 11, weight: .semibold))
                                                .foregroundColor(OmniTheme.textPrimary)
                                            Spacer()
                                            Text("\(status.existingCount) / \(status.requiredCount)")
                                                .font(.system(size: 11, weight: .heavy, design: .monospaced))
                                                .foregroundColor(tint)
                                        }
                                        GeometryReader { geo in
                                            ZStack(alignment: .leading) {
                                                Capsule().fill(OmniTheme.bgDeep.opacity(0.85))
                                                Capsule()
                                                    .fill(tint)
                                                    .frame(width: max(status.existingCount > 0 ? 4 : 0, geo.size.width * CGFloat(status.fulfillmentPercent / 100.0)))
                                            }
                                        }
                                        .frame(height: 5)
                                    }
                                    .padding(7)
                                    .background(RoundedRectangle(cornerRadius: 7).fill(selected ? OmniTheme.burgundy.opacity(0.35) : OmniTheme.bgCard.opacity(0.45)))
                                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(selected ? OmniTheme.highlight : Color.clear, lineWidth: 1.2))
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .pointingHandCursor()
                            }
                        }
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(OmniTheme.bgDeep.opacity(0.5)))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                }
            }
            .padding(16)
        }
    }

    // MARK: - Empty States

    private var emptyNoCharactersState: some View {
        VStack(spacing: 14) {
            Spacer()
            OmniIcon(.characters, size: 30, color: OmniTheme.highlight, hasGlow: true)
            Text("No Characters in Project Yet")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundColor(OmniTheme.textPrimary)
            Text("Create characters in the Roster tab first, then define per-tag quotas here.")
                .font(.system(size: 12))
                .foregroundColor(OmniTheme.textSecondary)
            Button("Go to Roster") {
                navState.openSubTab("characters.roster", in: .characters)
            }
            .buttonStyle(.plain)
            .font(.system(size: 11.5, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
            .pointingHandCursor()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyNoQuotasState: some View {
        VStack(spacing: 16) {
            Spacer()
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(OmniTheme.burgundy.opacity(0.45))
                    .frame(width: 64, height: 64)
                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 1.0))
                OmniIcon(.checklist, size: 26, color: OmniTheme.highlight, hasGlow: true)
            }
            Text("No Character Tag Quotas Defined Yet")
                .font(.system(size: 19, weight: .semibold, design: .rounded))
                .foregroundColor(OmniTheme.textPrimary)
            Text("Define target page counts for specific tags per character (Poses, Expressions, Framing, Camera Angles, Page Formats, etc.). Only categories with active quotas will appear as mini-tabs.")
                .font(.system(size: 12.5))
                .foregroundColor(OmniTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 460)
            Button {
                showDefineQuotasModal = true
            } label: {
                HStack(spacing: 6) {
                    OmniIcon(.plus, size: 12, color: .white)
                    Text("Define Quotas…")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.redGradient))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(OmniTheme.highlight.opacity(0.7), lineWidth: 1.0))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
