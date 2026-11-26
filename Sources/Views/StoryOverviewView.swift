import SwiftUI

public struct StoryOverviewView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState

    private let headerHeight: CGFloat = 54
    private let rowHeight: CGFloat = 56
    private let unassignedRowHeight: CGFloat = 48
    private let footerHeight: CGFloat = 40

    private let charColWidth: CGFloat = 206
    private let barColWidth: CGFloat = 140
    private let covColWidth: CGFloat = 52
    private var leftStickyWidth: CGFloat { charColWidth + barColWidth + covColWidth }
    private let chapterColWidth: CGFloat = 76

    public init(vaultStore: VaultStore, navState: NavigationState) {
        self.vaultStore = vaultStore
        self.navState = navState
    }

    public var body: some View {
        let report = vaultStore.storyOverviewReport
        let gapsReport = vaultStore.storyOpenGapsReport
        let analytics = vaultStore.storyComprehensiveAnalytics
        let quotaReport = vaultStore.storyQuotaReport
        let rows = report.sortedRows(
            by: vaultStore.storyOverviewSortMode,
            includeUnused: vaultStore.storyOverviewShowUnusedCast
        )

        VStack(spacing: 0) {
            headerBar(report: report, gapsReport: gapsReport, analytics: analytics, quotaReport: quotaReport)

            Rectangle()
                .fill(OmniTheme.borderSubtle)
                .frame(height: 1)

            if report.chapters.isEmpty && vaultStore.storyOverviewMode != .quotas {
                emptyNoChaptersState
            } else {
                switch vaultStore.storyOverviewMode {
                case .status:
                    StoryOverviewStatusSectionView(
                        vaultStore: vaultStore,
                        navState: navState,
                        analytics: analytics
                    )
                case .castMatrix:
                    if report.totalStoryPages == 0 {
                        emptyNoPagesState(chapterCount: report.chapters.count)
                    } else if rows.isEmpty && report.unassignedTotalPages == 0 {
                        emptyCastState
                    } else {
                        matrixBody(report: report, rows: rows, analytics: analytics)
                    }
                case .quotas:
                    StoryOverviewQuotasView(vaultStore: vaultStore, navState: navState)
                case .openGaps:
                    openGapsBody(gapsReport: gapsReport)
                case .storyDoctor:
                    if report.totalStoryPages == 0 {
                        emptyNoPagesState(chapterCount: report.chapters.count)
                    } else {
                        StoryOverviewDoctorSectionView(
                            vaultStore: vaultStore,
                            navState: navState,
                            analytics: analytics
                        )
                    }
                case .pacingAndMotifs:
                    StoryOverviewPacingMotifsSectionView(
                        vaultStore: vaultStore,
                        navState: navState,
                        analytics: analytics
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Top Header Controls

    private func headerBar(
        report: StoryOverviewReport,
        gapsReport: StoryOpenGapsReport,
        analytics: StoryComprehensiveAnalytics,
        quotaReport: StoryQuotaReport
    ) -> some View {
        HStack(spacing: 8) {
            OmniIcon(.storyboard, size: 14, color: OmniTheme.highlight, hasGlow: true)

            // 6-Mode Overview Segmented Switch
            HStack(spacing: 2) {
                ForEach(StoryOverviewViewMode.allCases) { mode in
                    let active = vaultStore.storyOverviewMode == mode
                    let titleText: String = {
                        switch mode {
                        case .quotas:
                            return quotaReport.isEmpty ? "Quotas" : "Quotas (\(quotaReport.metQuotas)/\(quotaReport.totalQuotas))"
                        case .openGaps: return "Open Gaps (\(gapsReport.totalMissingPages))"
                        case .storyDoctor: return "Story Doctor (\(analytics.activeFindings.count))"
                        default: return mode.label
                        }
                    }()
                    Button {
                        withAnimation(.smooth(duration: 0.16)) {
                            vaultStore.storyOverviewMode = mode
                        }
                    } label: {
                        Text(titleText)
                            .font(.system(size: 10.5, weight: active ? .bold : .semibold))
                            .foregroundColor(active ? .white : OmniTheme.textSecondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(active ? OmniTheme.highlight.opacity(0.85) : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }
            .padding(2)
            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.75)))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))

            Spacer(minLength: 4)

            switch vaultStore.storyOverviewMode {
            case .status:
                Button {
                    vaultStore.copyFullStoryAuditReport()
                } label: {
                    HStack(spacing: 4) {
                        OmniIcon(.copy, size: 10.5, color: OmniTheme.textPrimary)
                        Text("Copy Report")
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

                Button {
                    vaultStore.exportFullStoryAuditReportMarkdown()
                } label: {
                    HStack(spacing: 4) {
                        OmniIcon(.externalLink, size: 10.5, color: .white)
                        Text("Export .md…")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

            case .quotas:
                Button {
                    vaultStore.copyStoryQuotasReport()
                } label: {
                    HStack(spacing: 4) {
                        OmniIcon(.copy, size: 10.5, color: OmniTheme.textPrimary)
                        Text("Copy Report")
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

                Button {
                    vaultStore.exportStoryQuotasReportMarkdown()
                } label: {
                    HStack(spacing: 4) {
                        OmniIcon(.externalLink, size: 10.5, color: .white)
                        Text("Export .md…")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

            case .castMatrix:
                if report.unassignedTotalPages > 0 {
                    Button {
                        vaultStore.storyOverviewSelection = .unassigned(chapterId: nil)
                    } label: {
                        let selected = vaultStore.storyOverviewSelection == .unassigned(chapterId: nil)
                        telemetryPill(
                            text: "\(report.unassignedTotalPages) UNTAGGED",
                            tint: OmniTheme.statusWarning,
                            isHighlighted: selected
                        )
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .omniHelpOverlay(
                        title: "Untagged Story Pages",
                        detail: "\(report.unassignedTotalPages) placed page(s) have no Primary or Co-Star character yet. Click to assign characters in the Inspector.",
                        systemImage: "person.fill.questionmark"
                    )
                }

                // Lead vs Co-Star legend
                HStack(spacing: 8) {
                    HStack(spacing: 4) {
                        Circle().fill(OmniTheme.highlight).frame(width: 6, height: 6)
                        Text("Lead").font(.system(size: 10, weight: .medium)).foregroundColor(OmniTheme.textSecondary)
                    }
                    HStack(spacing: 4) {
                        Circle().fill(OmniTheme.statusWarning).frame(width: 6, height: 6)
                        Text("Co-Star").font(.system(size: 10, weight: .medium)).foregroundColor(OmniTheme.textSecondary)
                    }
                }

                // Sort selector
                Menu {
                    ForEach(StoryOverviewSortMode.allCases) { mode in
                        Button {
                            vaultStore.storyOverviewSortMode = mode
                        } label: {
                            HStack {
                                Text(mode.label)
                                if vaultStore.storyOverviewSortMode == mode {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(OmniTheme.highlight)
                        Text(vaultStore.storyOverviewSortMode.label)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8.5))
                            .foregroundColor(OmniTheme.textMuted)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .pointingHandCursor()

                // Unused cast toggle
                Button {
                    vaultStore.storyOverviewShowUnusedCast.toggle()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: vaultStore.storyOverviewShowUnusedCast ? "eye.fill" : "eye.slash")
                            .font(.system(size: 10))
                            .foregroundColor(vaultStore.storyOverviewShowUnusedCast ? OmniTheme.highlight : OmniTheme.textMuted)
                        Text("Unused (\(report.unusedCastCount))")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(vaultStore.storyOverviewShowUnusedCast ? OmniTheme.textPrimary : OmniTheme.textMuted)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 7)
                            .fill(vaultStore.storyOverviewShowUnusedCast ? OmniTheme.burgundy.opacity(0.4) : OmniTheme.bgDeep.opacity(0.5))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7)
                            .stroke(vaultStore.storyOverviewShowUnusedCast ? OmniTheme.highlight.opacity(0.45) : OmniTheme.borderSubtle, lineWidth: 0.9)
                    )
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .omniHelpOverlay(
                    title: "Unused Cast Filter",
                    detail: "Show or hide project characters who currently appear on 0 placed Story pages.",
                    systemImage: "person.slash"
                )

            case .openGaps:
                HStack(spacing: 4) {
                    ForEach(StoryGapFilterMode.allCases) { filterMode in
                        let selected = vaultStore.storyGapFilterMode == filterMode
                        Button {
                            vaultStore.storyGapFilterMode = filterMode
                        } label: {
                            Text(filterMode.label)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(selected ? .white : OmniTheme.textSecondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 7)
                                        .fill(selected ? OmniTheme.burgundy.opacity(0.75) : OmniTheme.bgDeep.opacity(0.6))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7)
                                        .stroke(selected ? OmniTheme.highlight.opacity(0.55) : OmniTheme.borderSubtle, lineWidth: 0.9)
                                )
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }

                Button {
                    vaultStore.copyOpenGapsShotList()
                } label: {
                    HStack(spacing: 5) {
                        OmniIcon(.copy, size: 11, color: .white)
                        Text("Copy Shot List")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

            case .storyDoctor:
                HStack(spacing: 6) {
                    telemetryPill(
                        text: "\(analytics.healthScore.activeErrorCount) ERR",
                        tint: analytics.healthScore.activeErrorCount > 0 ? OmniTheme.highlight : OmniTheme.textMuted,
                        isHighlighted: false
                    )
                    telemetryPill(
                        text: "\(analytics.healthScore.activeWarningCount) WARN",
                        tint: analytics.healthScore.activeWarningCount > 0 ? OmniTheme.statusWarning : OmniTheme.textMuted,
                        isHighlighted: false
                    )
                    telemetryPill(
                        text: "\(analytics.healthScore.activeInfoCount) INFO",
                        tint: OmniTheme.textSecondary,
                        isHighlighted: false
                    )
                }

            case .pacingAndMotifs:
                HStack(spacing: 6) {
                    telemetryPill(
                        text: "\(analytics.totalWords) WORDS",
                        tint: OmniTheme.textSecondary,
                        isHighlighted: false
                    )
                    telemetryPill(
                        text: "\(analytics.motifRows.count) MOTIFS",
                        tint: OmniTheme.highlight,
                        isHighlighted: false
                    )
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func telemetryPill(text: String, tint: Color, isHighlighted: Bool) -> some View {
        Text(text)
            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
            .foregroundColor(isHighlighted ? .white : tint)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(isHighlighted ? tint.opacity(0.55) : tint.opacity(0.12)))
            .overlay(Capsule().stroke(tint.opacity(isHighlighted ? 0.85 : 0.35), lineWidth: 0.8))
    }

    // MARK: - Matrix Table

    private func matrixBody(
        report: StoryOverviewReport,
        rows: [StoryCharacterOverviewRow],
        analytics: StoryComprehensiveAnalytics
    ) -> some View {
        GeometryReader { geo in
            let rightViewportWidth = max(200, geo.size.width - 28 - leftStickyWidth - 1)
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top, spacing: 0) {
                        leftFixedColumns(report: report, rows: rows)
                            .frame(width: leftStickyWidth)

                        Rectangle()
                            .fill(OmniTheme.borderSubtle)
                            .frame(width: 1)

                        ScrollView(.horizontal, showsIndicators: true) {
                            rightChapterColumns(report: report, rows: rows)
                                .frame(minWidth: rightViewportWidth, alignment: .topLeading)
                        }
                    }

                    StoryCharacterPairingsSectionView(vaultStore: vaultStore, analytics: analytics)
                }
                .padding(14)
            }
        }
    }

    // MARK: Left Fixed Cast & Screen-Time Columns

    private func leftFixedColumns(report: StoryOverviewReport, rows: [StoryCharacterOverviewRow]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Column headers
            HStack(spacing: 0) {
                Text("CHARACTER")
                    .frame(width: charColWidth, alignment: .leading)
                Text("SCREEN TIME")
                    .frame(width: barColWidth, alignment: .leading)
                Text("CH.")
                    .frame(width: covColWidth, alignment: .center)
            }
            .font(.system(size: 9, weight: .bold, design: .monospaced))
            .tracking(1.1)
            .foregroundColor(OmniTheme.textMuted)
            .padding(.horizontal, 10)
            .frame(width: leftStickyWidth, height: headerHeight, alignment: .center)
            .background(OmniTheme.bgDeep.opacity(0.75))
            .overlay(alignment: .bottom) {
                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
            }

            // Character rows
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                leftCharacterRow(row: row, index: index)
            }

            // Unassigned row
            if report.unassignedTotalPages > 0 {
                leftUnassignedRow(report: report)
            }

            // Footer totals row
            HStack(spacing: 0) {
                Text("CHAPTER TOTALS")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .tracking(1.0)
                    .foregroundColor(OmniTheme.textSecondary)
                    .frame(width: charColWidth, alignment: .leading)

                Text("\(report.totalStoryPages) pages")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textPrimary)
                    .frame(width: barColWidth, alignment: .leading)

                Text("\(report.chapters.count)")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(OmniTheme.textSecondary)
                    .frame(width: covColWidth, alignment: .center)
            }
            .padding(.horizontal, 10)
            .frame(width: leftStickyWidth, height: footerHeight, alignment: .center)
            .background(OmniTheme.bgDeep.opacity(0.68))
            .overlay(alignment: .top) {
                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
            }
        }
        .background(OmniTheme.bgCard.opacity(0.45))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(OmniTheme.borderSubtle, lineWidth: 0.9)
        )
    }

    private func leftCharacterRow(row: StoryCharacterOverviewRow, index: Int) -> some View {
        let isRowSelected = vaultStore.storyOverviewSelection?.characterId == row.character.id
        let isExactWholeCharSelected = vaultStore.storyOverviewSelection == .character(characterId: row.character.id, chapterId: nil)
        let portrait = row.character.portraitAssetId.flatMap { vaultStore.asset(forId: $0) }
        let baseBg: Color = isRowSelected
            ? OmniTheme.burgundy.opacity(isExactWholeCharSelected ? 0.52 : 0.34)
            : (index.isMultiple(of: 2) ? OmniTheme.bgCard.opacity(0.32) : OmniTheme.bgDeep.opacity(0.28))

        return Button {
            vaultStore.storyOverviewSelection = .character(characterId: row.character.id, chapterId: nil)
        } label: {
            HStack(spacing: 0) {
                // Character portrait + name
                HStack(spacing: 9) {
                    Group {
                        if let portrait {
                            ComicPageThumbnailView(cacheKey: portrait.id, fileURL: portrait.fileURL, maxPixelSize: 160, cornerRadius: 5)
                        } else {
                            ZStack {
                                OmniTheme.burgundy.opacity(row.isUnused ? 0.28 : 0.55)
                                Text(String(row.character.name.prefix(1)).uppercased())
                                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                    .foregroundColor(row.isUnused ? OmniTheme.textMuted : OmniTheme.highlight)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                        }
                    }
                    .frame(width: 24, height: 36)
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(OmniTheme.highlight.opacity(row.isUnused ? 0.18 : 0.4), lineWidth: 0.8))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.character.name)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(row.isUnused ? OmniTheme.textMuted : OmniTheme.textPrimary)
                            .lineLimit(1)

                        let subtitle: String = {
                            if row.isUnused {
                                return row.character.role.isEmpty ? "Unused in Story" : "\(row.character.role) · Unused"
                            }
                            return row.character.role.isEmpty ? "Cast member" : row.character.role
                        }()
                        Text(subtitle)
                            .font(.system(size: 9.5))
                            .foregroundColor(OmniTheme.textMuted)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)
                }
                .frame(width: charColWidth - 10, alignment: .leading)

                // Screen-time stacked bar + Lead/Co-Star split
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 4) {
                        Text("\(row.totalPages)p")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(row.isUnused ? OmniTheme.textMuted : OmniTheme.textPrimary)
                        Text("·")
                            .font(.system(size: 10))
                            .foregroundColor(OmniTheme.textMuted)
                        Text(formatPercent(row.screenTimePercent))
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(row.isUnused ? OmniTheme.textMuted : OmniTheme.highlight)
                        Spacer(minLength: 2)
                    }

                    stackedScreenTimeBar(leadPercent: row.leadPercent, coStarPercent: row.coStarPercent)
                        .frame(width: barColWidth - 18, height: 5)

                    HStack(spacing: 6) {
                        Text("\(row.leadPages)L")
                            .foregroundColor(row.leadPages > 0 ? OmniTheme.highlight.opacity(0.9) : OmniTheme.textMuted.opacity(0.6))
                        Text("·")
                            .foregroundColor(OmniTheme.textMuted.opacity(0.5))
                        Text("\(row.coStarPages)C")
                            .foregroundColor(row.coStarPages > 0 ? OmniTheme.statusWarning : OmniTheme.textMuted.opacity(0.6))
                        if let firstPg = row.firstAppearancePageNumber {
                            Text("· p.\(firstPg)+")
                                .foregroundColor(OmniTheme.textMuted)
                        }
                    }
                    .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                }
                .frame(width: barColWidth, alignment: .leading)

                // Chapters appeared in
                Text("\(row.chaptersPresentCount)/\(row.totalChaptersCount)")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(row.isUnused ? OmniTheme.textMuted : OmniTheme.textSecondary)
                    .frame(width: covColWidth, alignment: .center)
            }
            .padding(.leading, 10)
            .frame(width: leftStickyWidth, height: rowHeight, alignment: .center)
            .background(baseBg)
            .overlay(alignment: .leading) {
                if isRowSelected {
                    Rectangle()
                        .fill(OmniTheme.highlight)
                        .frame(width: 3)
                }
            }
            .overlay(alignment: .bottom) {
                Rectangle().fill(OmniTheme.borderSubtle.opacity(0.5)).frame(height: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .opacity(row.isUnused ? 0.72 : 1.0)
    }

    private func stackedScreenTimeBar(leadPercent: Double, coStarPercent: Double) -> some View {
        GeometryReader { geo in
            let w = geo.size.width
            let leadRatio = min(1.0, max(0.0, leadPercent / 100.0))
            let coRatio = min(1.0 - leadRatio, max(0.0, coStarPercent / 100.0))
            let leadW = w * CGFloat(leadRatio)
            let coW = w * CGFloat(coRatio)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(OmniTheme.bgDeep.opacity(0.85))
                HStack(spacing: 0) {
                    if leadW > 0 {
                        Rectangle()
                            .fill(OmniTheme.highlight)
                            .frame(width: max(2, leadW))
                    }
                    if coW > 0 {
                        Rectangle()
                            .fill(OmniTheme.statusWarning)
                            .frame(width: max(2, coW))
                    }
                }
                .clipShape(Capsule())
            }
        }
    }

    private func leftUnassignedRow(report: StoryOverviewReport) -> some View {
        let isSelected = vaultStore.storyOverviewSelection?.isUnassigned == true
        let isWholeSelected = vaultStore.storyOverviewSelection == .unassigned(chapterId: nil)

        return Button {
            vaultStore.storyOverviewSelection = .unassigned(chapterId: nil)
        } label: {
            HStack(spacing: 0) {
                HStack(spacing: 9) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(OmniTheme.statusWarning.opacity(0.18))
                        Image(systemName: "questionmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(OmniTheme.statusWarning)
                    }
                    .frame(width: 24, height: 32)
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(OmniTheme.statusWarning.opacity(0.45), lineWidth: 0.8))

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Unassigned")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(OmniTheme.statusWarning)
                        Text("No character tagged")
                            .font(.system(size: 9.5))
                            .foregroundColor(OmniTheme.textMuted)
                    }

                    Spacer(minLength: 4)
                }
                .frame(width: charColWidth - 10, alignment: .leading)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 4) {
                        Text("\(report.unassignedTotalPages)p")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.statusWarning)
                        Text("·")
                            .foregroundColor(OmniTheme.textMuted)
                        Text(formatPercent(report.unassignedPercent))
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(OmniTheme.statusWarning.opacity(0.9))
                    }

                    GeometryReader { geo in
                        let w = geo.size.width * CGFloat(min(1.0, max(0.0, report.unassignedPercent / 100.0)))
                        ZStack(alignment: .leading) {
                            Capsule().fill(OmniTheme.bgDeep.opacity(0.85))
                            if w > 0 {
                                Capsule()
                                    .fill(OmniTheme.statusWarning)
                                    .frame(width: max(2, w))
                            }
                        }
                    }
                    .frame(width: barColWidth - 18, height: 5)
                }
                .frame(width: barColWidth, alignment: .leading)

                let unassignedChapters = report.unassignedCellsByChapterId.values.filter { $0.totalCount > 0 }.count
                Text("\(unassignedChapters)/\(report.chapters.count)")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(OmniTheme.statusWarning.opacity(0.9))
                    .frame(width: covColWidth, alignment: .center)
            }
            .padding(.leading, 10)
            .frame(width: leftStickyWidth, height: unassignedRowHeight, alignment: .center)
            .background(
                isSelected
                    ? OmniTheme.statusWarning.opacity(isWholeSelected ? 0.16 : 0.10)
                    : OmniTheme.statusWarning.opacity(0.04)
            )
            .overlay(alignment: .leading) {
                if isSelected {
                    Rectangle()
                        .fill(OmniTheme.statusWarning)
                        .frame(width: 3)
                }
            }
            .overlay(alignment: .bottom) {
                Rectangle().fill(OmniTheme.borderSubtle.opacity(0.5)).frame(height: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    // MARK: Right Scrollable Chapter Columns

    private func rightChapterColumns(report: StoryOverviewReport, rows: [StoryCharacterOverviewRow]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Chapter headers
            HStack(spacing: 0) {
                ForEach(report.chapters) { col in
                    VStack(spacing: 3) {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(Color(hex: col.chapter.colorHex))
                                .frame(width: 6, height: 6)
                            Text("CH \(String(format: "%02d", col.chapterNumber))")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textPrimary)
                        }
                        Text(col.chapter.title)
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundColor(OmniTheme.textSecondary)
                            .lineLimit(1)
                            .padding(.horizontal, 5)
                        Text("\(col.totalPlacedPages)p")
                            .font(.system(size: 8.5, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)
                    }
                    .frame(width: chapterColWidth, height: headerHeight)
                    .background(OmniTheme.bgDeep.opacity(0.75))
                    .overlay(alignment: .trailing) {
                        Rectangle().fill(OmniTheme.borderSubtle.opacity(0.4)).frame(width: 1)
                    }
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
                    }
                    .omniHelpOverlay(
                        title: String(format: "Chapter %02d · %@", col.chapterNumber, col.chapter.title),
                        detail: "\(col.totalPlacedPages) placed / \(col.targetPages) target page(s) · \(col.finishedPages) Finished ✓",
                        systemImage: "book.pages"
                    )
                }
            }

            // Character × Chapter cells
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                HStack(spacing: 0) {
                    ForEach(report.chapters) { col in
                        let cell = row.cellsByChapterId[col.id] ?? StoryOverviewCellStats(
                            characterId: row.character.id,
                            chapterId: col.id,
                            chapterNumber: col.chapterNumber,
                            chapterTitle: col.chapter.title,
                            leadCount: 0,
                            coStarCount: 0,
                            chapterTotalPages: col.totalPlacedPages
                        )
                        matrixCell(row: row, col: col, cell: cell, rowIndex: index, maxCellCount: report.maxCellCount)
                    }
                }
                .opacity(row.isUnused ? 0.72 : 1.0)
            }

            // Unassigned × Chapter cells
            if report.unassignedTotalPages > 0 {
                HStack(spacing: 0) {
                    ForEach(report.chapters) { col in
                        let cell = report.unassignedCellsByChapterId[col.id]
                        let count = cell?.totalCount ?? 0
                        let isCellSelected = vaultStore.storyOverviewSelection == .unassigned(chapterId: col.id)
                        let isRowSelected = vaultStore.storyOverviewSelection == .unassigned(chapterId: nil)

                        Button {
                            vaultStore.storyOverviewSelection = .unassigned(chapterId: col.id)
                        } label: {
                            ZStack {
                                if count > 0 {
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(OmniTheme.statusWarning.opacity(0.24))
                                        .padding(5)
                                    Text("\(count)")
                                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                                        .foregroundColor(OmniTheme.statusWarning)
                                } else {
                                    Text("·")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(OmniTheme.textMuted.opacity(0.4))
                                }
                            }
                            .frame(width: chapterColWidth, height: unassignedRowHeight)
                            .background(
                                isRowSelected
                                    ? OmniTheme.statusWarning.opacity(0.08)
                                    : OmniTheme.statusWarning.opacity(0.03)
                            )
                            .overlay {
                                if isCellSelected {
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .stroke(OmniTheme.statusWarning, lineWidth: 1.6)
                                        .padding(4)
                                }
                            }
                            .overlay(alignment: .trailing) {
                                Rectangle().fill(OmniTheme.borderSubtle.opacity(0.35)).frame(width: 1)
                            }
                            .overlay(alignment: .bottom) {
                                Rectangle().fill(OmniTheme.borderSubtle.opacity(0.5)).frame(height: 1)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .omniHelpOverlay(
                            title: String(format: "Untagged · Ch %02d %@", col.chapterNumber, col.chapter.title),
                            detail: count == 0
                                ? "All pages in this chapter have characters assigned."
                                : "\(count) placed page(s) in this chapter have no character assigned (\(formatPercent(cell?.chapterSharePercent ?? 0)) of chapter).",
                            systemImage: "person.fill.questionmark"
                        )
                    }
                }
            }

            // Footer totals row
            HStack(spacing: 0) {
                ForEach(report.chapters) { col in
                    Text("\(col.totalPlacedPages)p")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundColor(col.totalPlacedPages > 0 ? OmniTheme.textPrimary : OmniTheme.textMuted)
                        .frame(width: chapterColWidth, height: footerHeight)
                        .background(OmniTheme.bgDeep.opacity(0.68))
                        .overlay(alignment: .trailing) {
                            Rectangle().fill(OmniTheme.borderSubtle.opacity(0.35)).frame(width: 1)
                        }
                        .overlay(alignment: .top) {
                            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
                        }
                }
            }
        }
        .background(OmniTheme.bgCard.opacity(0.32))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(OmniTheme.borderSubtle, lineWidth: 0.9)
        )
    }

    private func matrixCell(
        row: StoryCharacterOverviewRow,
        col: StoryChapterOverviewColumn,
        cell: StoryOverviewCellStats,
        rowIndex: Int,
        maxCellCount: Int
    ) -> some View {
        let isCellSelected = vaultStore.storyOverviewSelection == .character(characterId: row.character.id, chapterId: col.id)
        let isRowSelected = vaultStore.storyOverviewSelection == .character(characterId: row.character.id, chapterId: nil)
        let rowBg: Color = isRowSelected
            ? OmniTheme.burgundy.opacity(0.28)
            : (rowIndex.isMultiple(of: 2) ? OmniTheme.bgCard.opacity(0.24) : OmniTheme.bgDeep.opacity(0.20))

        let ratio = Double(cell.totalCount) / Double(max(1, maxCellCount))
        let isPureCoStar = cell.leadCount == 0 && cell.coStarCount > 0
        let cellFillColor: Color = isPureCoStar
            ? OmniTheme.statusWarning.opacity(0.18 + ratio * 0.42)
            : OmniTheme.highlight.opacity(0.18 + ratio * 0.56)

        return Button {
            vaultStore.storyOverviewSelection = .character(characterId: row.character.id, chapterId: col.id)
        } label: {
            ZStack {
                if cell.totalCount > 0 {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(cellFillColor)
                        .padding(5)

                    VStack(spacing: 1) {
                        Text("\(cell.totalCount)")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundColor(isPureCoStar ? OmniTheme.statusWarning : .white)

                        if cell.coStarCount > 0 {
                            Text("+\(cell.coStarCount)c")
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.statusWarning)
                        }
                    }
                } else {
                    Text("·")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(OmniTheme.textMuted.opacity(0.35))
                }
            }
            .frame(width: chapterColWidth, height: rowHeight)
            .background(rowBg)
            .overlay {
                if isCellSelected {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .stroke(OmniTheme.highlight, lineWidth: 1.8)
                        .padding(4)
                }
            }
            .overlay(alignment: .trailing) {
                Rectangle().fill(OmniTheme.borderSubtle.opacity(0.35)).frame(width: 1)
            }
            .overlay(alignment: .bottom) {
                Rectangle().fill(OmniTheme.borderSubtle.opacity(0.5)).frame(height: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .omniHelpOverlay(
            title: String(format: "%@ · Ch %02d %@", row.character.name, col.chapterNumber, col.chapter.title),
            detail: cell.totalCount == 0
                ? "0 appearances in this chapter."
                : "\(cell.totalCount) page(s) — \(cell.leadCount) Lead · \(cell.coStarCount) Co-Star (\(formatPercent(cell.chapterSharePercent)) of chapter)",
            systemImage: "person.crop.rectangle"
        )
    }

    // MARK: - Open Gaps Checklist Body

    @ViewBuilder
    private func openGapsBody(gapsReport: StoryOpenGapsReport) -> some View {
        let groups = gapsReport.filteredGroups(by: vaultStore.storyGapFilterMode)

        if groups.isEmpty {
            VStack(spacing: 12) {
                OmniIcon(.checklist, size: 34, color: OmniTheme.statusSuccess, hasGlow: true)
                Text(gapsReport.totalOpenBeatCount == 0 ? "All Template Beats Filled ✓" : "No Completely Empty Beats")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(OmniTheme.textPrimary)
                Text(
                    gapsReport.totalOpenBeatCount == 0
                        ? "Every Beat in your Story Chapters meets or exceeds its target page count (\(gapsReport.totalPlacedPages)/\(gapsReport.totalTargetPages) pages)."
                        : "Every Beat has at least 1 page placed. Switch to 'All Gaps' to see Beats still below target pages."
                )
                .font(.system(size: 12))
                .foregroundColor(OmniTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)

                if vaultStore.storyGapFilterMode == .emptyOnly && gapsReport.partialBeatCount > 0 {
                    Button("Show All Gaps (\(gapsReport.totalOpenBeatCount))") {
                        vaultStore.storyGapFilterMode = .allGaps
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                    .pointingHandCursor()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(groups) { group in
                        chapterGapCard(group: group)
                    }
                }
                .padding(16)
            }
        }
    }

    private func chapterGapCard(group: StoryChapterGapGroup) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle()
                    .fill(Color(hex: group.chapter.colorHex))
                    .frame(width: 8, height: 8)

                Text(String(format: "CH %02d · %@", group.chapterNumber, group.chapter.title))
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(OmniTheme.textPrimary)
                    .lineLimit(1)

                Spacer()

                Text("\(group.placedPages)/\(group.targetPages)p placed")
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundColor(OmniTheme.textSecondary)

                Text("+\(group.missingPages) missing")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.statusWarning)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(OmniTheme.statusWarning.opacity(0.14)))
                    .overlay(Capsule().stroke(OmniTheme.statusWarning.opacity(0.45), lineWidth: 0.8))
            }

            let purposeTrimmed = group.chapter.purpose.trimmingCharacters(in: .whitespacesAndNewlines)
            if !purposeTrimmed.isEmpty {
                Text(purposeTrimmed)
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textMuted)
                    .lineLimit(2)
            }

            VStack(spacing: 6) {
                ForEach(group.beatGaps) { gap in
                    Button {
                        jumpToGap(gap)
                    } label: {
                        HStack(spacing: 10) {
                            Text(gap.isEmpty ? "EMPTY" : "PARTIAL")
                                .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                                .foregroundColor(gap.isEmpty ? .white : .black)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule()
                                        .fill(gap.isEmpty ? OmniTheme.highlight : OmniTheme.statusWarning)
                                )
                                .frame(width: 60, alignment: .center)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(gap.beat.title)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(1)

                                let descTrimmed = gap.beat.description.trimmingCharacters(in: .whitespacesAndNewlines)
                                if !descTrimmed.isEmpty {
                                    Text(descTrimmed)
                                        .font(.system(size: 10.5))
                                        .foregroundColor(OmniTheme.textSecondary)
                                        .lineLimit(2)
                                }
                            }

                            Spacer(minLength: 8)

                            VStack(alignment: .trailing, spacing: 1) {
                                Text("\(gap.placedPages)/\(gap.targetPages)p")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(OmniTheme.textPrimary)
                                Text("\(gap.missingPages) needed")
                                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                    .foregroundColor(gap.isEmpty ? OmniTheme.highlight : OmniTheme.statusWarning)
                            }

                            Text("Jump →")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.burgundy.opacity(0.9)))
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.7))
                        }
                        .padding(9)
                        .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgCard.opacity(0.48)))
                        .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(OmniTheme.bgDeep.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }

    private func jumpToGap(_ gap: StoryBeatGap) {
        vaultStore.selectedChapterId = gap.chapter.id
        vaultStore.selectedBeatId = gap.beat.id
        vaultStore.selectedPlacementId = nil
        vaultStore.isStoryVaultDrawerOpen = true
        navState.openSubTab("story.chapters", in: .story)
    }

    // MARK: - Empty States

    private var emptyNoChaptersState: some View {
        VStack(spacing: 12) {
            OmniIcon(.storyboard, size: 32, color: OmniTheme.highlight, hasGlow: true)
            Text("No Story Chapters Yet")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(OmniTheme.textPrimary)
            Text("Create chapters or apply a Story Template to map character screen time across your comic.")
                .font(.system(size: 12))
                .foregroundColor(OmniTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 400)
            HStack(spacing: 10) {
                Button("Open Story Chapters") {
                    navState.openSubTab("story.chapters", in: .story)
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.redGradient))
                .pointingHandCursor()

                Button("Browse Templates") {
                    navState.openSubTab("story.templates", in: .story)
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgDeep.opacity(0.65)))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
                .pointingHandCursor()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func emptyNoPagesState(chapterCount: Int) -> some View {
        VStack(spacing: 12) {
            OmniIcon(.tree, size: 32, color: OmniTheme.highlight, hasGlow: true)
            Text("No Pages Placed in Story Beats Yet")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(OmniTheme.textPrimary)
            Text("You have \(chapterCount) chapter(s) ready. Drag Vault images into Beats in Story → Chapters to track character screen time.")
                .font(.system(size: 12))
                .foregroundColor(OmniTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            Button("Go to Story Chapters") {
                navState.openSubTab("story.chapters", in: .story)
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.redGradient))
            .pointingHandCursor()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyCastState: some View {
        VStack(spacing: 12) {
            OmniIcon(.characters, size: 32, color: OmniTheme.highlight, hasGlow: true)
            Text("No Characters in Project Cast")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(OmniTheme.textPrimary)
            Text("Create characters in Characters → Roster or turn on 'Unused' to inspect cast presence.")
                .font(.system(size: 12))
                .foregroundColor(OmniTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 400)
            Button("Open Characters") {
                navState.openSubTab("characters.roster", in: .characters)
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.redGradient))
            .pointingHandCursor()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func formatPercent(_ pct: Double) -> String {
        if pct <= 0 { return "0%" }
        if pct < 10.0 { return String(format: "%.1f%%", pct) }
        return String(format: "%.0f%%", pct)
    }
}
