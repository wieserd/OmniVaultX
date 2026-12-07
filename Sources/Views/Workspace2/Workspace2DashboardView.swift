import SwiftUI

public struct Workspace2DashboardView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var w2Store: Workspace2Store

    @State private var configDraft: W2ProjectConfig = W2ProjectConfig(projectId: "")
    @State private var deadlineDateDraft: Date = Date()
    @State private var hasDeadlineDraft: Bool = false
    @State private var deadlineReasonDraft: String = ""
    @State private var showDeadlineHistory: Bool = false

    public init(navState: NavigationState, w2Store: Workspace2Store) {
        self.navState = navState
        self.w2Store = w2Store
    }

    public var body: some View {
        let report = w2Store.diagnosticsReport

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                nextActionBanner(report: report)

                kpiRow(report: report)

                blueprintSettingsCard

                chaptersAtAGlanceCard(report: report)
            }
            .padding(18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
        .onAppear { syncDraftFromStore() }
        .onChange(of: w2Store.projectConfig) { _, _ in
            syncDraftFromStore()
        }
    }

    private func syncDraftFromStore() {
        let cfg = w2Store.projectConfig
        configDraft = cfg
        if let parsed = W2ProjectConfig.parseISODate(cfg.targetDeadline) {
            deadlineDateDraft = parsed
            hasDeadlineDraft = true
        } else {
            deadlineDateDraft = Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date()
            hasDeadlineDraft = false
        }
        deadlineReasonDraft = ""
    }

    // MARK: - Next Action Banner

    private func nextActionBanner(report: W2DiagnosticsReport) -> some View {
        HStack(spacing: 14) {
            OmniIcon(.sparkle, size: 22, color: OmniTheme.highlight, hasGlow: true)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text("RECOMMENDED NEXT ACTION")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .tracking(1.1)
                        .foregroundColor(OmniTheme.highlight)

                    W2PillBadge(report.tMinus14Status.headline, color: phaseColor(report.tMinus14Status.phase))
                }

                Text(report.nextActionHeadline)
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundColor(OmniTheme.textPrimary)

                Text(report.nextActionDetail)
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textSecondary)
            }

            Spacer()

            if report.nextActionTab != .dashboard {
                Button {
                    navState.selectW2Tab(report.nextActionTab)
                } label: {
                    HStack(spacing: 6) {
                        Text("Open \(report.nextActionTab.title)")
                        Image(systemName: "arrow.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
        }
        .padding(14)
        .glassCard(cornerRadius: 12, isSelected: true)
    }

    // MARK: - KPI Cards

    private func kpiRow(report: W2DiagnosticsReport) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: 10)], spacing: 10) {
            kpiCard(
                label: "PLANNED CHAPTERS",
                value: "\(report.chapterCount)",
                footnote: report.overStandardChapterCount + report.overMaxChapterCount > 0
                    ? "\(report.overStandardChapterCount + report.overMaxChapterCount) length alert(s)"
                    : "Within 10-12p standard",
                accent: (report.overMaxChapterCount > 0) ? OmniTheme.statusWarning : OmniTheme.statusSuccess
            )
            kpiCard(
                label: "PAGES SELECTED",
                value: "\(report.selectedPages)/\(report.totalPages)",
                footnote: "\(report.pagesWithCandidates) with candidates",
                accent: OmniTheme.highlight
            )
            kpiCard(
                label: "MISSING SPECS",
                value: "\(report.missingSpecPages)",
                footnote: "\(report.missingChangePages) missing diff note(s)",
                accent: report.missingSpecPages > 0 ? OmniTheme.statusWarning : OmniTheme.statusSuccess
            )
            kpiCard(
                label: "CHARACTERS READY",
                value: "\(report.characterCount - report.charactersMissingBaselineCount)/\(report.characterCount)",
                footnote: "\(report.charactersMissingRefCount) missing ref sheets",
                accent: report.charactersMissingBaselineCount == 0 && report.characterCount > 0 ? OmniTheme.statusSuccess : OmniTheme.statusWarning
            )
            kpiCard(
                label: "COMPLEXITY ALERTS",
                value: "\(report.multiCharRiskPages + report.complexBackgroundRiskPages)",
                footnote: "\(report.multiCharRiskPages) >1 char · \(report.complexBackgroundRiskPages) detailed BG",
                accent: (report.multiCharRiskPages + report.complexBackgroundRiskPages) > 0 ? OmniTheme.statusWarning : OmniTheme.textSecondary
            )
        }
    }

    private func kpiCard(label: String, value: String, footnote: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .tracking(0.8)
                .foregroundColor(OmniTheme.textMuted)

            Text(value)
                .font(.system(size: 20, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textPrimary)

            Text(footnote)
                .font(.system(size: 10.5))
                .foregroundColor(accent)
                .lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 11)
    }

    // MARK: - Blueprint Settings Card

    private var blueprintSettingsCard: some View {
        OmniCollapsibleCard(
            id: "w2.dashboard.blueprintSettings",
            title: "PROJECT BLUEPRINT & T-14 DEADLINE GATE",
            icon: .settings,
            defaultExpanded: true
        ) {
            Button("Save Settings") {
                commitConfigDraft()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
            .pointingHandCursor()
        } content: {
            VStack(alignment: .leading, spacing: 14) {
                // Timeline & T-14 Freeze Section
                VStack(alignment: .leading, spacing: 8) {
                    Text("SCHEDULE & T-14 FREEZE")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.highlight)

                    HStack(spacing: 12) {
                        Toggle("Set Target Deadline", isOn: $hasDeadlineDraft)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)

                        if hasDeadlineDraft {
                            OmniDatePicker(selection: $deadlineDateDraft)

                            let previewISO = W2ProjectConfig.formatISODate(W2ProjectConfig.localCalendarDayStart(for: deadlineDateDraft))
                            if let freezeISO = W2ProjectConfig.computeTMinus14Date(from: previewISO) {
                                W2PillBadge("T-14 Freeze: \(freezeISO)", color: OmniTheme.statusWarning, icon: "lock.shield")
                            }
                        } else {
                            Text("Enable to activate automatic 14-day pre-release freeze window")
                                .font(.system(size: 11))
                                .foregroundColor(OmniTheme.textMuted)
                        }
                        Spacer()
                    }

                    if hasDeadlineDraft {
                        TextField("Reason for setting/updating deadline (recorded cleanly in deadline history)…", text: $deadlineReasonDraft)
                            .textFieldStyle(.plain)
                            .font(.system(size: 11))
                            .foregroundColor(OmniTheme.textPrimary)
                            .padding(8)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                    }

                    if !w2Store.projectConfig.deadlineHistory.isEmpty {
                        DisclosureGroup("Deadline History (\(w2Store.projectConfig.deadlineHistory.count))", isExpanded: $showDeadlineHistory) {
                            VStack(alignment: .leading, spacing: 5) {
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
                                    .padding(.vertical, 2)
                                }
                            }
                            .padding(.top, 4)
                        }
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(OmniTheme.textSecondary)
                    }
                }

                Divider().background(OmniTheme.borderSubtle)

                // Format & Print Defaults
                VStack(alignment: .leading, spacing: 8) {
                    Text("PUBLICATION & CHAPTER STANDARDS")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.highlight)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 195), spacing: 10)], spacing: 10) {
                        labeledControl("FORMAT") {
                            OmniDropdownMenu(
                                selection: $configDraft.publicationFormat,
                                options: [
                                    ("Manga / Comic", "Manga / Comic"),
                                    ("Print Tankobon", "Print Tankobon"),
                                    ("Illustrated Book", "Illustrated Book"),
                                    ("Graphic Novella", "Graphic Novella")
                                ]
                            )
                        }
                        labeledControl("COLOR SPACE") {
                            OmniDropdownMenu(
                                selection: $configDraft.colorSpace,
                                options: [
                                    ("Grayscale", "Grayscale (B&W Ink)"),
                                    ("RGB", "RGB"),
                                    ("CMYK", "CMYK Print")
                                ]
                            )
                        }
                        labeledControl("READING DIRECTION") {
                            OmniDropdownMenu(
                                selection: $configDraft.readingDirection,
                                options: [
                                    ("RTL", "RTL (Japanese Manga)"),
                                    ("LTR", "LTR (Western)")
                                ]
                            )
                        }
                        labeledControl("DEFAULT PAGES / CHAPTER") {
                            OmniStepper(
                                value: $configDraft.defaultPagesPerChapter,
                                in: 4...24,
                                step: 2,
                                showsValue: true,
                                valueText: "\(configDraft.defaultPagesPerChapter)p"
                            )
                        }
                        labeledControl("MAX CHAPTER GUARDRAIL") {
                            OmniStepper(
                                value: $configDraft.softWarnMaxPagesPerChapter,
                                in: 8...36,
                                step: 2,
                                showsValue: true,
                                valueText: "\(configDraft.softWarnMaxPagesPerChapter)p"
                            )
                        }
                        labeledControl("TRIM SIZE (MM) & DPI") {
                            HStack(spacing: 6) {
                                Text("\(Int(configDraft.trimWidthMm))×\(Int(configDraft.trimHeightMm))mm · +\(Int(configDraft.bleedMm))mm · \(configDraft.dpi)dpi")
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .foregroundColor(OmniTheme.textPrimary)
                                Spacer()
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
                        }
                    }
                }

                Divider().background(OmniTheme.borderSubtle)

                // Global Prompt Builder Defaults
                VStack(alignment: .leading, spacing: 8) {
                    Text("GLOBAL PROMPT BUILDER DEFAULTS ([STYLE] & [CONSTRAINTS])")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.highlight)

                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("GLOBAL [STYLE]")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                            TextEditor(text: $configDraft.globalStylePrompt)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(OmniTheme.textPrimary)
                                .scrollContentBackground(.hidden)
                                .frame(height: 58)
                                .padding(6)
                                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
                                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("GLOBAL [CONSTRAINTS]")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                            TextEditor(text: $configDraft.globalConstraintsPrompt)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(OmniTheme.textPrimary)
                                .scrollContentBackground(.hidden)
                                .frame(height: 58)
                                .padding(6)
                                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.8)))
                                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                        }
                    }
                }
            }
        }
    }

    private func commitConfigDraft() {
        var next = configDraft
        if hasDeadlineDraft {
            let localStart = W2ProjectConfig.localCalendarDayStart(for: deadlineDateDraft)
            next.targetDeadline = W2ProjectConfig.formatISODate(localStart)
        } else {
            next.targetDeadline = nil
        }
        w2Store.updateProjectConfig(next, deadlineChangeReason: deadlineReasonDraft)
    }

    // MARK: - Chapters At A Glance

    private func chaptersAtAGlanceCard(report: W2DiagnosticsReport) -> some View {
        OmniCollapsibleCard(
            id: "w2.dashboard.chaptersAtAGlance",
            title: "CHAPTERS AT A GLANCE",
            icon: .storyboard,
            defaultExpanded: true
        ) {
            Button("Open Planner") {
                navState.selectW2Tab(.planner)
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(OmniTheme.highlight)
            .pointingHandCursor()
        } content: {
            if w2Store.sections.isEmpty || w2Store.chapters.isEmpty {
                HStack {
                    Text("No sections or chapters planned yet. Create your first Section & 12-Page Chapter in the Planner.")
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textSecondary)
                    Spacer()
                }
                .padding(.vertical, 6)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(w2Store.sections) { section in
                        let sectionChapters = w2Store.chapters(forSectionId: section.id)
                        VStack(alignment: .leading, spacing: 7) {
                            HStack {
                                Text(section.title.uppercased())
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .tracking(1.0)
                                    .foregroundColor(OmniTheme.highlight)
                                if !section.subtitle.isEmpty {
                                    Text("· \(section.subtitle)")
                                        .font(.system(size: 10.5))
                                        .foregroundColor(OmniTheme.textMuted)
                                }
                                Spacer()
                            }

                            ForEach(sectionChapters) { chapter in
                                let diag = report.diagnostic(forChapterId: chapter.id)
                                let total = diag?.totalPages ?? 0
                                let selected = diag?.selectedCount ?? 0
                                let progress = total > 0 ? Double(selected) / Double(total) : 0.0

                                Button {
                                    w2Store.selectChapter(chapter.id)
                                    navState.selectW2Tab(.planner)
                                } label: {
                                    HStack(spacing: 10) {
                                        Text("CH \(chapter.chapterNumber)")
                                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                                            .foregroundColor(OmniTheme.highlight)
                                            .frame(width: 44, alignment: .leading)

                                        Text(chapter.title)
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundColor(OmniTheme.textPrimary)
                                            .lineLimit(1)

                                        W2PillBadge("\(total)p · \((max(1, total) + 1) / 2) spreads", color: lengthBadgeColor(diag?.lengthAssessment.severity))

                                        if let missing = diag?.missingSpecCount, missing > 0 {
                                            W2PillBadge("\(missing) spec missing", color: OmniTheme.statusWarning)
                                        }

                                        Spacer()

                                        OmniProgressBar(progress: progress)
                                            .frame(width: 110)

                                        Text("\(selected)/\(total)")
                                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                            .foregroundColor(OmniTheme.textSecondary)
                                            .frame(width: 46, alignment: .trailing)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                    .glassCard(cornerRadius: 9)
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

    private func labeledControl<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
            content()
        }
    }

    private func phaseColor(_ phase: W2TMinus14Phase) -> Color {
        switch phase {
        case .unset: return OmniTheme.textMuted
        case .preFreeze: return OmniTheme.statusSuccess
        case .insideFreezeWindow: return OmniTheme.statusWarning
        case .pastDeadline: return OmniTheme.highlight
        }
    }

    private func lengthBadgeColor(_ severity: W2ChapterLengthSeverity?) -> Color {
        switch severity {
        case .overMax: return OmniTheme.highlight
        case .aboveStandard: return OmniTheme.statusWarning
        default: return OmniTheme.textSecondary
        }
    }
}
