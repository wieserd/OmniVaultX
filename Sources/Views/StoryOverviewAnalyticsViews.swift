import SwiftUI

// MARK: - 1. Status View (Book Health Score + 4-Signal Chapter Readiness Matrix)

public struct StoryOverviewStatusSectionView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    let analytics: StoryComprehensiveAnalytics

    public init(
        vaultStore: VaultStore,
        navState: NavigationState,
        analytics: StoryComprehensiveAnalytics
    ) {
        self.vaultStore = vaultStore
        self.navState = navState
        self.analytics = analytics
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                healthBanner
                if !vaultStore.storyQuotaReport.isEmpty {
                    storyQuotasSummaryCard
                }
                readinessMatrixCard
            }
            .padding(16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var storyQuotasSummaryCard: some View {
        let qReport = vaultStore.storyQuotaReport
        let pct = Int(qReport.overallPercent.rounded())
        let accent: Color = qReport.missingQuotas == 0 ? OmniTheme.statusSuccess : OmniTheme.highlight
        let unmetPreview = qReport.allItems.filter { !$0.isMet }.prefix(3)

        return Button {
            withAnimation(.smooth(duration: 0.16)) {
                vaultStore.storyOverviewMode = .quotas
            }
        } label: {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 7) {
                        OmniIcon(.checklist, size: 12, color: accent)
                        Text("STORY QUOTAS (PLACED PAGES ONLY)")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(1.1)
                            .foregroundColor(OmniTheme.textPrimary)
                    }
                    HStack(spacing: 10) {
                        Text("\(qReport.metQuotas) / \(qReport.totalQuotas) rules met")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundColor(accent)
                        Text("·")
                            .foregroundColor(OmniTheme.textMuted)
                        Text("\(qReport.totalFulfilledCappedHits)/\(qReport.totalRequiredHits) hits (\(pct)%)")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(OmniTheme.textSecondary)
                    }
                }

                Spacer()

                if !unmetPreview.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(unmetPreview) { item in
                            Text("\(item.titleText) \(item.placedCount)/\(item.requiredCount)")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.statusWarning)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(OmniTheme.statusWarning.opacity(0.14)))
                        }
                    }
                } else {
                    Text("All Quotas Met ✓")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.statusSuccess)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(OmniTheme.statusSuccess.opacity(0.16)))
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(OmniTheme.textMuted)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 13).fill(OmniTheme.bgDeep.opacity(0.55)))
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(accent.opacity(0.38), lineWidth: 1.0))
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    private var healthBanner: some View {
        let health = analytics.healthScore
        let scoreColor: Color = {
            if health.score >= 85 { return OmniTheme.statusSuccess }
            if health.score >= 60 { return OmniTheme.statusWarning }
            return OmniTheme.highlight
        }()

        return HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("BOOK HEALTH SCORE")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(OmniTheme.textMuted)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(health.score)")
                        .font(.system(size: 30, weight: .heavy, design: .monospaced))
                        .foregroundColor(scoreColor)
                    Text("/ 100")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                }
                Text(health.gradeLabel)
                    .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                    .foregroundColor(scoreColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(scoreColor.opacity(0.16)))
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 11).fill(OmniTheme.bgCard.opacity(0.65)))
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(scoreColor.opacity(0.4), lineWidth: 0.9))

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    statusChip(
                        label: "\(health.activeErrorCount) ERRORS",
                        tint: health.activeErrorCount > 0 ? OmniTheme.highlight : OmniTheme.textMuted
                    ) {
                        vaultStore.storyDoctorCategoryFilter = nil
                        vaultStore.storyOverviewMode = .storyDoctor
                    }
                    statusChip(
                        label: "\(health.activeWarningCount) WARNINGS",
                        tint: health.activeWarningCount > 0 ? OmniTheme.statusWarning : OmniTheme.textMuted
                    ) {
                        vaultStore.storyDoctorCategoryFilter = nil
                        vaultStore.storyOverviewMode = .storyDoctor
                    }
                    statusChip(
                        label: "\(health.activeInfoCount) SUGGESTIONS",
                        tint: OmniTheme.textSecondary
                    ) {
                        vaultStore.storyDoctorCategoryFilter = nil
                        vaultStore.storyOverviewMode = .storyDoctor
                    }
                    if health.dismissedCount > 0 {
                        Text("\(health.dismissedCount) ignored")
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)
                    }
                }

                HStack(spacing: 14) {
                    Text("Pages: \(analytics.totalPlacedPages)/\(analytics.totalTargetPages) (\(health.isTotalPageCountEven ? "Even ✓" : "Odd — Print Notice"))")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(health.isTotalPageCountEven ? OmniTheme.textPrimary : OmniTheme.statusWarning)
                    Text("·")
                        .foregroundColor(OmniTheme.textMuted)
                    Text("Notes: \(analytics.totalNotedPages)/\(analytics.totalPlacedPages)p (\(analytics.totalWords) words · \(analytics.totalSilentPages) silent)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(OmniTheme.textSecondary)
                }
            }

            Spacer()
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 13).fill(OmniTheme.bgDeep.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }

    private func statusChip(label: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundColor(tint)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(tint.opacity(0.14)))
                .overlay(Capsule().stroke(tint.opacity(0.45), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    private var readinessMatrixCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("CHAPTER READINESS (4 SIGNALS)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textSecondary)
                Spacer()
                Text("Click any signal cell to jump directly to that studio")
                    .font(.system(size: 10))
                    .foregroundColor(OmniTheme.textMuted)
            }

            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Text("CHAPTER")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("1. STORY PAGES")
                        .frame(width: 116, alignment: .center)
                    Text("2. NOTES / COPY")
                        .frame(width: 126, alignment: .center)
                    Text("3. ARTWORK ✓")
                        .frame(width: 112, alignment: .center)
                    Text("4. PRE-FLIGHT PDF")
                        .frame(width: 128, alignment: .center)
                }
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(OmniTheme.bgDeep.opacity(0.75))

                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

                ForEach(Array(analytics.readinessRows.enumerated()), id: \.element.id) { idx, row in
                    readinessRowView(row: row, index: idx)
                    if idx < analytics.readinessRows.count - 1 {
                        Rectangle().fill(OmniTheme.borderSubtle.opacity(0.45)).frame(height: 1)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 13).fill(OmniTheme.bgDeep.opacity(0.48)))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }

    private func readinessRowView(row: StoryChapterReadinessRow, index: Int) -> some View {
        let storyTint: Color = row.placedPages == 0
            ? OmniTheme.highlight
            : (row.placedPages >= row.targetPages ? OmniTheme.statusSuccess : OmniTheme.statusWarning)
        let notesTint: Color = row.placedPages == 0
            ? OmniTheme.textMuted
            : (row.notedPagesCount == row.placedPages ? OmniTheme.statusSuccess : (row.notedPagesCount > 0 ? OmniTheme.statusWarning : OmniTheme.textMuted))
        let artTint: Color = row.placedPages == 0
            ? OmniTheme.textMuted
            : (row.finishedPagesCount == row.placedPages ? OmniTheme.statusSuccess : OmniTheme.statusWarning)
        let pdfTint: Color = row.isPdfReady
            ? (row.isPdfOutdated ? OmniTheme.statusWarning : OmniTheme.statusSuccess)
            : OmniTheme.highlight

        return HStack(spacing: 8) {
            HStack(spacing: 7) {
                Circle()
                    .fill(Color(hex: row.chapter.colorHex))
                    .frame(width: 7, height: 7)
                Text(String(format: "%02d · %@", row.chapterNumber, row.chapter.title))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(OmniTheme.textPrimary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            readinessCellButton(
                primary: "\(row.placedPages)/\(row.targetPages)p",
                secondary: row.placedPages >= row.targetPages ? "Filled ✓" : "\(row.targetPages - row.placedPages) open",
                tint: storyTint
            ) {
                vaultStore.selectedChapterId = row.chapter.id
                vaultStore.selectedBeatId = row.firstOpenBeatId ?? vaultStore.beats(forChapterId: row.chapter.id).first?.id
                vaultStore.selectedPlacementId = nil
                navState.openSubTab("story.chapters", in: .story)
            }
            .frame(width: 116)

            readinessCellButton(
                primary: "\(row.notedPagesCount)/\(row.placedPages)p",
                secondary: "\(row.totalWords) words",
                tint: notesTint
            ) {
                vaultStore.selectedChapterId = row.chapter.id
                vaultStore.selectedBeatId = row.firstUnnotedBeatId ?? vaultStore.beats(forChapterId: row.chapter.id).first?.id
                vaultStore.selectedPlacementId = row.firstUnnotedPlacementId
                navState.openSubTab("story.chapters", in: .story)
            }
            .frame(width: 126)

            readinessCellButton(
                primary: "\(row.finishedPagesCount)/\(row.placedPages)",
                secondary: (row.placedPages > 0 && row.finishedPagesCount == row.placedPages) ? "Ready ✓" : "Rework / Open",
                tint: artTint
            ) {
                vaultStore.finishFilterChapterId = row.chapter.id
                vaultStore.finishFilterMode = .all
                navState.openSubTab("finish.workbench", in: .finish)
            }
            .frame(width: 112)

            readinessCellButton(
                primary: row.isPdfReady ? "\(row.pdfPageCount)p PDF" : "Missing",
                secondary: row.isPdfReady ? (row.isPdfOutdated ? "Outdated *" : "Attached ✓") : "Attach PDF",
                tint: pdfTint
            ) {
                navState.openSubTab("publish.preflight", in: .publish)
            }
            .frame(width: 128)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(index.isMultiple(of: 2) ? OmniTheme.bgCard.opacity(0.32) : OmniTheme.bgDeep.opacity(0.26))
    }

    private func readinessCellButton(
        primary: String,
        secondary: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Text(primary)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(tint)
                Text(secondary)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 6).fill(tint.opacity(0.10)))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(tint.opacity(0.30), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }
}

// MARK: - 2. Cast Pairings Section (Attached below Cast Matrix)

public struct StoryCharacterPairingsSectionView: View {
    @ObservedObject var vaultStore: VaultStore
    let analytics: StoryComprehensiveAnalytics
    @State private var isExpanded: Bool = true

    public init(vaultStore: VaultStore, analytics: StoryComprehensiveAnalytics) {
        self.vaultStore = vaultStore
        self.analytics = analytics
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.smooth(duration: 0.16)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(OmniTheme.textMuted)
                    OmniIcon(.characters, size: 12, color: OmniTheme.highlight)
                    Text("CHARACTER PAIRINGS (CO-APPEARANCES)")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.2)
                        .foregroundColor(OmniTheme.textPrimary)
                    Text("\(analytics.pairings.count) shared pair(s)")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .pointingHandCursor()

            if isExpanded {
                if analytics.pairings.isEmpty && analytics.unmetMainPairs.isEmpty {
                    Text("Tag pages with a Primary Character + Co-Star(s) to see shared scene pairings here.")
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textMuted)
                } else {
                    if !analytics.pairings.isEmpty {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220, maximum: 320), spacing: 8)], spacing: 8) {
                            ForEach(analytics.pairings) { pair in
                                let orderedIds = pair.charA.id < pair.charB.id ? (pair.charA.id, pair.charB.id) : (pair.charB.id, pair.charA.id)
                                let isSelected = vaultStore.storyOverviewSelection == .pairing(charAId: orderedIds.0, charBId: orderedIds.1)

                                Button {
                                    vaultStore.storyOverviewSelection = .pairing(charAId: orderedIds.0, charBId: orderedIds.1)
                                } label: {
                                    HStack(spacing: 8) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("\(pair.charA.name) × \(pair.charB.name)")
                                                .font(.system(size: 11.5, weight: .semibold))
                                                .foregroundColor(OmniTheme.textPrimary)
                                                .lineLimit(1)
                                            Text("Across \(pair.chaptersTogetherCount) chapter(s)")
                                                .font(.system(size: 9.5))
                                                .foregroundColor(OmniTheme.textMuted)
                                        }
                                        Spacer()
                                        Text("\(pair.sharedPagesCount)p")
                                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                                            .foregroundColor(OmniTheme.highlight)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 3)
                                            .background(Capsule().fill(OmniTheme.highlight.opacity(0.16)))
                                    }
                                    .padding(9)
                                    .background(RoundedRectangle(cornerRadius: 8).fill(isSelected ? OmniTheme.burgundy.opacity(0.55) : OmniTheme.bgCard.opacity(0.48)))
                                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(isSelected ? OmniTheme.highlight : OmniTheme.borderSubtle, lineWidth: isSelected ? 1.4 : 0.8))
                                }
                                .buttonStyle(.plain)
                                .pointingHandCursor()
                            }
                        }
                    }

                    if !analytics.unmetMainPairs.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("UNMET ACTIVE PAIRS (0 SHARED PAGES)")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                            Text(analytics.unmetMainPairs.prefix(12).map { "\($0.charA.name) × \($0.charB.name)" }.joined(separator: "  ·  "))
                                .font(.system(size: 10.5))
                                .foregroundColor(OmniTheme.textSecondary)
                        }
                        .padding(.top, 4)
                    }
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(OmniTheme.bgDeep.opacity(0.48)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
    }
}

// MARK: - 3. Story Doctor View (Audits & Actionable Suggestions)

public struct StoryOverviewDoctorSectionView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    let analytics: StoryComprehensiveAnalytics
    @State private var showThresholdPopover: Bool = false

    public init(
        vaultStore: VaultStore,
        navState: NavigationState,
        analytics: StoryComprehensiveAnalytics
    ) {
        self.vaultStore = vaultStore
        self.navState = navState
        self.analytics = analytics
    }

    private var displayedFindings: [StoryAuditFinding] {
        let base = vaultStore.storyDoctorShowDismissed ? analytics.findings : analytics.activeFindings
        guard let cat = vaultStore.storyDoctorCategoryFilter else { return base }
        return base.filter { $0.category == cat }
    }

    public var body: some View {
        VStack(spacing: 0) {
            filterToolbar
            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            if displayedFindings.isEmpty {
                emptyDoctorState
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(displayedFindings) { finding in
                            findingCard(finding)
                        }
                    }
                    .padding(16)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var filterToolbar: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    categoryFilterPill(title: "All (\(analytics.activeFindings.count))", isSelected: vaultStore.storyDoctorCategoryFilter == nil) {
                        vaultStore.storyDoctorCategoryFilter = nil
                    }
                    ForEach(StoryAuditCategory.allCases) { cat in
                        let cnt = analytics.activeFindings.filter { $0.category == cat }.count
                        categoryFilterPill(
                            title: "\(cat.shortLabel) (\(cnt))",
                            isSelected: vaultStore.storyDoctorCategoryFilter == cat
                        ) {
                            vaultStore.storyDoctorCategoryFilter = (vaultStore.storyDoctorCategoryFilter == cat) ? nil : cat
                        }
                    }
                }
            }

            Spacer()

            Button {
                vaultStore.storyDoctorShowDismissed.toggle()
            } label: {
                Text("Ignored (\(analytics.dismissedFindings.count))")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(vaultStore.storyDoctorShowDismissed ? .white : OmniTheme.textSecondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(vaultStore.storyDoctorShowDismissed ? OmniTheme.burgundy.opacity(0.65) : OmniTheme.bgDeep.opacity(0.6)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()

            Button {
                showThresholdPopover.toggle()
            } label: {
                HStack(spacing: 4) {
                    OmniIcon(.settings, size: 11, color: OmniTheme.highlight)
                    Text("Thresholds")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .popover(isPresented: $showThresholdPopover) {
                thresholdsPopoverContent
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(OmniTheme.bgDeep.opacity(0.32))
    }

    private func categoryFilterPill(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(isSelected ? .white : OmniTheme.textSecondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 7).fill(isSelected ? OmniTheme.burgundy.opacity(0.75) : OmniTheme.bgCard.opacity(0.45)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(isSelected ? OmniTheme.highlight.opacity(0.6) : OmniTheme.borderSubtle, lineWidth: 0.8))
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    private func findingCard(_ finding: StoryAuditFinding) -> some View {
        let sevTint: Color = {
            switch finding.severity {
            case .error: return OmniTheme.highlight
            case .warning: return OmniTheme.statusWarning
            case .info: return OmniTheme.textSecondary
            }
        }()

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(finding.severity.label)
                    .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                    .foregroundColor(finding.severity == .warning ? .black : .white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(sevTint))

                Text(finding.category.label.uppercased())
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)

                Text(finding.title)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(finding.isDismissed ? OmniTheme.textMuted : OmniTheme.textPrimary)
                    .lineLimit(2)

                Spacer()

                if !finding.affectedPageNumbers.isEmpty {
                    let previewPages = finding.affectedPageNumbers.prefix(4).map { "p.\($0)" }.joined(separator: ", ")
                    Text(finding.affectedPageNumbers.count > 4 ? "\(previewPages)…" : previewPages)
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.highlight)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(OmniTheme.highlight.opacity(0.14)))
                }
            }

            Text(finding.detail)
                .font(.system(size: 11.5))
                .foregroundColor(OmniTheme.textSecondary)

            HStack(spacing: 8) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 10.5))
                    .foregroundColor(OmniTheme.statusWarning)
                Text(finding.suggestion)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(OmniTheme.textPrimary.opacity(0.92))
                Spacer()

                if finding.chapterId != nil || finding.placementId != nil {
                    Button {
                        jumpToFinding(finding)
                    } label: {
                        Text("Jump →")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }

                Button {
                    vaultStore.setAuditFindingDismissed(finding.id, dismissed: !finding.isDismissed)
                } label: {
                    Text(finding.isDismissed ? "Restore" : "Ignore (Intentional)")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(finding.isDismissed ? OmniTheme.statusSuccess : OmniTheme.textSecondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.7)))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 11).fill(OmniTheme.bgDeep.opacity(finding.isDismissed ? 0.30 : 0.56)))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(sevTint.opacity(finding.isDismissed ? 0.2 : 0.38), lineWidth: 0.9))
        .opacity(finding.isDismissed ? 0.65 : 1.0)
    }

    private func jumpToFinding(_ finding: StoryAuditFinding) {
        if let chId = finding.chapterId {
            vaultStore.selectedChapterId = chId
        }
        if let beatId = finding.beatId {
            vaultStore.selectedBeatId = beatId
        } else if let chId = finding.chapterId {
            vaultStore.selectedBeatId = vaultStore.beats(forChapterId: chId).first?.id
        }
        vaultStore.selectedPlacementId = finding.placementId
        navState.openSubTab("story.chapters", in: .story)
    }

    private var emptyDoctorState: some View {
        VStack(spacing: 12) {
            OmniIcon(.checklist, size: 34, color: OmniTheme.statusSuccess, hasGlow: true)
            Text("No Active Story Doctor Warnings ✓")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(OmniTheme.textPrimary)
            Text("All visual variety, dialogue balance, cast exposure, and motif checks currently look healthy.")
                .font(.system(size: 12))
                .foregroundColor(OmniTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var thresholdsPopoverContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("STORY DOCTOR THRESHOLDS")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textPrimary)
                Spacer()
                Button("Reset Defaults") {
                    vaultStore.resetStoryAuditThresholds()
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(OmniTheme.highlight)
                .pointingHandCursor()
            }

            Divider().overlay(OmniTheme.borderSubtle)

            thresholdStepper("Max identical tag run:", value: $vaultStore.storyAuditThresholds.maxConsecutiveSameTag, range: 2...10)
            thresholdStepper("dHash similarity cutoff:", value: $vaultStore.storyAuditThresholds.dhashSimilarityThreshold, range: 2...20)
            thresholdStepper("Max words / page:", value: $vaultStore.storyAuditThresholds.maxWordsPerPage, range: 15...150, step: 5)
            thresholdStepper("Max dialogue streak (pages):", value: $vaultStore.storyAuditThresholds.maxConsecutiveDialoguePages, range: 3...20)
            thresholdStepper("Cast dormancy gap (chapters):", value: $vaultStore.storyAuditThresholds.maxDormancyChapters, range: 1...10)
            thresholdStepper("Min print resolution (px):", value: $vaultStore.storyAuditThresholds.minResolutionPx, range: 600...3000, step: 100)
        }
        .padding(14)
        .frame(width: 310)
        .background(OmniTheme.bgSurface)
    }

    private func thresholdStepper(_ label: String, value: Binding<Int>, range: ClosedRange<Int>, step: Int = 1) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(OmniTheme.textSecondary)
            Spacer()
            Stepper("\(value.wrappedValue)", value: value, in: range, step: step)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
        }
    }
}

// MARK: - 4. Pacing & Motifs View

public struct StoryOverviewPacingMotifsSectionView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    let analytics: StoryComprehensiveAnalytics

    @State private var showNewMotifForm: Bool = false
    @State private var newMotifLabel: String = ""
    @State private var newMotifTags: Set<String> = []
    @State private var newMotifCustomTagInput: String = ""
    @State private var showMotifTagPicker: Bool = false
    @State private var newMotifMatchNotesPrompts: Bool = true
    @State private var newMotifMinText: String = ""
    @State private var newMotifMaxText: String = ""
    @State private var newMotifGapText: String = "3"

    public init(
        vaultStore: VaultStore,
        navState: NavigationState,
        analytics: StoryComprehensiveAnalytics
    ) {
        self.vaultStore = vaultStore
        self.navState = navState
        self.analytics = analytics
    }

    private var selectedCategory: TagCategoryDefinition? {
        TagTaxonomy.category(forCategoryId: vaultStore.storyPacingTagCategoryId)
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                pacingAndSpreadCard
                categoryTagMixCard
                dialogueDensityCard
                motifHeatmapCard
            }
            .padding(16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // Card 1: Template Pacing & Page-Turn Check
    private var pacingAndSpreadCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("TEMPLATE PACING & PAGE-TURN CHECK")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(OmniTheme.textSecondary)
                Spacer()
                let isEven = analytics.healthScore.isTotalPageCountEven
                Text("Total: \(analytics.totalPlacedPages)p (\(isEven ? "Even ✓" : "Odd Page Count"))")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(isEven ? OmniTheme.statusSuccess : OmniTheme.statusWarning)
            }

            VStack(spacing: 7) {
                ForEach(analytics.pacingSummaries) { summary in
                    HStack(spacing: 10) {
                        HStack(spacing: 6) {
                            Circle().fill(Color(hex: summary.chapter.colorHex)).frame(width: 7, height: 7)
                            Text(String(format: "%02d · %@", summary.chapterNumber, summary.chapter.title))
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)
                                .lineLimit(1)
                        }
                        .frame(width: 190, alignment: .leading)

                        GeometryReader { geo in
                            let maxRef = max(summary.targetPages, summary.placedPages, 1)
                            let fillW = geo.size.width * CGFloat(Double(summary.placedPages) / Double(maxRef))
                            let targetX = geo.size.width * CGFloat(Double(summary.targetPages) / Double(maxRef))
                            ZStack(alignment: .leading) {
                                Capsule().fill(OmniTheme.bgCard.opacity(0.7))
                                Capsule()
                                    .fill(summary.isOverlength ? OmniTheme.statusWarning : (summary.placedPages >= summary.targetPages ? OmniTheme.statusSuccess : OmniTheme.highlight))
                                    .frame(width: max(summary.placedPages > 0 ? 4 : 0, fillW))
                                Rectangle()
                                    .fill(Color.white.opacity(0.65))
                                    .frame(width: 1.5, height: 10)
                                    .offset(x: max(0, targetX - 1))
                            }
                        }
                        .frame(height: 8)

                        Text("\(summary.placedPages)/\(summary.targetPages)p")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textPrimary)
                            .frame(width: 62, alignment: .trailing)

                        let deltaSign = summary.deltaPages >= 0 ? "+\(summary.deltaPages)" : "\(summary.deltaPages)"
                        Text(deltaSign)
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(summary.deltaPages == 0 ? OmniTheme.statusSuccess : (summary.deltaPages > 0 ? OmniTheme.statusWarning : OmniTheme.highlight))
                            .frame(width: 36, alignment: .trailing)

                        if let sPg = summary.startPageNumber, let ePg = summary.endPageNumber, let endsRight = summary.endsOnRightPage {
                            Text("p.\(sPg)–\(ePg) · \(endsRight ? "Right ✓" : "Left")")
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(endsRight ? OmniTheme.statusSuccess : OmniTheme.textMuted)
                                .frame(width: 112, alignment: .trailing)
                        } else {
                            Text("No pages")
                                .font(.system(size: 9.5, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                                .frame(width: 112, alignment: .trailing)
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(OmniTheme.bgDeep.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
    }

    // Card 2: 11-Category Tag Variety Mix
    private var categoryTagMixCard: some View {
        let mixes = vaultStore.storyTagMixForSelectedCategory

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("\(TagTaxonomy.categories.count)-CATEGORY TAG VARIETY PER CHAPTER")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(OmniTheme.textSecondary)
                Spacer()
                Menu {
                    ForEach(TagTaxonomy.categories, id: \.id) { cat in
                        Button {
                            vaultStore.storyPacingTagCategoryId = cat.id
                        } label: {
                            HStack {
                                Text(cat.displayName)
                                if vaultStore.storyPacingTagCategoryId == cat.id {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        OmniIcon(.tag, size: 10, color: OmniTheme.highlight)
                        Text(selectedCategory?.displayName ?? "Camera & Framing")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8.5))
                            .foregroundColor(OmniTheme.textMuted)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.65)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .pointingHandCursor()
            }

            VStack(spacing: 6) {
                ForEach(mixes) { mix in
                    HStack(spacing: 10) {
                        Text(String(format: "Ch %02d · %@", mix.chapterNumber, mix.chapter.title))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(OmniTheme.textPrimary)
                            .lineLimit(1)
                            .frame(width: 190, alignment: .leading)

                        if mix.slices.isEmpty {
                            Text("No matching tags in this category")
                                .font(.system(size: 10))
                                .foregroundColor(OmniTheme.textMuted)
                            Spacer()
                        } else {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 5) {
                                    ForEach(mix.slices.prefix(6)) { slice in
                                        Text("\(slice.tag): \(slice.count)")
                                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                            .foregroundColor(OmniTheme.textPrimary)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 3)
                                            .background(Capsule().fill(OmniTheme.burgundy.opacity(0.42)))
                                            .overlay(Capsule().stroke(OmniTheme.highlight.opacity(0.35), lineWidth: 0.7))
                                    }
                                }
                            }
                        }

                        Text("\(mix.taggedPagesCount)/\(mix.totalPlacedPages)p")
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)
                            .frame(width: 56, alignment: .trailing)
                    }
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(OmniTheme.bgDeep.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
    }

    // Card 3: Dialogue Density & Silent Pages
    private var dialogueDensityCard: some View {
        let maxWords = max(1, analytics.pacingSummaries.map(\.totalWordCount).max() ?? 1)

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("DIALOGUE DENSITY & SILENT VISUALS")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(OmniTheme.textSecondary)
                Spacer()
                Text("\(analytics.totalWords) total words · \(analytics.totalSilentPages) silent pages")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
            }

            VStack(spacing: 6) {
                ForEach(analytics.pacingSummaries) { summary in
                    HStack(spacing: 10) {
                        Text(String(format: "Ch %02d · %@", summary.chapterNumber, summary.chapter.title))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(OmniTheme.textPrimary)
                            .lineLimit(1)
                            .frame(width: 190, alignment: .leading)

                        GeometryReader { geo in
                            let ratio = Double(summary.totalWordCount) / Double(maxWords)
                            ZStack(alignment: .leading) {
                                Capsule().fill(OmniTheme.bgCard.opacity(0.7))
                                Capsule()
                                    .fill(summary.avgWordsPerPage > Double(vaultStore.storyAuditThresholds.maxWordsPerPage) ? OmniTheme.statusWarning : OmniTheme.highlight)
                                    .frame(width: max(summary.totalWordCount > 0 ? 4 : 0, geo.size.width * CGFloat(ratio)))
                            }
                        }
                        .frame(height: 7)

                        Text("\(summary.totalWordCount)w · Ø \(Int(summary.avgWordsPerPage.rounded()))w/p · \(summary.silentPagesCount) silent")
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundColor(OmniTheme.textSecondary)
                            .frame(width: 205, alignment: .trailing)
                    }
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(OmniTheme.bgDeep.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
    }

    // Card 4: Running-Gag & Motif Heatmap
    private var motifHeatmapCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("RUNNING GAGS & MOTIFS TRACKER (\(analytics.motifRows.count))")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(OmniTheme.textSecondary)
                Spacer()
                Button {
                    withAnimation(.smooth(duration: 0.16)) {
                        showNewMotifForm.toggle()
                    }
                } label: {
                    HStack(spacing: 5) {
                        OmniIcon(.plus, size: 10.5, color: .white)
                        Text(showNewMotifForm ? "Close" : "Add Motif / Gag")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }

            if showNewMotifForm {
                newMotifComposer
            }

            if analytics.motifRows.isEmpty {
                Text("Add a Running Gag or Visual Motif rule (e.g. 'Administrative Visuals', min 5 / chapter, max 3-chapter gap) to track distribution across chapters.")
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textMuted)
            } else {
                ScrollView(.horizontal, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 4) {
                            Text("MOTIF RULE")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                                .frame(width: 210, alignment: .leading)

                            ForEach(Array(vaultStore.storyChapters.enumerated()), id: \.element.id) { idx, _ in
                                Text(String(format: "CH %02d", idx + 1))
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundColor(OmniTheme.textMuted)
                                    .frame(width: 58, alignment: .center)
                            }
                            Text("TOTAL")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                                .frame(width: 58, alignment: .center)
                            Spacer().frame(width: 28)
                        }
                        .padding(.horizontal, 6)

                        ForEach(analytics.motifRows) { mRow in
                            motifHeatmapRow(mRow)
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(OmniTheme.bgDeep.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
    }

    private func motifHeatmapRow(_ mRow: StoryMotifRow) -> some View {
        HStack(spacing: 4) {
            VStack(alignment: .leading, spacing: 2) {
                Text(mRow.rule.label)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(OmniTheme.textPrimary)
                    .lineLimit(1)
                let targetDesc: String = {
                    var parts: [String] = []
                    if let minP = mRow.rule.minPerChapter { parts.append("min \(minP)") }
                    if let maxP = mRow.rule.maxPerChapter { parts.append("max \(maxP)") }
                    if let gap = mRow.rule.maxGapChapters { parts.append("gap ≤\(gap)") }
                    return parts.isEmpty ? mRow.rule.matchTags.joined(separator: ", ") : parts.joined(separator: " · ")
                }()
                Text(targetDesc)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
                    .lineLimit(1)
            }
            .frame(width: 210, alignment: .leading)

            ForEach(vaultStore.storyChapters) { ch in
                let cell = mRow.cellsByChapterId[ch.id]
                let cnt = cell?.matchCount ?? 0
                let status = cell?.status ?? .zero
                let cellSelected = vaultStore.storyOverviewSelection == .motif(motifId: mRow.rule.id, chapterId: ch.id)
                let tint: Color = {
                    switch status {
                    case .ok: return OmniTheme.statusSuccess
                    case .belowMin: return OmniTheme.statusWarning
                    case .aboveMax: return OmniTheme.highlight
                    case .zero: return OmniTheme.textMuted
                    }
                }()

                Button {
                    vaultStore.storyOverviewSelection = .motif(motifId: mRow.rule.id, chapterId: ch.id)
                } label: {
                    Text(cnt > 0 ? "\(cnt)" : "·")
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .foregroundColor(status == .zero ? OmniTheme.textMuted.opacity(0.45) : tint)
                        .frame(width: 58, height: 34)
                        .background(RoundedRectangle(cornerRadius: 6).fill(status == .zero ? OmniTheme.bgCard.opacity(0.28) : tint.opacity(0.18)))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(cellSelected ? OmniTheme.highlight : tint.opacity(status == .zero ? 0.2 : 0.45), lineWidth: cellSelected ? 1.5 : 0.8))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }

            Text("\(mRow.totalMatches)")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textPrimary)
                .frame(width: 58, alignment: .center)

            Button {
                vaultStore.deleteStoryMotif(mRow.rule)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 10.5))
                    .foregroundColor(OmniTheme.highlight.opacity(0.85))
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.32)))
    }

    private var newMotifComposer: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                TextField("Motif name (e.g. Administrative Visuals)", text: $newMotifLabel)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .padding(7)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.65)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                TextField("Add custom tag…", text: $newMotifCustomTagInput)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .padding(7)
                    .frame(width: 170)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.65)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                    .onSubmit {
                        let clean = newMotifCustomTagInput.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !clean.isEmpty {
                            newMotifTags.insert(clean)
                            newMotifCustomTagInput = ""
                        }
                    }

                Button("Pick Tags…") {
                    showMotifTagPicker.toggle()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.7)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                .pointingHandCursor()
                .popover(isPresented: $showMotifTagPicker) {
                    CategorizedTagPickerView(
                        vaultStore: vaultStore,
                        title: "MOTIF TAGS",
                        selectedTags: newMotifTags,
                        onToggle: { tagName in
                            if newMotifTags.contains(tagName) {
                                newMotifTags.remove(tagName)
                            } else {
                                newMotifTags.insert(tagName)
                            }
                        },
                        onCreateCustomTag: { name, _ in
                            let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !clean.isEmpty { newMotifTags.insert(clean) }
                        }
                    )
                }
            }

            if !newMotifTags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(newMotifTags.sorted(), id: \.self) { t in
                            Button {
                                newMotifTags.remove(t)
                            } label: {
                                HStack(spacing: 4) {
                                    Text("#\(t)")
                                    Image(systemName: "xmark").font(.system(size: 8))
                                }
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(OmniTheme.burgundy.opacity(0.75)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            HStack(spacing: 12) {
                HStack(spacing: 5) {
                    Text("Min / ch:")
                        .font(.system(size: 10.5))
                        .foregroundColor(OmniTheme.textSecondary)
                    TextField("optional", text: $newMotifMinText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11, design: .monospaced))
                        .frame(width: 54)
                        .padding(5)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.65)))
                }

                HStack(spacing: 5) {
                    Text("Max / ch:")
                        .font(.system(size: 10.5))
                        .foregroundColor(OmniTheme.textSecondary)
                    TextField("optional", text: $newMotifMaxText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11, design: .monospaced))
                        .frame(width: 54)
                        .padding(5)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.65)))
                }

                HStack(spacing: 5) {
                    Text("Max gap:")
                        .font(.system(size: 10.5))
                        .foregroundColor(OmniTheme.textSecondary)
                    TextField("3", text: $newMotifGapText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11, design: .monospaced))
                        .frame(width: 40)
                        .padding(5)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.65)))
                }

                Toggle("Count in Notes & Prompts", isOn: $newMotifMatchNotesPrompts)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 10.5))
                    .foregroundColor(OmniTheme.textSecondary)

                Spacer()

                Button("Save Motif") {
                    let typed = newMotifCustomTagInput.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !typed.isEmpty {
                        newMotifTags.insert(typed)
                        newMotifCustomTagInput = ""
                    }
                    vaultStore.createStoryMotif(
                        label: newMotifLabel,
                        matchTags: Array(newMotifTags).sorted(),
                        matchInNotesAndPrompts: newMotifMatchNotesPrompts,
                        minPerChapter: Int(newMotifMinText.trimmingCharacters(in: .whitespacesAndNewlines)),
                        maxPerChapter: Int(newMotifMaxText.trimmingCharacters(in: .whitespacesAndNewlines)),
                        maxGapChapters: Int(newMotifGapText.trimmingCharacters(in: .whitespacesAndNewlines))
                    )
                    newMotifLabel = ""
                    newMotifTags.removeAll()
                    newMotifMinText = ""
                    newMotifMaxText = ""
                    showNewMotifForm = false
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                .pointingHandCursor()
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgCard.opacity(0.45)))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
    }
}
