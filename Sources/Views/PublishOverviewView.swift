import SwiftUI

public struct PublishOverviewView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    public let w3Store: Workspace3Store?

    @State private var targetPagesDraft: String = ""

    public init(vaultStore: VaultStore, navState: NavigationState, w3Store: Workspace3Store? = nil) {
        self.vaultStore = vaultStore
        self.navState = navState
        self.w3Store = w3Store
    }

    public var body: some View {
        let plan = vaultStore.projectPublishPlan
        let report = vaultStore.publishPlannerReport

        VStack(spacing: 0) {
            overviewHeaderBar(report: report)

            Rectangle()
                .fill(OmniTheme.borderSubtle)
                .frame(height: 1)

            switch vaultStore.publishOverviewMode {
            case .schedule:
                PublishScheduleMiniTabView(
                    vaultStore: vaultStore,
                    navState: navState,
                    w3Store: w3Store,
                    plan: plan,
                    report: report,
                    targetPagesDraft: $targetPagesDraft,
                    onCommitTargetPages: commitTargetPagesDraft
                )
            case .todayQuotas:
                PublishTodayQuotasMiniTabView(
                    vaultStore: vaultStore,
                    navState: navState,
                    report: report
                )
            case .details:
                PublishDetailsMiniTabView(
                    vaultStore: vaultStore,
                    navState: navState,
                    plan: plan,
                    report: report
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            syncTargetPagesDraft()
        }
        .onChange(of: vaultStore.projectPublishPlan.targetPagesOverride) { _, _ in
            syncTargetPagesDraft()
        }
        .onChange(of: vaultStore.selectedProjectId) { _, _ in
            syncTargetPagesDraft()
        }
    }

    // MARK: - Segmented Overview Header (Matches Vault & Story Overview)

    private func overviewHeaderBar(report: PublishPlannerReport) -> some View {
        let statusAccent = statusColor(for: report.status)
        let badges: [PublishOverviewViewMode: String?] = [
            .schedule: report.workdaysUntilFinish.map { "\($0)d" },
            .todayQuotas: report.dailyWorkload.bubblesBlockedToday > 0
                ? "!\(report.dailyWorkload.bubblesBlockedToday) blocked"
                : nil,
            .details: report.chapterMilestones.isEmpty ? nil : "\(report.chapterMilestones.count) ch"
        ]

        return HStack(spacing: 10) {
            OmniIcon(.storyboard, size: 14, color: OmniTheme.highlight, hasGlow: true)

            HStack(spacing: 2) {
                ForEach(PublishOverviewViewMode.allCases) { mode in
                    let active = vaultStore.publishOverviewMode == mode
                    let extra = badges[mode] ?? nil
                    let title = extra.map { "\(mode.label) (\($0))" } ?? mode.label

                    Button {
                        withAnimation(.smooth(duration: 0.16)) {
                            vaultStore.publishOverviewMode = mode
                        }
                    } label: {
                        Text(title)
                            .font(.system(size: 10.5, weight: active ? .bold : .semibold))
                            .foregroundColor(active ? .white : OmniTheme.textSecondary)
                            .padding(.horizontal, 10)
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

            Spacer()

            HStack(spacing: 5) {
                Circle().fill(statusAccent).frame(width: 6, height: 6)
                Text(report.status.badgeLabel)
                    .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                    .foregroundColor(statusAccent)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(statusAccent.opacity(0.15)))
            .overlay(Capsule().stroke(statusAccent.opacity(0.4), lineWidth: 0.8))

            Button {
                navState.openSubTab("settings.planner", in: .settings)
            } label: {
                HStack(spacing: 5) {
                    OmniIcon(.settings, size: 11.5, color: OmniTheme.textSecondary)
                    Text("Planner Settings")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(OmniTheme.bgDeep.opacity(0.35))
    }

    private func syncTargetPagesDraft() {
        if let override = vaultStore.projectPublishPlan.targetPagesOverride {
            targetPagesDraft = "\(override)"
        } else {
            targetPagesDraft = ""
        }
    }

    private func commitTargetPagesDraft() {
        let trimmed = targetPagesDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            vaultStore.updateProjectPublishPlan { $0.targetPagesOverride = nil }
        } else if let parsed = Int(trimmed), parsed >= 0 {
            vaultStore.updateProjectPublishPlan { $0.targetPagesOverride = parsed }
        } else {
            syncTargetPagesDraft()
        }
    }
}

// MARK: - Mini-Tab 1: Schedule, Date Chain & Graphical Timeline

private struct PublishScheduleMiniTabView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    let w3Store: Workspace3Store?
    let plan: ProjectPublishPlan
    let report: PublishPlannerReport
    @Binding var targetPagesDraft: String
    let onCommitTargetPages: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                scheduleControlsBar
                if navState.isStudioWorkspace, let w3Store {
                    W3PublishTMinus14Card(
                        vaultStore: vaultStore,
                        w3Store: w3Store,
                        w2Store: w3Store.w2Store,
                        plan: plan,
                        showPromptDefaults: navState.isWorkspace3Enhanced
                    )
                }
                dateChainHeroCard
                overallGreenProgressCard
                graphicalScheduleCard
                paceAdviceCard
            }
            .padding(18)
        }
    }

    private func updatePublishDate(_ nextDate: Date?, reason: String = "") {
        let previous = plan.plannedPublishDate
        vaultStore.updateProjectPublishPlan { $0.plannedPublishDate = nextDate }
        if navState.isStudioWorkspace {
            w3Store?.recordPublishDeadlineChange(previous: previous, newDate: nextDate, reason: reason)
        }
    }

    private var scheduleControlsBar: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("PUBLISHING DATE")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(1.1)
                    .foregroundColor(OmniTheme.textMuted)

                HStack(spacing: 8) {
                    if let currentDate = plan.plannedPublishDate {
                        OmniDatePicker(
                            selection: Binding(
                                get: { currentDate },
                                set: { newDate in
                                    updatePublishDate(newDate)
                                }
                            )
                        )

                        Button("Clear") {
                            updatePublishDate(nil)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(OmniTheme.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.65)))
                        .pointingHandCursor()
                    } else {
                        Button("Set Publishing Date (+60d)") {
                            let target = Calendar.current.date(byAdding: .day, value: 60, to: Date()) ?? Date()
                            updatePublishDate(target)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                        .pointingHandCursor()
                    }

                    ForEach([30, 60, 90], id: \.self) { days in
                        Button("+\(days)d") {
                            let target = Calendar.current.date(byAdding: .day, value: days, to: Date()) ?? Date()
                            updatePublishDate(target)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.highlight)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.burgundy.opacity(0.4)))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.highlight.opacity(0.35), lineWidth: 0.7))
                        .pointingHandCursor()
                    }
                }
            }

            Spacer()

            VStack(alignment: .leading, spacing: 4) {
                Text("TARGET PAGES (\(plan.targetPagesOverride == nil ? "AUTO" : "OVERRIDE"))")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(1.1)
                    .foregroundColor(OmniTheme.textMuted)

                HStack(spacing: 6) {
                    Button("-10") {
                        let next = max(1, report.effectiveTargetPages - 10)
                        vaultStore.updateProjectPublishPlan { $0.targetPagesOverride = next }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.75)))
                    .pointingHandCursor()

                    TextField("\(report.autoTargetPages)", text: $targetPagesDraft)
                        .textFieldStyle(.plain)
                        .multilineTextAlignment(.center)
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textPrimary)
                        .frame(width: 58)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.75)))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                        .onSubmit { onCommitTargetPages() }

                    Button("+10") {
                        let next = report.effectiveTargetPages + 10
                        vaultStore.updateProjectPublishPlan { $0.targetPagesOverride = next }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.75)))
                    .pointingHandCursor()

                    if plan.targetPagesOverride != nil {
                        Button("Auto (\(report.autoTargetPages))") {
                            vaultStore.updateProjectPublishPlan { $0.targetPagesOverride = nil }
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(OmniTheme.accentTeal)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.accentTeal.opacity(0.14)))
                        .pointingHandCursor()
                    }
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(OmniTheme.bgDeep.opacity(0.52)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }

    private var dateChainHeroCard: some View {
        let statusAccent = statusColor(for: report.status)
        let workdaysText = report.workdaysUntilFinish.map { "\($0) workday\($0 == 1 ? "" : "s")" } ?? "—"
        let calFinishSub = report.calendarDaysUntilFinish.map { "\($0) calendar days · Basis for daily targets" } ?? "Choose Publishing Date"
        let finishDateText = report.finishDate.map(shortDate) ?? "—"
        let uploadDateText = report.uploadDate.map(shortDate) ?? "—"
        let publishDateText = report.plannedPublishDate.map(shortDate) ?? "—"

        let bufferNote: String = {
            guard let buf = report.bufferWorkdays else {
                return "\(report.effectiveRates.workingWeekdays.count) workdays/week"
            }
            if buf >= 0 {
                return "+\(PublishPlannerEngine.formatNumber(buf))d buffer"
            }
            return "-\(PublishPlannerEngine.formatNumber(abs(buf)))d behind"
        }()

        return OmniCollapsibleCard(
            id: "publish.overview.date_chain",
            title: "DEADLINE CHAIN & AVAILABLE PRODUCTION TIME",
            padding: 16,
            cornerRadius: 14,
            fillOpacity: 0.56,
            borderColor: statusAccent.opacity(0.42),
            borderWidth: 1.1,
            trailing: {
                Text(bufferNote)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundColor(statusAccent)
            }
        ) {
            HStack(spacing: 10) {
                chainCard(
                    label: "TIME UNTIL FINISH DATE",
                    value: workdaysText,
                    subtitle: calFinishSub,
                    accent: statusAccent,
                    emphasized: true
                )

                chainArrow

                chainCard(
                    label: "FINISH DATE",
                    value: finishDateText,
                    subtitle: "\(report.effectiveRates.finishBeforeUploadCalendarDays) cal. day\(report.effectiveRates.finishBeforeUploadCalendarDays == 1 ? "" : "s") before Upload",
                    accent: OmniTheme.textPrimary,
                    emphasized: false
                )

                chainArrow

                chainCard(
                    label: "UPLOAD DATE",
                    value: uploadDateText,
                    subtitle: "min. \(report.effectiveRates.uploadLeadCalendarDays) cal. day\(report.effectiveRates.uploadLeadCalendarDays == 1 ? "" : "s") before Publish",
                    accent: OmniTheme.textPrimary,
                    emphasized: false
                )

                chainArrow

                chainCard(
                    label: "PUBLISHING DATE",
                    value: publishDateText,
                    subtitle: report.calendarDaysLeft.map { "\($0) cal. day\($0 == 1 ? "" : "s") to Release" } ?? "Release Day",
                    accent: OmniTheme.highlight,
                    emphasized: false
                )
            }
        }
    }

    private var chainArrow: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(OmniTheme.textMuted)
    }

    private func chainCard(
        label: String,
        value: String,
        subtitle: String,
        accent: Color,
        emphasized: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
                .lineLimit(1)
            Text(value)
                .font(.system(size: emphasized ? 17 : 15, weight: .bold, design: .rounded))
                .foregroundColor(accent)
                .lineLimit(1)
            Text(subtitle)
                .font(.system(size: 9.5, design: .monospaced))
                .foregroundColor(OmniTheme.textSecondary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(11)
        .background(RoundedRectangle(cornerRadius: 10).fill(emphasized ? OmniTheme.bgCard.opacity(0.75) : OmniTheme.bgCard.opacity(0.45)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(emphasized ? accent.opacity(0.5) : OmniTheme.borderSubtle, lineWidth: emphasized ? 1.1 : 0.8))
    }

    private var overallGreenProgressCard: some View {
        let target = max(1, report.effectiveTargetPages)
        let artRatio = report.effectiveTargetPages == 0 ? 0.0 : Double(report.readyArtPages) / Double(target)
        let bubblesRatio = report.effectiveTargetPages == 0 ? 0.0 : Double(report.totalLetteredPages) / Double(target)
        let daily = report.dailyWorkload

        return VStack(spacing: 10) {
            OmniCollapsibleCard(
                id: "publish.overview.overall_progress",
                title: "OVERALL PROGRESS (50/50 ART + BUBBLES)",
                padding: 12,
                cornerRadius: 12,
                fillOpacity: 0.5,
                headerSpacing: 6,
                trailing: {
                    Text("\(report.totalProgressPercent)% · \(report.readyArtPages) Ready Art + \(report.totalLetteredPages) Bubbles / \(report.effectiveTargetPages * 2)")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.statusSuccess)
                }
            ) {
                OmniProgressBar(progress: report.totalProgressRatio, height: 7)
            }

            HStack(alignment: .top, spacing: 14) {
                OmniCollapsibleCard(
                    id: "publish.overview.art_progress",
                    title: "ARTWORK PROGRESS",
                    padding: 12,
                    cornerRadius: 12,
                    fillOpacity: 0.5,
                    headerSpacing: 6,
                    trailing: {
                        Text("\(report.readyArtPages) / \(report.effectiveTargetPages) Ready (\(Int((artRatio * 100).rounded()))%)")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.statusSuccess)
                    }
                ) {
                    OmniProgressBar(progress: artRatio, height: 7)
                    HStack {
                        Text("Today: \(daily.artIstToday) / \(daily.artSollToday) · Missing: \(report.missingArtPages) · Unfinished: \(report.unfinishedArtPages)")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)
                        Spacer()
                        Button("Details →") {
                            withAnimation(.smooth(duration: 0.16)) {
                                vaultStore.publishOverviewMode = .todayQuotas
                            }
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(OmniTheme.highlight)
                        .pointingHandCursor()
                    }
                }
                .frame(maxWidth: .infinity)

                OmniCollapsibleCard(
                    id: "publish.overview.bubbles_progress",
                    title: "SPEECH BUBBLES & LAYOUT",
                    padding: 12,
                    cornerRadius: 12,
                    fillOpacity: 0.5,
                    borderColor: daily.bubblesBlockedToday > 0 ? OmniTheme.statusWarning.opacity(0.45) : OmniTheme.borderSubtle,
                    borderWidth: 0.9,
                    headerSpacing: 6,
                    trailing: {
                        Text("\(report.totalLetteredPages) / \(report.effectiveTargetPages) Lettered (\(Int((bubblesRatio * 100).rounded()))%)")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.statusSuccess)
                    }
                ) {
                    OmniProgressBar(progress: bubblesRatio, height: 7)
                    HStack {
                        if daily.bubblesBlockedToday > 0 {
                            Text("Today: \(daily.bubblesIstToday) / \(daily.bubblesSollToday) · \(daily.bubblesBlockedToday) blocked (Artwork needed)")
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundColor(OmniTheme.statusWarning)
                        } else {
                            Text("Today: \(daily.bubblesIstToday) / \(daily.bubblesSollToday) · Remaining: \(report.remainingLetteringPages) · \(PublishPlannerEngine.formatNumber(report.effectiveRates.speechBubblesPagesPerDay))/day")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                        }
                        Spacer()
                        Button("Today →") {
                            withAnimation(.smooth(duration: 0.16)) {
                                vaultStore.publishOverviewMode = .todayQuotas
                            }
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(OmniTheme.highlight)
                        .pointingHandCursor()
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: - Graphical Full Schedule (Gantt Timeline)

    private var graphicalScheduleCard: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let spanEnd = max(report.ganttSpanEndDate, cal.date(byAdding: .day, value: 1, to: today) ?? today)
        let totalSecs = max(86400.0, spanEnd.timeIntervalSince(today))

        return OmniCollapsibleCard(
            id: "publish.overview.schedule",
            title: "FULL SCHEDULE (GRAPHICAL TIMELINE)",
            padding: 16,
            cornerRadius: 14,
            fillOpacity: 0.5,
            trailing: {
                Text("Projected finish: \(shortDate(report.projectedFinishDate)) · Needed: \(PublishPlannerEngine.formatNumber(report.totalWorkdaysNeeded)) workdays")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
            }
        ) {
            if let reason = report.dailyWorkload.earlyStartReason {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(OmniTheme.statusWarning)
                    Text(reason)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.statusWarning.opacity(0.12)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.statusWarning.opacity(0.45), lineWidth: 0.9))
            }

            VStack(spacing: 8) {
                ForEach(report.ganttTracks) { track in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(track.title)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)
                                .lineLimit(1)
                            HStack(spacing: 5) {
                                Text(track.subtitle)
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundColor(OmniTheme.textSecondary)
                                if track.isLate {
                                    Text("LATE")
                                        .font(.system(size: 8, weight: .heavy, design: .monospaced))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 1)
                                        .background(Capsule().fill(OmniTheme.highlight))
                                }
                            }
                        }
                        .frame(width: 210, alignment: .leading)

                        GeometryReader { geo in
                            let w = max(1, geo.size.width)
                            let startFrac = max(0.0, min(1.0, track.startDate.timeIntervalSince(today) / totalSecs))
                            let endFrac = max(startFrac, min(1.0, max(track.endDate, track.startDate).timeIntervalSince(today) / totalSecs))
                            let barX = w * CGFloat(startFrac)
                            let barW = max(10, w * CGFloat(endFrac - startFrac))
                            let clampedW = min(barW, max(10, w - barX))

                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(OmniTheme.bgDeep.opacity(0.75))

                                // Deadline vertical markers
                                ganttMarkerLine(date: report.finishDate, today: today, totalSecs: totalSecs, width: w, color: OmniTheme.statusSuccess.opacity(0.6))
                                ganttMarkerLine(date: report.uploadDate, today: today, totalSecs: totalSecs, width: w, color: OmniTheme.statusWarning.opacity(0.6))
                                ganttMarkerLine(date: report.plannedPublishDate, today: today, totalSecs: totalSecs, width: w, color: OmniTheme.highlight.opacity(0.75))

                                RoundedRectangle(cornerRadius: 4)
                                    .fill(ganttTrackColor(track))
                                    .frame(width: clampedW, height: 14)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 4)
                                            .stroke(track.isLate ? OmniTheme.highlight : (track.isParallelOverlap ? OmniTheme.statusWarning : Color.clear), lineWidth: 1.2)
                                    )
                                    .offset(x: barX)
                            }
                        }
                        .frame(height: 20)

                        Text("\(tinyDate(track.startDate)) – \(tinyDate(track.endDate))")
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)
                            .frame(width: 112, alignment: .trailing)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.42)))
                }

                // Bottom Marker Legend Row
                HStack(spacing: 16) {
                    Text("TODAY: \(tinyDate(today))")
                        .foregroundColor(OmniTheme.textMuted)
                    if let f = report.finishDate {
                        Text("│ FINISH: \(tinyDate(f))")
                            .foregroundColor(OmniTheme.statusSuccess)
                    }
                    if let u = report.uploadDate {
                        Text("│ UPLOAD: \(tinyDate(u))")
                            .foregroundColor(OmniTheme.statusWarning)
                    }
                    if let p = report.plannedPublishDate {
                        Text("│ PUBLISH: \(tinyDate(p))")
                            .foregroundColor(OmniTheme.highlight)
                    }
                    Spacer()
                }
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .padding(.top, 2)
            }
        }
    }

    @ViewBuilder
    private func ganttMarkerLine(date: Date?, today: Date, totalSecs: Double, width: CGFloat, color: Color) -> some View {
        if let date {
            let frac = max(0.0, min(1.0, date.timeIntervalSince(today) / totalSecs))
            Rectangle()
                .fill(color)
                .frame(width: 1.5, height: 20)
                .offset(x: min(width - 1.5, width * CGFloat(frac)))
        }
    }

    private func ganttTrackColor(_ track: ScheduleGanttTrack) -> Color {
        switch track.tone {
        case .artwork: return OmniTheme.highlight.opacity(0.85)
        case .speechBubbles: return OmniTheme.accentTeal.opacity(0.85)
        case .cover: return OmniTheme.crimson.opacity(0.85)
        case .preUpload: return OmniTheme.statusWarning.opacity(0.5)
        case .uploadLead: return OmniTheme.statusSuccess.opacity(0.45)
        }
    }

    private var paceAdviceCard: some View {
        OmniCollapsibleCard(
            id: "publish.overview.pace_advisor",
            title: "PACE & BOTTLENECK ADVISOR",
            icon: .sparkle,
            iconColor: OmniTheme.highlight,
            padding: 14,
            cornerRadius: 14,
            fillOpacity: 0.5,
            headerSpacing: 10,
            trailing: {
                Text("BOTTLENECK: \(report.paceAdvice.bottleneckStageTitle.uppercased())")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.highlight)
            }
        ) {
            Text(report.paceAdvice.headline)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(OmniTheme.textPrimary)

            VStack(alignment: .leading, spacing: 5) {
                ForEach(Array(report.paceAdvice.options.enumerated()), id: \.offset) { _, option in
                    HStack(alignment: .top, spacing: 7) {
                        Circle()
                            .fill(OmniTheme.highlight)
                            .frame(width: 5, height: 5)
                            .padding(.top, 5)
                        Text(option)
                            .font(.system(size: 11.5))
                            .foregroundColor(OmniTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if let recommendedDate = report.paceAdvice.recommendedPublishDate {
                Button("Shift Publishing Date to \(shortDate(recommendedDate))") {
                    vaultStore.updateProjectPublishPlan { $0.plannedPublishDate = recommendedDate }
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                .pointingHandCursor()
            }
        }
    }
}

// MARK: - Mini-Tab 2: Today & Quotas (Artwork SOLL/IST, Speech Bubbles SOLL/IST, Blockers & 7-Day Log)

private struct PublishTodayQuotasMiniTabView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    let report: PublishPlannerReport

    var body: some View {
        let daily = report.dailyWorkload

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 14) {
                    artworkTodayCard(daily: daily)
                    speechBubblesTodayCard(daily: daily)
                }

                recentSevenDaysCard(daily: daily)
            }
            .padding(18)
        }
    }

    private func artworkTodayCard(daily: DailyWorkloadReport) -> some View {
        let todayRatio = daily.artSollToday == 0
            ? (daily.artIstToday > 0 ? 1.0 : 0.0)
            : Double(daily.artIstToday) / Double(daily.artSollToday)
        let overallRatio = report.effectiveTargetPages == 0
            ? 0.0
            : Double(report.readyArtPages) / Double(report.effectiveTargetPages)
        let remainingArt = report.missingArtPages + report.unfinishedArtPages
        let goalMet = remainingArt == 0 || (daily.artSollToday > 0 && daily.artRemainingToday == 0)

        return OmniCollapsibleCard(
            id: "publish.overview.today_art",
            title: "ARTWORK — TODAY'S QUOTA",
            icon: .photo,
            iconColor: OmniTheme.highlight,
            iconSize: 13,
            padding: 16,
            cornerRadius: 14,
            fillOpacity: 0.52,
            trailing: {
                Text(goalMet ? "DAILY GOAL MET ✓" : "\(daily.artRemainingToday) REMAINING")
                    .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                    .foregroundColor(goalMet ? OmniTheme.statusSuccess : OmniTheme.highlight)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill((goalMet ? OmniTheme.statusSuccess : OmniTheme.highlight).opacity(0.15)))
            }
        ) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text("TODAY: \(daily.artIstToday) / \(daily.artSollToday) pages")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(OmniTheme.textPrimary)
                    Spacer()
                    Text("DONE / TARGET")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                }
                OmniProgressBar(progress: todayRatio, height: 8)
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                quotaStatTile(label: "PAGES MISSING (TOTAL)", value: "\(remainingArt)", detail: "\(report.missingArtPages) unplaced · \(report.unfinishedArtPages) unfinished")
                quotaStatTile(label: "PAGES TOTAL (READY)", value: "\(report.readyArtPages) / \(report.effectiveTargetPages)", detail: "\(report.unplacedReadyVaultHintCount) unplaced Ready in Vault")
                quotaStatTile(label: "PACE / WORKDAY", value: "\(PublishPlannerEngine.formatNumber(daily.artRequiredPerWorkday))/day", detail: "Capacity: \(PublishPlannerEngine.formatNumber(report.effectiveRates.missingArtPagesPerDay))/day")
                quotaStatTile(label: "ARTWORK DEADLINE", value: daily.artDeadlineDate.map(shortDate) ?? "—", detail: "before Speech Bubbles start")
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Overall Artwork Progress")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(OmniTheme.textSecondary)
                    Spacer()
                    Text("\(Int((overallRatio * 100).rounded()))%")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.statusSuccess)
                }
                OmniProgressBar(progress: overallRatio, height: 6)
            }

            HStack(spacing: 8) {
                Button("Open Story Chapters →") {
                    navState.openSubTab("story.chapters", in: .story)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(OmniTheme.highlight)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.burgundy.opacity(0.4)))
                .pointingHandCursor()

                Button("Open Pages Ledger →") {
                    vaultStore.finishFilterMode = .unfinished
                    vaultStore.finishFilterChapterId = nil
                    navState.openSubTab("finish.workbench", in: .finish)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.75)))
                .pointingHandCursor()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func speechBubblesTodayCard(daily: DailyWorkloadReport) -> some View {
        let todayRatio = daily.bubblesSollToday == 0
            ? (daily.bubblesIstToday > 0 ? 1.0 : 0.0)
            : Double(daily.bubblesIstToday) / Double(daily.bubblesSollToday)
        let overallRatio = report.effectiveTargetPages == 0
            ? 0.0
            : Double(report.totalLetteredPages) / Double(report.effectiveTargetPages)
        let hasBlocker = daily.bubblesBlockedToday > 0

        let badgeLabel: String = {
            if report.remainingLetteringPages == 0 { return "COMPLETE ✓" }
            if hasBlocker { return "\(daily.bubblesBlockedToday) BLOCKED" }
            if daily.bubblesSollToday == 0 { return "STARTS LATER" }
            if daily.bubblesRemainingToday == 0 { return "DAILY GOAL MET ✓" }
            return "\(daily.bubblesRemainingToday) LEFT TODAY"
        }()

        let badgeColor: Color = {
            if report.remainingLetteringPages == 0 || (daily.bubblesSollToday > 0 && daily.bubblesRemainingToday == 0) {
                return OmniTheme.statusSuccess
            }
            if hasBlocker { return OmniTheme.statusWarning }
            if daily.bubblesSollToday == 0 { return OmniTheme.accentTeal }
            return OmniTheme.highlight
        }()

        return OmniCollapsibleCard(
            id: "publish.overview.today_bubbles",
            title: "SPEECH BUBBLES & LAYOUT — TODAY",
            icon: .cover,
            iconColor: OmniTheme.accentTeal,
            iconSize: 13,
            padding: 16,
            cornerRadius: 14,
            fillOpacity: 0.52,
            borderColor: hasBlocker ? OmniTheme.statusWarning.opacity(0.45) : OmniTheme.borderSubtle,
            trailing: {
                Text(badgeLabel)
                    .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                    .foregroundColor(badgeColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(badgeColor.opacity(0.15)))
            }
        ) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text("TODAY: \(daily.bubblesIstToday) / \(daily.bubblesSollToday) pages")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(OmniTheme.textPrimary)
                    Spacer()
                    Text("DONE / TARGET")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                }
                OmniProgressBar(progress: todayRatio, height: 8)
            }

            // Dependency & Blocker Alert Box
            if hasBlocker {
                VStack(alignment: .leading, spacing: 4) {
                    Text("BLOCKED TODAY: \(daily.bubblesBlockedToday) OF \(daily.bubblesRemainingToday) REMAINING PAGES")
                        .font(.system(size: 10, weight: .heavy, design: .monospaced))
                        .foregroundColor(OmniTheme.statusWarning)
                    Text("Needed today: \(daily.bubblesRemainingToday) speech-bubble pages · Ready Art available: \(daily.readyArtAvailableForBubbles) → \(daily.bubblesDoableToday) doable today, \(daily.bubblesBlockedToday) blocked until Artwork is marked Ready ✓.")
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.statusWarning.opacity(0.12)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.statusWarning.opacity(0.45), lineWidth: 0.9))
            } else if let earlyReason = daily.earlyStartReason {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "clock.badge.exclamationmark.fill")
                        .font(.system(size: 12))
                        .foregroundColor(OmniTheme.accentTeal)
                        .padding(.top, 1)
                    Text(earlyReason)
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.accentTeal.opacity(0.1)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.accentTeal.opacity(0.35), lineWidth: 0.8))
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                quotaStatTile(
                    label: "READY ART AVAILABLE",
                    value: "\(daily.readyArtAvailableForBubbles) pages",
                    detail: "Doable today: \(daily.bubblesDoableToday) · Blocked: \(daily.bubblesBlockedToday)"
                )
                quotaStatTile(
                    label: "SPEECH BUBBLES REMAINING",
                    value: "\(report.remainingLetteringPages)",
                    detail: "\(report.totalLetteredPages) / \(report.effectiveTargetPages) pages total"
                )
                quotaStatTile(
                    label: "BUBBLES START DATE",
                    value: daily.effectiveBubblesStartDate.map(shortDate) ?? "—",
                    detail: daily.workdaysUntilBubblesStart.map { $0 == 0 ? "Start: Today" : "In \($0) workday\($0 == 1 ? "" : "s")" } ?? "None remaining"
                )
                quotaStatTile(
                    label: "CAPACITY / PACE",
                    value: PublishPlannerEngine.formatPagesPerDay(report.effectiveRates.speechBubblesPagesPerDay),
                    detail: "\(PublishPlannerEngine.formatNumber(Double(report.remainingLetteringPages) / report.effectiveRates.speechBubblesPagesPerDay)) workdays left"
                )
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Overall Speech Bubbles Progress")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(OmniTheme.textSecondary)
                    Spacer()
                    Text("\(Int((overallRatio * 100).rounded()))%")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.statusSuccess)
                }
                OmniProgressBar(progress: overallRatio, height: 6)
            }

            Button("Open Pre-Flight & Chapter PDFs →") {
                navState.openSubTab("publish.preflight", in: .publish)
            }
            .buttonStyle(.plain)
            .font(.system(size: 10.5, weight: .bold))
            .foregroundColor(OmniTheme.accentTeal)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.accentTeal.opacity(0.14)))
            .pointingHandCursor()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func quotaStatTile(label: String, value: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textPrimary)
                .lineLimit(1)
            Text(detail)
                .font(.system(size: 9.5))
                .foregroundColor(OmniTheme.textSecondary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.45)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))
    }

    private func recentSevenDaysCard(daily: DailyWorkloadReport) -> some View {
        OmniCollapsibleCard(
            id: "publish.overview.daily_log",
            title: "DAILY LOG (LAST 7 DAYS — AUTO-LOGGED ON READY ✓ & BUBBLES)",
            padding: 16,
            cornerRadius: 14,
            fillOpacity: 0.5,
            headerSpacing: 10
        ) {
            HStack(spacing: 8) {
                ForEach(daily.recentSevenDays) { day in
                    let isToday = day.id == daily.recentSevenDays.last?.id
                    VStack(spacing: 6) {
                        Text(isToday ? "TODAY" : OmniFormatters.weekdayShortDate(day.date))
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(isToday ? OmniTheme.highlight : OmniTheme.textMuted)

                        VStack(spacing: 3) {
                            HStack {
                                Text("Art ✓")
                                    .font(.system(size: 9, design: .monospaced))
                                    .foregroundColor(OmniTheme.textSecondary)
                                Spacer()
                                Text("\(day.artReadyCount)")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(day.artReadyCount > 0 ? OmniTheme.statusSuccess : OmniTheme.textMuted)
                            }
                            HStack {
                                Text("Bubbles")
                                    .font(.system(size: 9, design: .monospaced))
                                    .foregroundColor(OmniTheme.textSecondary)
                                Spacer()
                                Text("\(day.speechBubblesCount)")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(day.speechBubblesCount > 0 ? OmniTheme.statusSuccess : OmniTheme.textMuted)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgCard.opacity(isToday ? 0.72 : 0.42)))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(isToday ? OmniTheme.highlight.opacity(0.45) : OmniTheme.borderSubtle, lineWidth: 0.8))
                }
            }
        }
    }
}

// MARK: - Mini-Tab 3: Details, Chapter Milestones, Readiness & Per-Project Overrides

private struct PublishDetailsMiniTabView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState
    let plan: ProjectPublishPlan
    let report: PublishPlannerReport

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                stagesDetailCard
                chapterMilestonesCard
                launchReadinessCard
                overridesCollapsibleCard
            }
            .padding(18)
        }
    }

    private var stagesDetailCard: some View {
        OmniCollapsibleCard(
            id: "publish.overview.stages",
            title: "DETAILED WORKLOAD BREAKDOWN",
            padding: 16,
            cornerRadius: 14,
            fillOpacity: 0.5,
            trailing: {
                Text("TOTAL REMAINING: \(PublishPlannerEngine.formatNumber(report.totalWorkdaysNeeded)) WORKDAYS")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.highlight)
            }
        ) {
            VStack(spacing: 8) {
                ForEach(report.stages) { stage in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(stage.title)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                Text(stage.subtitle)
                                    .font(.system(size: 10.5))
                                    .foregroundColor(OmniTheme.textSecondary)
                            }

                            Spacer()

                            Text(stage.rateSummary)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(RoundedRectangle(cornerRadius: 5).fill(OmniTheme.bgDeep.opacity(0.6)))

                            Text(stage.unitSummary)
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(OmniTheme.textPrimary)
                                .frame(width: 56, alignment: .trailing)

                            Text("\(PublishPlannerEngine.formatNumber(stage.workdays))d")
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundColor(stage.isComplete ? OmniTheme.statusSuccess : OmniTheme.textPrimary)
                                .frame(width: 50, alignment: .trailing)

                            stageAction(stage: stage)
                                .frame(width: 112, alignment: .trailing)
                        }

                        OmniProgressBar(progress: stage.completionRatio, height: 5)
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgCard.opacity(0.45)))
                }
            }
        }
    }

    @ViewBuilder
    private func stageAction(stage: PublishPlannerStageEstimate) -> some View {
        switch stage.id {
        case .missingArt:
            Button("Story →") {
                navState.openSubTab("story.chapters", in: .story)
            }
            .buttonStyle(.plain)
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(OmniTheme.highlight)
            .pointingHandCursor()

        case .unfinishedArt:
            Button("Pages →") {
                vaultStore.finishFilterMode = .unfinished
                vaultStore.finishFilterChapterId = nil
                navState.openSubTab("finish.workbench", in: .finish)
            }
            .buttonStyle(.plain)
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(OmniTheme.highlight)
            .pointingHandCursor()

        case .speechBubbles:
            Button("Pages →") {
                vaultStore.finishFilterMode = .bubblesOpen
                vaultStore.finishFilterChapterId = nil
                navState.openSubTab("finish.workbench", in: .finish)
            }
            .buttonStyle(.plain)
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(OmniTheme.accentTeal)
            .pointingHandCursor()

        case .coverProofreading:
            HStack(spacing: 6) {
                Button(plan.isCoverAndProofreadingDone ? "Done ✓" : "Mark Done") {
                    vaultStore.updateProjectPublishPlan { $0.isCoverAndProofreadingDone.toggle() }
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(plan.isCoverAndProofreadingDone ? OmniTheme.statusSuccess : OmniTheme.textPrimary)
                .padding(.horizontal, 7)
                .padding(.vertical, 3.5)
                .background(RoundedRectangle(cornerRadius: 6).fill(plan.isCoverAndProofreadingDone ? OmniTheme.statusSuccess.opacity(0.16) : OmniTheme.bgDeep.opacity(0.7)))
                .pointingHandCursor()

                Button {
                    navState.openSubTab("publish.cover", in: .publish)
                } label: {
                    Image(systemName: "arrow.up.right.square")
                        .font(.system(size: 10.5))
                        .foregroundColor(OmniTheme.textSecondary)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }

        case .printUploadBuffer, .contingency:
            Text("Auto")
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
        }
    }

    private var chapterMilestonesCard: some View {
        OmniCollapsibleCard(
            id: "publish.overview.milestones",
            title: "CHAPTER MILESTONES & SPEECH-BUBBLE TRACKING",
            subtitle: "Up-to-date Chapter PDFs automatically count as Lettered ✓",
            padding: 16,
            cornerRadius: 14,
            fillOpacity: 0.5,
            headerSpacing: 10
        ) {
            if report.chapterMilestones.isEmpty {
                HStack(spacing: 10) {
                    OmniIcon(.scenes, size: 16, color: OmniTheme.textMuted)
                    Text("No story chapters created yet. Add chapters in Story → Chapters to track per-chapter milestones.")
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textSecondary)
                    Spacer()
                    Button("Open Story →") {
                        navState.openSubTab("story.chapters", in: .story)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(OmniTheme.highlight)
                    .pointingHandCursor()
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.bgCard.opacity(0.35)))
            } else {
                VStack(spacing: 8) {
                    ForEach(report.chapterMilestones) { milestone in
                        chapterMilestoneRow(milestone: milestone)
                    }
                }
            }
        }
    }

    private func chapterMilestoneRow(milestone: ChapterMilestoneEstimate) -> some View {
        let ch = milestone.chapter
        let totalUnits = max(1, milestone.effectivePages * 2)
        let doneUnits = milestone.finishedArtPages + milestone.letteredPages
        let progress = Double(doneUnits) / Double(totalUnits)

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Circle()
                    .fill(Color(hex: ch.colorHex))
                    .frame(width: 9, height: 9)

                VStack(alignment: .leading, spacing: 2) {
                    Text(String(format: "%02d · %@", milestone.chapterIndex + 1, ch.title))
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)
                        .lineLimit(1)

                    Text("Art: \(milestone.finishedArtPages) ✓ / \(ch.targetPages) (\(milestone.missingArtPages) missing, \(milestone.unfinishedArtPages) unfinished)")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(OmniTheme.textSecondary)
                }
                .frame(minWidth: 220, alignment: .leading)

                Spacer()

                let speechBubbleBlue = Color(red: 0.30, green: 0.68, blue: 1.0)
                let allChapterBubblesDone = milestone.placedPages > 0 && milestone.letteredPages >= milestone.placedPages

                if milestone.letteringSource == .chapterPDF {
                    HStack(spacing: 6) {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 10))
                            Text("PDF AUTO ✓ (\(milestone.letteredPages)/\(milestone.effectivePages)p)")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        }
                        .foregroundColor(OmniTheme.statusSuccess)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(OmniTheme.statusSuccess.opacity(0.15)))

                        Button("Pages →") {
                            vaultStore.finishFilterChapterId = ch.id
                            vaultStore.finishFilterMode = .all
                            navState.openSubTab("finish.workbench", in: .finish)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(OmniTheme.highlight)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.burgundy.opacity(0.35)))
                        .pointingHandCursor()
                    }
                } else {
                    HStack(spacing: 6) {
                        if milestone.hasOutdatedPDF {
                            Text("PDF OUTDATED")
                                .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                                .foregroundColor(OmniTheme.statusWarning)
                        }

                        HStack(spacing: 4) {
                            Image(systemName: "text.bubble.fill")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundColor(speechBubbleBlue)
                            Text("Bubbles \(milestone.letteredPages)/\(milestone.effectivePages)p")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(allChapterBubblesDone ? speechBubbleBlue : OmniTheme.textPrimary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(allChapterBubblesDone ? speechBubbleBlue.opacity(0.16) : OmniTheme.bgDeep.opacity(0.75)))
                        .overlay(Capsule().stroke(allChapterBubblesDone ? speechBubbleBlue.opacity(0.45) : OmniTheme.borderSubtle, lineWidth: 0.7))

                        Button {
                            vaultStore.setChapterSpeechBubbles(ch, done: !allChapterBubblesDone)
                        } label: {
                            Text(allChapterBubblesDone ? "Clear Bubbles" : "All Bubbles ✓")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(allChapterBubblesDone ? OmniTheme.textSecondary : .white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(allChapterBubblesDone ? OmniTheme.bgCard.opacity(0.65) : speechBubbleBlue.opacity(0.82))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .stroke(allChapterBubblesDone ? OmniTheme.borderSubtle : speechBubbleBlue.opacity(0.5), lineWidth: 0.7)
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(milestone.placedPages == 0)
                        .opacity(milestone.placedPages == 0 ? 0.45 : 1.0)
                        .pointingHandCursor()

                        Button("Pages →") {
                            vaultStore.finishFilterChapterId = ch.id
                            vaultStore.finishFilterMode = .all
                            navState.openSubTab("finish.workbench", in: .finish)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(OmniTheme.highlight)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.burgundy.opacity(0.35)))
                        .pointingHandCursor()
                    }
                }

                VStack(alignment: .trailing, spacing: 1) {
                    Text(milestone.isComplete ? "Done ✓" : shortDate(milestone.projectedCompletionDate))
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(milestone.isComplete ? OmniTheme.statusSuccess : OmniTheme.textPrimary)
                    Text(milestone.isComplete ? "0d left" : "\(PublishPlannerEngine.formatNumber(milestone.remainingWorkdays))d work")
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                }
                .frame(width: 96, alignment: .trailing)
            }

            OmniProgressBar(progress: progress, height: 5)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.bgCard.opacity(0.45)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(milestone.isComplete ? OmniTheme.statusSuccess.opacity(0.35) : OmniTheme.borderSubtle, lineWidth: 0.8))
    }

    private var launchReadinessCard: some View {
        let passedCount = report.readinessItems.filter(\.isPassed).count

        return OmniCollapsibleCard(
            id: "publish.overview.readiness",
            title: "LAUNCH READINESS (\(passedCount)/\(report.readinessItems.count))",
            icon: .checklist,
            iconColor: OmniTheme.statusSuccess,
            padding: 16,
            cornerRadius: 14,
            fillOpacity: 0.5,
            headerSpacing: 10
        ) {
            OmniProgressBar(
                progress: report.readinessItems.isEmpty ? 0 : Double(passedCount) / Double(report.readinessItems.count),
                height: 6
            )

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 8)], spacing: 8) {
                ForEach(report.readinessItems) { item in
                    HStack(spacing: 8) {
                        Button {
                            guard item.isManual, let key = item.manualKey else { return }
                            toggleManualReadinessKey(key)
                        } label: {
                            Image(systemName: item.isPassed ? "checkmark.circle.fill" : (item.isManual ? "circle" : "exclamationmark.circle.fill"))
                                .font(.system(size: 13))
                                .foregroundColor(item.isPassed ? OmniTheme.statusSuccess : (item.isManual ? OmniTheme.textMuted : OmniTheme.statusWarning))
                        }
                        .buttonStyle(.plain)
                        .disabled(!item.isManual)
                        .pointingHandCursor()

                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.title)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)
                            Text(item.detail)
                                .font(.system(size: 10))
                                .foregroundColor(OmniTheme.textSecondary)
                                .lineLimit(2)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.4)))
                }
            }
        }
    }

    private func toggleManualReadinessKey(_ key: String) {
        vaultStore.updateProjectPublishPlan { plan in
            switch key {
            case "copyright": plan.isCopyrightVerified.toggle()
            case "proofOrdered": plan.isProofOrdered.toggle()
            case "proofApproved": plan.isProofApproved.toggle()
            default: break
            }
        }
    }

    private var overridesCollapsibleCard: some View {
        OmniCollapsibleCard(
            id: "publish.overview.overrides",
            title: "PER-PROJECT SCHEDULE OVERRIDES",
            defaultExpanded: false,
            padding: 14,
            cornerRadius: 14,
            fillOpacity: 0.5,
            titleColor: OmniTheme.textPrimary,
            headerSpacing: 10,
            trailing: {
                HStack(spacing: 8) {
                    if plan.hasScheduleOverrides {
                        Text("ACTIVE")
                            .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(OmniTheme.highlight))

                        Button("Reset to Global Defaults") {
                            vaultStore.clearProjectPlannerOverrides()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(OmniTheme.highlight)
                        .pointingHandCursor()
                    }
                }
            }
        ) {
            ProjectPlannerOverridesCard(vaultStore: vaultStore, plan: plan, rates: report.effectiveRates)
        }
    }
}

// MARK: - Per-Project Overrides Grid

private struct ProjectPlannerOverridesCard: View {
    @ObservedObject var vaultStore: VaultStore
    let plan: ProjectPublishPlan
    let rates: EffectivePlannerRates

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
                overrideDoubleRow(
                    title: "Missing Art (p/day)",
                    isOverridden: plan.missingArtPagesPerDayOverride != nil,
                    value: rates.missingArtPagesPerDay,
                    range: 0.5...200.0,
                    step: 1.0,
                    onToggleOverride: { enabled in
                        vaultStore.updateProjectPublishPlan {
                            $0.missingArtPagesPerDayOverride = enabled ? rates.missingArtPagesPerDay : nil
                        }
                    },
                    onStep: { next in
                        vaultStore.updateProjectPublishPlan {
                            $0.missingArtPagesPerDayOverride = PublishPlannerSettings.clampRate(next)
                        }
                    }
                )

                overrideDoubleRow(
                    title: "Unfinished Art (p/day)",
                    isOverridden: plan.unfinishedArtPagesPerDayOverride != nil,
                    value: rates.unfinishedArtPagesPerDay,
                    range: 0.5...200.0,
                    step: 1.0,
                    onToggleOverride: { enabled in
                        vaultStore.updateProjectPublishPlan {
                            $0.unfinishedArtPagesPerDayOverride = enabled ? rates.unfinishedArtPagesPerDay : nil
                        }
                    },
                    onStep: { next in
                        vaultStore.updateProjectPublishPlan {
                            $0.unfinishedArtPagesPerDayOverride = PublishPlannerSettings.clampRate(next)
                        }
                    }
                )

                overrideDoubleRow(
                    title: "Speech Bubbles (p/day)",
                    isOverridden: plan.speechBubblesPagesPerDayOverride != nil,
                    value: rates.speechBubblesPagesPerDay,
                    range: 0.5...200.0,
                    step: 1.0,
                    onToggleOverride: { enabled in
                        vaultStore.updateProjectPublishPlan {
                            $0.speechBubblesPagesPerDayOverride = enabled ? rates.speechBubblesPagesPerDay : nil
                        }
                    },
                    onStep: { next in
                        vaultStore.updateProjectPublishPlan {
                            $0.speechBubblesPagesPerDayOverride = PublishPlannerSettings.clampRate(next)
                        }
                    }
                )

                overrideDoubleRow(
                    title: "Cover & Proof (days)",
                    isOverridden: plan.coverAndProofreadingDaysOverride != nil,
                    value: rates.coverAndProofreadingDays,
                    range: 0.0...60.0,
                    step: 1.0,
                    onToggleOverride: { enabled in
                        vaultStore.updateProjectPublishPlan {
                            $0.coverAndProofreadingDaysOverride = enabled ? rates.coverAndProofreadingDays : nil
                        }
                    },
                    onStep: { next in
                        vaultStore.updateProjectPublishPlan {
                            $0.coverAndProofreadingDaysOverride = PublishPlannerSettings.clampDays(next)
                        }
                    }
                )

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Planned Off-Days")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                        Text("\(plan.plannedOffDays) vacation / unavailable day\(plan.plannedOffDays == 1 ? "" : "s")")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(OmniTheme.highlight)
                    }
                    Spacer()
                    OmniStepper(
                        value: Binding(
                            get: { plan.plannedOffDays },
                            set: { next in
                                vaultStore.updateProjectPublishPlan { $0.plannedOffDays = max(0, next) }
                            }
                        ),
                        in: 0...180,
                        step: 1
                    )
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.45)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
            }

            HStack(spacing: 8) {
                Toggle(
                    "Override Workdays/Wk",
                    isOn: Binding(
                        get: { plan.workingWeekdaysMaskOverride != nil },
                        set: { enabled in
                            vaultStore.updateProjectPublishPlan {
                                $0.workingWeekdaysMaskOverride = enabled
                                    ? PublishPlannerSettings.weekdaysMask(from: rates.workingWeekdays)
                                    : nil
                            }
                        }
                    )
                )
                .toggleStyle(.checkbox)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(OmniTheme.textSecondary)

                ForEach(PublishPlannerSettings.orderedWeekdaysDisplay(), id: \.weekday) { entry in
                    let active = rates.workingWeekdays.contains(entry.weekday)
                    let editable = plan.workingWeekdaysMaskOverride != nil
                    Button(entry.shortName) {
                        var nextDays = rates.workingWeekdays
                        if nextDays.contains(entry.weekday) {
                            guard nextDays.count > 1 else { return }
                            nextDays.remove(entry.weekday)
                        } else {
                            nextDays.insert(entry.weekday)
                        }
                        vaultStore.updateProjectPublishPlan {
                            $0.workingWeekdaysMaskOverride = PublishPlannerSettings.weekdaysMask(from: nextDays)
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(!editable)
                    .opacity(editable ? 1.0 : 0.6)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(active ? .white : OmniTheme.textMuted)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 6).fill(active ? OmniTheme.burgundy.opacity(0.85) : OmniTheme.bgCard.opacity(0.4)))
                    .pointingHandCursor()
                }
            }
        }
        .padding(.top, 4)
    }

    private func overrideDoubleRow(
        title: String,
        isOverridden: Bool,
        value: Double,
        range: ClosedRange<Double>,
        step: Double,
        onToggleOverride: @escaping (Bool) -> Void,
        onStep: @escaping (Double) -> Void
    ) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)
                    Text(isOverridden ? "CUSTOM" : "GLOBAL")
                        .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                        .foregroundColor(isOverridden ? OmniTheme.highlight : OmniTheme.textMuted)
                }
                Text(PublishPlannerEngine.formatNumber(value))
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(isOverridden ? OmniTheme.highlight : OmniTheme.textSecondary)
            }

            Spacer()

            Toggle("", isOn: Binding(get: { isOverridden }, set: onToggleOverride))
                .labelsHidden()
                .toggleStyle(.checkbox)

            if isOverridden {
                OmniStepper(
                    value: Binding(get: { value }, set: onStep),
                    in: range,
                    step: step
                )
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.45)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(isOverridden ? OmniTheme.highlight.opacity(0.4) : OmniTheme.borderSubtle, lineWidth: 0.8))
    }
}

// MARK: - Shared Formatting Helpers

private func statusColor(for status: PublishRunwayStatus) -> Color {
    switch status {
    case .onTrack, .complete: return OmniTheme.statusSuccess
    case .tight: return OmniTheme.statusWarning
    case .behind: return OmniTheme.highlight
    case .noDateSet: return OmniTheme.textMuted
    }
}

private func shortDate(_ date: Date) -> String {
    OmniFormatters.mediumDate(date)
}

private func tinyDate(_ date: Date) -> String {
    OmniFormatters.shortMonthDay(date)
}
