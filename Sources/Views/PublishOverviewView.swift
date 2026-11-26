import SwiftUI

public struct PublishOverviewView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState

    @State private var showOverridesPanel: Bool = false
    @State private var targetPagesDraft: String = ""

    public init(vaultStore: VaultStore, navState: NavigationState) {
        self.vaultStore = vaultStore
        self.navState = navState
    }

    public var body: some View {
        let plan = vaultStore.projectPublishPlan
        let report = vaultStore.publishPlannerReport

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                scheduleControlBar(plan: plan, report: report)

                if showOverridesPanel {
                    ProjectPlannerOverridesCard(vaultStore: vaultStore, plan: plan, rates: report.effectiveRates)
                }

                forecastHeroCard(plan: plan, report: report)

                if report.unplacedReadyVaultHintCount > 0 {
                    unplacedVaultHintBanner(count: report.unplacedReadyVaultHintCount)
                }

                stagesBreakdownCard(plan: plan, report: report)

                HStack(alignment: .top, spacing: 14) {
                    paceAdvisorCard(report: report)
                    launchReadinessCard(report: report)
                }

                chapterMilestonesCard(report: report)
            }
            .padding(18)
        }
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

    private func syncTargetPagesDraft() {
        if let override = vaultStore.projectPublishPlan.targetPagesOverride {
            targetPagesDraft = "\(override)"
        } else {
            targetPagesDraft = ""
        }
    }

    // MARK: - Schedule & Target Bar

    private func scheduleControlBar(plan: ProjectPublishPlan, report: PublishPlannerReport) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("PLANNED PUBLICATION DATE")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(1.1)
                        .foregroundColor(OmniTheme.textMuted)

                    HStack(spacing: 8) {
                        if let currentDate = plan.plannedPublishDate {
                            DatePicker(
                                "",
                                selection: Binding(
                                    get: { currentDate },
                                    set: { newDate in
                                        vaultStore.updateProjectPublishPlan { $0.plannedPublishDate = newDate }
                                    }
                                ),
                                displayedComponents: .date
                            )
                            .labelsHidden()
                            .datePickerStyle(.compact)

                            Button("Clear") {
                                vaultStore.updateProjectPublishPlan { $0.plannedPublishDate = nil }
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textSecondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.65)))
                            .pointingHandCursor()
                        } else {
                            Button("Set Publish Date (+60d)") {
                                let target = Calendar.current.date(byAdding: .day, value: 60, to: Date()) ?? Date()
                                vaultStore.updateProjectPublishPlan { $0.plannedPublishDate = target }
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
                                vaultStore.updateProjectPublishPlan { $0.plannedPublishDate = target }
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
                        Button {
                            let next = max(1, report.effectiveTargetPages - 10)
                            vaultStore.updateProjectPublishPlan { $0.targetPagesOverride = next }
                        } label: {
                            Text("-10")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textPrimary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 5)
                                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.75)))
                        }
                        .buttonStyle(.plain)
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
                            .onSubmit {
                                commitTargetPagesDraft()
                            }

                        Button {
                            let next = report.effectiveTargetPages + 10
                            vaultStore.updateProjectPublishPlan { $0.targetPagesOverride = next }
                        } label: {
                            Text("+10")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.textPrimary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 5)
                                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.75)))
                        }
                        .buttonStyle(.plain)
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

                VStack(alignment: .trailing, spacing: 4) {
                    Text("PROJECT SETTINGS")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(1.1)
                        .foregroundColor(OmniTheme.textMuted)

                    HStack(spacing: 6) {
                        Button {
                            withAnimation(.smooth(duration: 0.16)) {
                                showOverridesPanel.toggle()
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: showOverridesPanel ? "chevron.up" : "slider.horizontal.3")
                                    .font(.system(size: 10, weight: .bold))
                                Text(plan.hasScheduleOverrides ? "Overrides Active" : "Overrides")
                                    .font(.system(size: 10.5, weight: .semibold))
                            }
                            .foregroundColor(plan.hasScheduleOverrides ? OmniTheme.highlight : OmniTheme.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(plan.hasScheduleOverrides ? OmniTheme.burgundy.opacity(0.45) : OmniTheme.bgCard.opacity(0.7)))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(plan.hasScheduleOverrides ? OmniTheme.highlight.opacity(0.5) : OmniTheme.borderSubtle, lineWidth: 0.8))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()

                        Button {
                            navState.openSubTab("settings.planner", in: .settings)
                        } label: {
                            OmniIcon(.settings, size: 12, color: OmniTheme.textSecondary)
                                .frame(width: 26, height: 26)
                                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.7)))
                                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .omniHelpOverlay(
                            title: "Global Planner Settings",
                            detail: "Configure default stage velocities, speech-bubble rate, weekdays, and contingency in Settings → Planner.",
                            systemImage: "slider.horizontal.3"
                        )
                    }
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(OmniTheme.bgDeep.opacity(0.52)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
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

    // MARK: - Forecast Hero Card

    private func forecastHeroCard(plan: ProjectPublishPlan, report: PublishPlannerReport) -> some View {
        let accent = colorForStatus(report.status)
        let daysLeftText = report.calendarDaysLeft.map { "\($0)d" } ?? "—"
        let availText = report.availableWorkdays.map { "\($0)d" } ?? "—"
        let neededText = "\(PublishPlannerEngine.formatNumber(report.totalWorkdaysNeeded))d"
        let projectedText = formattedDateShort(report.projectedFinishDate)
        let bufferSubtitle: String = {
            guard let buf = report.bufferWorkdays else {
                return "\(report.effectiveRates.workingWeekdays.count) workdays/wk"
            }
            if buf >= 0 {
                return "+\(PublishPlannerEngine.formatNumber(buf))d buffer"
            }
            return "-\(PublishPlannerEngine.formatNumber(abs(buf)))d behind"
        }()

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                HStack(spacing: 6) {
                    Circle().fill(accent).frame(width: 8, height: 8)
                    Text(report.status.badgeLabel)
                        .font(.system(size: 10.5, weight: .heavy, design: .monospaced))
                        .tracking(1.1)
                        .foregroundColor(accent)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(accent.opacity(0.16)))
                .overlay(Capsule().stroke(accent.opacity(0.45), lineWidth: 0.9))

                VStack(alignment: .leading, spacing: 2) {
                    Text(report.paceAdvice.headline)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Art Ready: \(report.readyArtPages)/\(report.effectiveTargetPages) · Unfinished: \(report.unfinishedArtPages) · Missing: \(report.missingArtPages) · Speech Bubbles Left: \(report.remainingLetteringPages)p")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundColor(OmniTheme.textSecondary)
                }

                Spacer()
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 165), spacing: 10)], spacing: 10) {
                heroMetricTile(
                    label: "CALENDAR DAYS LEFT",
                    value: daysLeftText,
                    subtitle: report.plannedPublishDate.map { "Due \(formattedDateShort($0))" } ?? "No target date set",
                    accent: report.calendarDaysLeft == nil ? OmniTheme.textMuted : OmniTheme.textPrimary
                )
                heroMetricTile(
                    label: "AVAILABLE WORKDAYS",
                    value: availText,
                    subtitle: "\(report.effectiveRates.workingWeekdays.count)d/wk · \(report.effectiveRates.plannedOffDays) off",
                    accent: OmniTheme.textPrimary
                )
                heroMetricTile(
                    label: "WORKDAYS NEEDED",
                    value: neededText,
                    subtitle: "Includes +\(PublishPlannerEngine.formatNumber(report.effectiveRates.contingencyPercent))% margin",
                    accent: accent
                )
                heroMetricTile(
                    label: "PROJECTED FINISH",
                    value: projectedText,
                    subtitle: bufferSubtitle,
                    accent: accent
                )
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14).fill(OmniTheme.bgDeep.opacity(0.56)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(accent.opacity(0.42), lineWidth: 1.1))
    }

    private func heroMetricTile(label: String, value: String, subtitle: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundColor(accent)
                .lineLimit(1)
            Text(subtitle)
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(OmniTheme.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.bgCard.opacity(0.52)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
    }

    private func unplacedVaultHintBanner(count: Int) -> some View {
        HStack(spacing: 10) {
            OmniIcon(.vault, size: 13, color: OmniTheme.accentTeal)
            Text("\(count) Finished ✓ image\(count == 1 ? "" : "s") exist\(count == 1 ? "s" : "") unplaced in Vault (shown as a reserve hint only — counted once placed in Story).")
                .font(.system(size: 11.5))
                .foregroundColor(OmniTheme.textSecondary)
            Spacer()
            Button("Place in Story →") {
                navState.openSubTab("story.chapters", in: .story)
            }
            .buttonStyle(.plain)
            .font(.system(size: 10.5, weight: .bold))
            .foregroundColor(OmniTheme.accentTeal)
            .pointingHandCursor()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.accentTeal.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(OmniTheme.accentTeal.opacity(0.35), lineWidth: 0.8))
    }

    // MARK: - 5-Stage Timeline & Breakdown

    private func stagesBreakdownCard(plan: ProjectPublishPlan, report: PublishPlannerReport) -> some View {
        let totalDays = max(0.01, report.totalWorkdaysNeeded)

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("5-STAGE EFFORT TIMELINE & WORKLOAD")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textSecondary)
                Spacer()
                Text("TOTAL: \(PublishPlannerEngine.formatNumber(report.totalWorkdaysNeeded)) WORKDAYS")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.highlight)
            }

            if report.totalWorkdaysNeeded > 0 {
                GeometryReader { geo in
                    HStack(spacing: 2) {
                        ForEach(report.stages.filter { $0.workdays > 0 }) { stage in
                            let frac = stage.workdays / totalDays
                            RoundedRectangle(cornerRadius: 4)
                                .fill(colorForStage(stage.id))
                                .frame(width: max(6, (geo.size.width - 10) * frac))
                                .help("\(stage.title): \(PublishPlannerEngine.formatNumber(stage.workdays)) workdays")
                        }
                    }
                }
                .frame(height: 10)
            } else {
                RoundedRectangle(cornerRadius: 4)
                    .fill(OmniTheme.statusSuccess.opacity(0.65))
                    .frame(height: 8)
            }

            VStack(spacing: 7) {
                ForEach(report.stages) { stage in
                    HStack(spacing: 10) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(stage.isComplete ? OmniTheme.statusSuccess : colorForStage(stage.id))
                            .frame(width: 4, height: 28)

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

                        stageActionControl(stage: stage, plan: plan)
                            .frame(width: 112, alignment: .trailing)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.45)))
                }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14).fill(OmniTheme.bgDeep.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }

    @ViewBuilder
    private func stageActionControl(stage: PublishPlannerStageEstimate, plan: ProjectPublishPlan) -> some View {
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
            Button("Finish →") {
                vaultStore.finishFilterMode = .unfinished
                vaultStore.finishFilterChapterId = nil
                navState.openSubTab("finish.workbench", in: .finish)
            }
            .buttonStyle(.plain)
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(OmniTheme.highlight)
            .pointingHandCursor()

        case .speechBubbles:
            Button("Pre-Flight →") {
                navState.openSubTab("publish.preflight", in: .publish)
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

        case .printUploadBuffer:
            Button(plan.isPrintUploadBufferDone ? "Done ✓" : "Mark Done") {
                vaultStore.updateProjectPublishPlan { $0.isPrintUploadBufferDone.toggle() }
            }
            .buttonStyle(.plain)
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(plan.isPrintUploadBufferDone ? OmniTheme.statusSuccess : OmniTheme.textPrimary)
            .padding(.horizontal, 7)
            .padding(.vertical, 3.5)
            .background(RoundedRectangle(cornerRadius: 6).fill(plan.isPrintUploadBufferDone ? OmniTheme.statusSuccess.opacity(0.16) : OmniTheme.bgDeep.opacity(0.7)))
            .pointingHandCursor()

        case .contingency:
            Text("Buffer")
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
        }
    }

    // MARK: - Pace & Bottleneck Advisor

    private func paceAdvisorCard(report: PublishPlannerReport) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                OmniIcon(.sparkle, size: 12, color: OmniTheme.highlight)
                Text("PACE & BOTTLENECK ADVISOR")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textSecondary)
                Spacer()
            }

            HStack(spacing: 6) {
                Text("BOTTLENECK:")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
                Text(report.paceAdvice.bottleneckStageTitle)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(OmniTheme.highlight)
            }

            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(report.paceAdvice.options.enumerated()), id: \.offset) { _, option in
                    HStack(alignment: .top, spacing: 7) {
                        Circle()
                            .fill(OmniTheme.highlight)
                            .frame(width: 5, height: 5)
                            .padding(.top, 5)
                        Text(option)
                            .font(.system(size: 11.5))
                            .foregroundColor(OmniTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if let recommendedDate = report.paceAdvice.recommendedPublishDate {
                Button("Shift Planned Publish Date to \(formattedDateShort(recommendedDate))") {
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
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(OmniTheme.bgDeep.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }

    // MARK: - Launch Readiness Checklist

    private func launchReadinessCard(report: PublishPlannerReport) -> some View {
        let passedCount = report.readinessItems.filter(\.isPassed).count

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                OmniIcon(.checklist, size: 12, color: OmniTheme.statusSuccess)
                Text("LAUNCH READINESS (\(passedCount)/\(report.readinessItems.count))")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textSecondary)
                Spacer()
            }

            VStack(spacing: 6) {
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
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.4)))
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(OmniTheme.bgDeep.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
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

    // MARK: - Chapter Milestones & Lettering Progress

    private func chapterMilestonesCard(report: PublishPlannerReport) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("CHAPTER MILESTONE SCHEDULE & SPEECH-BUBBLE TRACKING")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textSecondary)
                Spacer()
                Text("Chapters with an up-to-date PDF automatically count as Lettered ✓")
                    .font(.system(size: 10.5))
                    .foregroundColor(OmniTheme.textMuted)
            }

            if report.chapterMilestones.isEmpty {
                HStack(spacing: 10) {
                    OmniIcon(.scenes, size: 16, color: OmniTheme.textMuted)
                    Text("No story chapters created yet. Add chapters in Story → Chapters to compute per-chapter deadlines.")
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
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14).fill(OmniTheme.bgDeep.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }

    private func chapterMilestoneRow(milestone: ChapterMilestoneEstimate) -> some View {
        let ch = milestone.chapter

        return HStack(spacing: 10) {
            Circle()
                .fill(Color(hex: ch.colorHex))
                .frame(width: 9, height: 9)

            VStack(alignment: .leading, spacing: 2) {
                Text(String(format: "%02d · %@", milestone.chapterIndex + 1, ch.title))
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(OmniTheme.textPrimary)
                    .lineLimit(1)

                Text("Art: \(milestone.finishedArtPages) ✓ / \(ch.targetPages) target (\(milestone.missingArtPages) missing, \(milestone.unfinishedArtPages) unfinished)")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(OmniTheme.textSecondary)
            }
            .frame(minWidth: 210, alignment: .leading)

            Spacer()

            // Inline Lettering Control
            if milestone.letteringSource == .chapterPDF {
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
            } else {
                HStack(spacing: 6) {
                    if milestone.hasOutdatedPDF {
                        Text("PDF OUTDATED")
                            .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                            .foregroundColor(OmniTheme.statusWarning)
                    }

                    Button {
                        vaultStore.setChapterLetteringProgress(
                            chapterId: ch.id,
                            isComplete: !ch.isLetteringComplete,
                            letteredPagesOverride: ch.letteredPagesOverride
                        )
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: ch.isLetteringComplete ? "checkmark.circle.fill" : "text.bubble")
                                .font(.system(size: 10))
                            Text(ch.isLetteringComplete ? "Lettered ✓" : "Mark Lettered")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .foregroundColor(ch.isLetteringComplete ? OmniTheme.statusSuccess : OmniTheme.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 6).fill(ch.isLetteringComplete ? OmniTheme.statusSuccess.opacity(0.16) : OmniTheme.bgDeep.opacity(0.75)))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(ch.isLetteringComplete ? OmniTheme.statusSuccess.opacity(0.45) : OmniTheme.borderSubtle, lineWidth: 0.7))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()

                    if !ch.isLetteringComplete {
                        HStack(spacing: 4) {
                            Button("-") {
                                let next = max(0, milestone.letteredPages - 1)
                                vaultStore.setChapterLetteringProgress(
                                    chapterId: ch.id,
                                    isComplete: false,
                                    letteredPagesOverride: next == 0 ? nil : next
                                )
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textPrimary)
                            .frame(width: 20, height: 20)
                            .background(RoundedRectangle(cornerRadius: 4).fill(OmniTheme.bgDeep.opacity(0.7)))
                            .pointingHandCursor()

                            Text("\(milestone.letteredPages)/\(milestone.effectivePages)p")
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundColor(OmniTheme.textPrimary)
                                .frame(minWidth: 46, alignment: .center)

                            Button("+") {
                                let next = min(milestone.effectivePages, milestone.letteredPages + 1)
                                vaultStore.setChapterLetteringProgress(
                                    chapterId: ch.id,
                                    isComplete: next >= milestone.effectivePages,
                                    letteredPagesOverride: next
                                )
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textPrimary)
                            .frame(width: 20, height: 20)
                            .background(RoundedRectangle(cornerRadius: 4).fill(OmniTheme.bgDeep.opacity(0.7)))
                            .pointingHandCursor()
                        }
                    }
                }
            }

            VStack(alignment: .trailing, spacing: 1) {
                Text(milestone.isComplete ? "Done ✓" : formattedDateShort(milestone.projectedCompletionDate))
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(milestone.isComplete ? OmniTheme.statusSuccess : OmniTheme.textPrimary)
                Text(milestone.isComplete ? "0d left" : "\(PublishPlannerEngine.formatNumber(milestone.remainingWorkdays))d work")
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
            }
            .frame(width: 96, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.bgCard.opacity(0.45)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(milestone.isComplete ? OmniTheme.statusSuccess.opacity(0.35) : OmniTheme.borderSubtle, lineWidth: 0.8))
    }

    // MARK: - Formatting & Palette

    private func colorForStatus(_ status: PublishRunwayStatus) -> Color {
        switch status {
        case .onTrack, .complete: return OmniTheme.statusSuccess
        case .tight: return OmniTheme.statusWarning
        case .behind: return OmniTheme.highlight
        case .noDateSet: return OmniTheme.textMuted
        }
    }

    private func colorForStage(_ stageId: PublishPlannerStageId) -> Color {
        switch stageId {
        case .missingArt: return OmniTheme.highlight
        case .unfinishedArt: return OmniTheme.statusWarning
        case .speechBubbles: return OmniTheme.accentTeal
        case .coverProofreading: return OmniTheme.crimson
        case .printUploadBuffer: return OmniTheme.burgundy
        case .contingency: return OmniTheme.textMuted
        }
    }

    private func formattedDateShort(_ date: Date) -> String {
        let df = DateFormatter()
        df.dateFormat = "MMM d, yyyy"
        return df.string(from: date)
    }
}

// MARK: - Collapsible Per-Project Overrides Card

private struct ProjectPlannerOverridesCard: View {
    @ObservedObject var vaultStore: VaultStore
    let plan: ProjectPublishPlan
    let rates: EffectivePlannerRates

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("PER-PROJECT SCHEDULE OVERRIDES")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.highlight)
                Spacer()
                if plan.hasScheduleOverrides {
                    Button("Reset to Global Defaults") {
                        vaultStore.clearProjectPlannerOverrides()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(OmniTheme.highlight)
                    .pointingHandCursor()
                }
            }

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

                overrideDoubleRow(
                    title: "Print Upload Buffer (days)",
                    isOverridden: plan.printUploadBufferDaysOverride != nil,
                    value: rates.printUploadBufferDays,
                    range: 0.0...60.0,
                    step: 1.0,
                    onToggleOverride: { enabled in
                        vaultStore.updateProjectPublishPlan {
                            $0.printUploadBufferDaysOverride = enabled ? rates.printUploadBufferDays : nil
                        }
                    },
                    onStep: { next in
                        vaultStore.updateProjectPublishPlan {
                            $0.printUploadBufferDaysOverride = PublishPlannerSettings.clampDays(next)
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
                    Stepper(
                        "",
                        value: Binding(
                            get: { plan.plannedOffDays },
                            set: { next in
                                vaultStore.updateProjectPublishPlan { $0.plannedOffDays = max(0, next) }
                            }
                        ),
                        in: 0...180,
                        step: 1
                    )
                    .labelsHidden()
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
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(OmniTheme.bgDeep.opacity(0.54)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(OmniTheme.highlight.opacity(0.35), lineWidth: 1.0))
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
                Stepper("", value: Binding(get: { value }, set: onStep), in: range, step: step)
                    .labelsHidden()
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.45)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(isOverridden ? OmniTheme.highlight.opacity(0.4) : OmniTheme.borderSubtle, lineWidth: 0.8))
    }
}
