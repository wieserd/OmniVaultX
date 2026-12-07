import Foundation
import CoreGraphics
import ImageIO
import PDFKit

// MARK: - Publication Planner Engine

public struct PublishPlannerEngine: Sendable {

    public static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 1970
        let m = comps.month ?? 1
        let d = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    /// Counts working weekdays in `[startDay, endDay)` (half-open).
    public static func countWorkdays(
        from startDay: Date,
        to endDay: Date,
        workingWeekdays: Set<Int>,
        plannedOffDays: Int = 0,
        calendar: Calendar = .current
    ) -> Int {
        let validDays = PublishPlannerSettings.sanitizeWeekdays(workingWeekdays)
        let start = calendar.startOfDay(for: startDay)
        let end = calendar.startOfDay(for: endDay)
        let calDays = calendar.dateComponents([.day], from: start, to: end).day ?? 0
        guard calDays > 0 else { return 0 }

        var count = 0
        for offset in 0..<calDays {
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { continue }
            if validDays.contains(calendar.component(.weekday, from: day)) {
                count += 1
            }
        }
        return max(0, count - max(0, plannedOffDays))
    }

    /// Counts working weekdays in `[startDay ... endDay]` inclusive, minus `plannedOffDays` (floored at 0).
    public static func countWorkdaysInclusive(
        from startDay: Date,
        to endDay: Date,
        workingWeekdays: Set<Int>,
        plannedOffDays: Int = 0,
        calendar: Calendar = .current
    ) -> Int {
        let validDays = PublishPlannerSettings.sanitizeWeekdays(workingWeekdays)
        let start = calendar.startOfDay(for: startDay)
        let end = calendar.startOfDay(for: endDay)
        let calDays = calendar.dateComponents([.day], from: start, to: end).day ?? 0
        guard calDays >= 0 else { return 0 }

        var count = 0
        for offset in 0...calDays {
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { continue }
            if validDays.contains(calendar.component(.weekday, from: day)) {
                count += 1
            }
        }
        return max(0, count - max(0, plannedOffDays))
    }

    /// Returns the calendar date on which `workdaysNeeded` (+ `plannedOffDays`) working days finish,
    /// counting `[startDay ... projected]` inclusive.
    public static func projectedFinishDate(
        from startDay: Date,
        workdaysNeeded: Double,
        plannedOffDays: Int = 0,
        workingWeekdays: Set<Int>,
        calendar: Calendar = .current
    ) -> Date {
        let wholeNeeded = Int(ceil(max(0.0, workdaysNeeded)))
        return addWorkdaysInclusive(
            from: startDay,
            workdays: wholeNeeded,
            plannedOffDays: plannedOffDays,
            workingWeekdays: workingWeekdays,
            calendar: calendar
        )
    }

    public static func addWorkdaysInclusive(
        from startDay: Date,
        workdays: Int,
        plannedOffDays: Int = 0,
        workingWeekdays: Set<Int>,
        calendar: Calendar = .current
    ) -> Date {
        let validDays = PublishPlannerSettings.sanitizeWeekdays(workingWeekdays)
        let start = calendar.startOfDay(for: startDay)
        let total = max(0, workdays) + max(0, plannedOffDays)
        guard total > 0 else { return start }

        var counted = 0
        var offset = 0
        let maxSearchDays = 36500
        while offset < maxSearchDays {
            if let candidate = calendar.date(byAdding: .day, value: offset, to: start),
               validDays.contains(calendar.component(.weekday, from: candidate)) {
                counted += 1
                if counted >= total {
                    return candidate
                }
            }
            offset += 1
        }
        return calendar.date(byAdding: .day, value: maxSearchDays, to: start) ?? start
    }

    /// Finds the start date such that `[startDate ... endDay]` inclusive contains `workdays` working days.
    public static func subtractWorkdaysInclusive(
        endingOn endDay: Date,
        workdays: Int,
        workingWeekdays: Set<Int>,
        calendar: Calendar = .current
    ) -> Date {
        let validDays = PublishPlannerSettings.sanitizeWeekdays(workingWeekdays)
        let end = calendar.startOfDay(for: endDay)
        let needed = max(1, workdays)

        var counted = 0
        var offset = 0
        let maxSearchDays = 36500
        while offset < maxSearchDays {
            if let candidate = calendar.date(byAdding: .day, value: -offset, to: end),
               validDays.contains(calendar.component(.weekday, from: candidate)) {
                counted += 1
                if counted >= needed {
                    return candidate
                }
            }
            offset += 1
        }
        return end
    }

    public static func previousWorkday(
        before date: Date,
        workingWeekdays: Set<Int>,
        calendar: Calendar = .current
    ) -> Date {
        let validDays = PublishPlannerSettings.sanitizeWeekdays(workingWeekdays)
        let anchor = calendar.startOfDay(for: date)
        for offset in 1...30 {
            if let candidate = calendar.date(byAdding: .day, value: -offset, to: anchor),
               validDays.contains(calendar.component(.weekday, from: candidate)) {
                return candidate
            }
        }
        return calendar.date(byAdding: .day, value: -1, to: anchor) ?? anchor
    }

    public static func resolveEffectiveRates(
        plan: ProjectPublishPlan,
        settings: PublishPlannerSettings
    ) -> EffectivePlannerRates {
        let missingRate = PublishPlannerSettings.clampRate(
            plan.missingArtPagesPerDayOverride ?? settings.missingArtPagesPerDay
        )
        let unfinishedRate = PublishPlannerSettings.clampRate(
            plan.unfinishedArtPagesPerDayOverride ?? settings.unfinishedArtPagesPerDay
        )
        let bubblesRate = PublishPlannerSettings.clampRate(
            plan.speechBubblesPagesPerDayOverride ?? settings.speechBubblesPagesPerDay
        )
        let coverDays = PublishPlannerSettings.clampDays(
            plan.coverAndProofreadingDaysOverride ?? settings.coverAndProofreadingDays
        )
        let bufferDays = PublishPlannerSettings.clampDays(
            plan.printUploadBufferDaysOverride ?? settings.printUploadBufferDays
        )
        let contingencyPct = PublishPlannerSettings.clampContingency(
            plan.contingencyPercentOverride ?? settings.contingencyPercent
        )
        let weekdays: Set<Int>
        if let mask = plan.workingWeekdaysMaskOverride {
            weekdays = PublishPlannerSettings.weekdays(fromMask: mask)
        } else {
            weekdays = PublishPlannerSettings.sanitizeWeekdays(settings.workingWeekdays)
        }

        return EffectivePlannerRates(
            missingArtPagesPerDay: missingRate,
            unfinishedArtPagesPerDay: unfinishedRate,
            speechBubblesPagesPerDay: bubblesRate,
            uploadLeadCalendarDays: PublishPlannerSettings.clampCalendarLeadDays(settings.uploadLeadCalendarDays, maxDays: 60),
            finishBeforeUploadCalendarDays: PublishPlannerSettings.clampCalendarLeadDays(settings.finishBeforeUploadCalendarDays, maxDays: 30),
            coverAndProofreadingDays: coverDays,
            printUploadBufferDays: bufferDays,
            contingencyPercent: contingencyPct,
            workingWeekdays: weekdays,
            onTrackBufferDays: PublishPlannerSettings.clampDays(settings.onTrackBufferDays),
            plannedOffDays: max(0, plan.plannedOffDays)
        )
    }

    public static func formatPagesPerDay(_ rate: Double) -> String {
        let cleanRate = max(0.5, rate)
        let rateText = formatNumber(cleanRate)
        if cleanRate >= 1.0 {
            return "\(rateText)/day (1d / \(rateText)p)"
        }
        let daysPerPage = 1.0 / cleanRate
        return "\(rateText)/day (\(formatNumber(daysPerPage))d / 1p)"
    }

    public static func formatNumber(_ value: Double) -> String {
        if abs(value - value.rounded()) < 0.05 {
            return "\(Int(value.rounded()))"
        }
        return String(format: "%.1f", value)
    }

    public static func buildReport(
        plan: ProjectPublishPlan,
        settings: PublishPlannerSettings,
        preFlight: PreFlightReport,
        storyQuotaReport: StoryQuotaReport,
        assets: [VaultAsset],
        activityLogs: [ProductionActivityEntry] = [],
        printSpec: PrintSpecReport? = nil,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> PublishPlannerReport {
        let rates = resolveEffectiveRates(plan: plan, settings: settings)
        let autoTargetPages = preFlight.chapterSummaries.reduce(0) { $0 + max(0, $1.chapter.targetPages) }
        let effectiveTargetPages: Int
        if let override = plan.targetPagesOverride {
            effectiveTargetPages = max(0, override)
        } else {
            effectiveTargetPages = max(autoTargetPages, preFlight.totalPlaced)
        }

        let placedPages = preFlight.totalPlaced
        let readyArtPages = preFlight.finishedCount
        let unfinishedArtPages = preFlight.unfinishedCount
        let missingArtPages = max(0, effectiveTargetPages - placedPages)
        let unplacedReadyHint = assets.filter { !$0.isInStory && $0.isFinished }.count
        let placedAssetIds = Set(assets.filter(\.isInStory).map(\.id))

        // Per-chapter lettering & milestone computation
        var chapterSumPagesForLettering = 0
        var chapterLetteredPagesTotal = 0
        var chapterRemainingLetteringTotal = 0
        var cumulativeChapterDays = 0.0
        let contingencyMultiplier = 1.0 + (rates.contingencyPercent / 100.0)

        struct RawChapterCalc {
            let summary: PreFlightChapterSummary
            let effectivePages: Int
            let missingArt: Int
            let unfinishedArt: Int
            let letteredPages: Int
            let remainingLettering: Int
            let source: ChapterLetteringSource
            let chapterWorkdays: Double
            let isComplete: Bool
        }

        var rawChapterCalcs: [RawChapterCalc] = []
        rawChapterCalcs.reserveCapacity(preFlight.chapterSummaries.count)

        for summary in preFlight.chapterSummaries {
            let chEffectivePages = max(0, max(summary.chapter.targetPages, summary.totalPlaced))
            let chMissingArt = max(0, summary.chapter.targetPages - summary.totalPlaced)
            let chUnfinishedArt = summary.unfinishedCount

            let lettered: Int
            let source: ChapterLetteringSource
            if summary.isPdfReady && !summary.isChapterPdfOutdated {
                lettered = chEffectivePages
                source = .chapterPDF
            } else if summary.speechBubblesDoneCount > 0 {
                lettered = min(chEffectivePages, summary.speechBubblesDoneCount)
                source = .perPage
            } else if summary.chapter.isLetteringComplete {
                lettered = chEffectivePages
                source = .manualComplete
            } else if let manualCount = summary.chapter.letteredPagesOverride {
                lettered = min(chEffectivePages, max(0, manualCount))
                source = .manualCount
            } else {
                lettered = 0
                source = .none
            }

            let chRemainingLettering = max(0, chEffectivePages - lettered)
            let chWorkdays = (Double(chMissingArt) / rates.missingArtPagesPerDay)
                + (Double(chUnfinishedArt) / rates.unfinishedArtPagesPerDay)
                + (Double(chRemainingLettering) / rates.speechBubblesPagesPerDay)
            let isChDone = chMissingArt == 0 && chUnfinishedArt == 0 && chRemainingLettering == 0

            chapterSumPagesForLettering += chEffectivePages
            chapterLetteredPagesTotal += lettered
            chapterRemainingLetteringTotal += chRemainingLettering

            rawChapterCalcs.append(RawChapterCalc(
                summary: summary,
                effectivePages: chEffectivePages,
                missingArt: chMissingArt,
                unfinishedArt: chUnfinishedArt,
                letteredPages: lettered,
                remainingLettering: chRemainingLettering,
                source: source,
                chapterWorkdays: chWorkdays,
                isComplete: isChDone
            ))
        }

        let extraUnassignedTargetPages = max(0, effectiveTargetPages - chapterSumPagesForLettering)
        let totalRemainingLetteringPages = chapterRemainingLetteringTotal + extraUnassignedTargetPages

        // Date Chain: Publishing Date -> Upload Date -> Finish Date -> Workdays Until Finish
        let startDay = calendar.startOfDay(for: now)
        let plannedPublishDate = plan.plannedPublishDate.map { calendar.startOfDay(for: $0) }
        let uploadDate = plannedPublishDate.flatMap {
            calendar.date(byAdding: .day, value: -rates.uploadLeadCalendarDays, to: $0)
        }
        let finishDate = uploadDate.flatMap {
            calendar.date(byAdding: .day, value: -rates.finishBeforeUploadCalendarDays, to: $0)
        }

        let calDaysLeft = plannedPublishDate.flatMap {
            calendar.dateComponents([.day], from: startDay, to: $0).day
        }
        let calDaysUntilFinish = finishDate.flatMap {
            calendar.dateComponents([.day], from: startDay, to: $0).day
        }
        let workdaysUntilFinish = finishDate.map {
            countWorkdaysInclusive(
                from: startDay,
                to: $0,
                workingWeekdays: rates.workingWeekdays,
                plannedOffDays: rates.plannedOffDays,
                calendar: calendar
            )
        }

        // Stages & Workdays
        let missingArtDays = Double(missingArtPages) / rates.missingArtPagesPerDay
        let unfinishedArtDays = Double(unfinishedArtPages) / rates.unfinishedArtPagesPerDay
        let speechBubblesDays = Double(totalRemainingLetteringPages) / rates.speechBubblesPagesPerDay
        let coverDays = plan.isCoverAndProofreadingDone ? 0.0 : rates.coverAndProofreadingDays
        let extraUploadWorkdays = plan.printUploadBufferDaysOverride.map {
            plan.isPrintUploadBufferDone ? 0.0 : PublishPlannerSettings.clampDays($0)
        } ?? 0.0

        let rawWorkdaysNeeded = missingArtDays + unfinishedArtDays + speechBubblesDays + coverDays + extraUploadWorkdays
        let contingencyDays = rawWorkdaysNeeded * (rates.contingencyPercent / 100.0)
        let totalWorkdaysNeeded = rawWorkdaysNeeded + contingencyDays

        let artProgressRatio: Double = effectiveTargetPages == 0
            ? (placedPages == 0 ? 0.0 : 1.0)
            : Double(placedPages) / Double(effectiveTargetPages)
        let finishProgressRatio: Double = placedPages == 0
            ? (missingArtPages == 0 ? 1.0 : 0.0)
            : Double(readyArtPages) / Double(placedPages)
        let bubblesProgressRatio: Double = effectiveTargetPages == 0
            ? (totalRemainingLetteringPages == 0 ? 1.0 : 0.0)
            : Double(chapterLetteredPagesTotal) / Double(effectiveTargetPages)

        let stages: [PublishPlannerStageEstimate] = [
            PublishPlannerStageEstimate(
                id: .missingArt,
                title: "1. Missing Art (Gen & Select)",
                subtitle: "\(missingArtPages) page\(missingArtPages == 1 ? "" : "s") still needed in Story (\(readyArtPages) ready placed / \(effectiveTargetPages) target)",
                unitSummary: "\(missingArtPages)p",
                workdays: missingArtDays,
                completionRatio: artProgressRatio,
                isComplete: missingArtPages == 0,
                isToggleable: false,
                rateSummary: formatPagesPerDay(rates.missingArtPagesPerDay)
            ),
            PublishPlannerStageEstimate(
                id: .unfinishedArt,
                title: "2. Unfinished Art (Rework & Upscale)",
                subtitle: "\(unfinishedArtPages) placed page\(unfinishedArtPages == 1 ? "" : "s") not marked Finished ✓ yet",
                unitSummary: "\(unfinishedArtPages)p",
                workdays: unfinishedArtDays,
                completionRatio: finishProgressRatio,
                isComplete: unfinishedArtPages == 0,
                isToggleable: false,
                rateSummary: formatPagesPerDay(rates.unfinishedArtPagesPerDay)
            ),
            PublishPlannerStageEstimate(
                id: .speechBubbles,
                title: "3. Speech Bubbles & Affinity Layout",
                subtitle: "\(totalRemainingLetteringPages) page\(totalRemainingLetteringPages == 1 ? "" : "s") remaining to letter & lay out",
                unitSummary: "\(totalRemainingLetteringPages)p",
                workdays: speechBubblesDays,
                completionRatio: bubblesProgressRatio,
                isComplete: totalRemainingLetteringPages == 0,
                isToggleable: false,
                rateSummary: formatPagesPerDay(rates.speechBubblesPagesPerDay)
            ),
            PublishPlannerStageEstimate(
                id: .coverProofreading,
                title: "4. Cover Design & Proofreading",
                subtitle: plan.isCoverAndProofreadingDone ? "Marked Done ✓ for this project" : "Optional fixed block before Finish Date",
                unitSummary: plan.isCoverAndProofreadingDone ? "Done ✓" : "\(formatNumber(coverDays))d",
                workdays: coverDays,
                completionRatio: (plan.isCoverAndProofreadingDone || coverDays == 0) ? 1.0 : 0.0,
                isComplete: plan.isCoverAndProofreadingDone || coverDays == 0,
                isToggleable: true,
                rateSummary: "Fixed"
            ),
            PublishPlannerStageEstimate(
                id: .contingency,
                title: "Contingency Padding",
                subtitle: "\(formatNumber(rates.contingencyPercent))% safety margin across production work",
                unitSummary: "+\(formatNumber(rates.contingencyPercent))%",
                workdays: contingencyDays,
                completionRatio: (rawWorkdaysNeeded == 0 || contingencyDays == 0) ? 1.0 : 0.0,
                isComplete: rawWorkdaysNeeded == 0 || contingencyDays == 0,
                isToggleable: false,
                rateSummary: "Safety %"
            )
        ]

        // Milestones
        let milestones: [ChapterMilestoneEstimate] = rawChapterCalcs.map { calc in
            cumulativeChapterDays += calc.chapterWorkdays * contingencyMultiplier
            let date = calc.isComplete
                ? startDay
                : projectedFinishDate(
                    from: startDay,
                    workdaysNeeded: cumulativeChapterDays,
                    plannedOffDays: rates.plannedOffDays,
                    workingWeekdays: rates.workingWeekdays,
                    calendar: calendar
                )
            return ChapterMilestoneEstimate(
                chapter: calc.summary.chapter,
                chapterIndex: calc.summary.chapterIndex,
                effectivePages: calc.effectivePages,
                placedPages: calc.summary.totalPlaced,
                finishedArtPages: calc.summary.finishedCount,
                missingArtPages: calc.missingArt,
                unfinishedArtPages: calc.unfinishedArt,
                letteredPages: calc.letteredPages,
                remainingLetteringPages: calc.remainingLettering,
                letteringSource: calc.source,
                hasOutdatedPDF: calc.summary.isChapterPdfOutdated,
                remainingWorkdays: calc.chapterWorkdays,
                projectedCompletionDate: date,
                isComplete: calc.isComplete
            )
        }

        let projectedFinish = projectedFinishDate(
            from: startDay,
            workdaysNeeded: totalWorkdaysNeeded,
            plannedOffDays: rates.plannedOffDays,
            workingWeekdays: rates.workingWeekdays,
            calendar: calendar
        )

        let bufferWorkdays: Double?
        let status: PublishRunwayStatus

        if let availFinish = workdaysUntilFinish {
            let buf = Double(availFinish) - totalWorkdaysNeeded
            bufferWorkdays = buf
            if totalWorkdaysNeeded <= 0.0001 {
                status = .complete
            } else if buf < 0 {
                status = .behind
            } else if buf >= rates.onTrackBufferDays {
                status = .onTrack
            } else {
                status = .tight
            }
        } else {
            bufferWorkdays = nil
            status = (totalWorkdaysNeeded <= 0.0001 && effectiveTargetPages > 0) ? .complete : .noDateSet
        }

        // Daily Workload (SOLL/IST Today) + Blocker + Dependency + Gantt
        let dailyAndGantt = buildDailyAndGantt(
            startDay: startDay,
            finishDate: finishDate,
            uploadDate: uploadDate,
            plannedPublishDate: plannedPublishDate,
            workdaysUntilFinish: workdaysUntilFinish,
            missingArtPages: missingArtPages,
            unfinishedArtPages: unfinishedArtPages,
            readyArtPages: readyArtPages,
            chapterLetteredPagesTotal: chapterLetteredPagesTotal,
            totalRemainingLetteringPages: totalRemainingLetteringPages,
            missingArtDays: missingArtDays,
            unfinishedArtDays: unfinishedArtDays,
            speechBubblesDays: speechBubblesDays,
            coverDays: coverDays,
            rates: rates,
            activityLogs: activityLogs,
            placedAssetIds: placedAssetIds,
            calendar: calendar
        )

        // Launch Readiness Checklist
        let quotaPass = storyQuotaReport.isEmpty || storyQuotaReport.missingQuotas == 0
        let quotaDetail: String
        if storyQuotaReport.isEmpty {
            quotaDetail = "No Story Quota rules defined (optional)"
        } else {
            quotaDetail = "\(storyQuotaReport.metQuotas) / \(storyQuotaReport.totalQuotas) Story Quotas satisfied"
        }

        let artPass = effectiveTargetPages > 0 && missingArtPages == 0 && unfinishedArtPages == 0 && preFlight.missingFileCount == 0
        let coverPass = printSpec?.isCoverReady ?? false
        let coverDetail = printSpec?.fullWrapInspection.status != .missing
            ? (printSpec?.fullWrapInspection.detail ?? "Check Cover & Print Specs")
            : (printSpec?.frontInspection.detail ?? "Attach Full-Wrap or Front Cover")
        let pdfsPass = preFlight.isPdfMergeReady && preFlight.chaptersWithOutdatedPdfCount == 0

        let readinessItems: [LaunchReadinessItem] = [
            LaunchReadinessItem(
                id: "auto.quotas",
                title: "Story Quotas Satisfied",
                detail: quotaDetail,
                isPassed: quotaPass,
                isManual: false,
                manualKey: nil
            ),
            LaunchReadinessItem(
                id: "auto.art",
                title: "All Target Art Placed & Finished ✓",
                detail: "\(readyArtPages) Finished ✓ / \(effectiveTargetPages) target pages (\(unfinishedArtPages) unfinished, \(missingArtPages) missing)",
                isPassed: artPass,
                isManual: false,
                manualKey: nil
            ),
            LaunchReadinessItem(
                id: "auto.cover",
                title: "Cover & Spine Print Specs Ready",
                detail: coverDetail,
                isPassed: coverPass,
                isManual: false,
                manualKey: nil
            ),
            LaunchReadinessItem(
                id: "auto.pdfs",
                title: "All Chapter PDFs Up-to-Date",
                detail: "\(preFlight.chaptersWithReadyPdfCount) / \(preFlight.totalChapters) chapters attached (\(preFlight.chaptersWithOutdatedPdfCount) outdated)",
                isPassed: pdfsPass,
                isManual: false,
                manualKey: nil
            ),
            LaunchReadinessItem(
                id: "manual.copyright",
                title: "Copyright & Colophon Page Checked",
                detail: "Manual release sign-off before upload",
                isPassed: plan.isCopyrightVerified,
                isManual: true,
                manualKey: "copyright"
            ),
            LaunchReadinessItem(
                id: "manual.proofOrdered",
                title: "Physical Print Proof Ordered",
                detail: "Confirm galley/proof copy submitted to printer",
                isPassed: plan.isProofOrdered,
                isManual: true,
                manualKey: "proofOrdered"
            ),
            LaunchReadinessItem(
                id: "manual.proofApproved",
                title: "Print Proof Visually Approved ✓",
                detail: "Final physical trim, bleed & color sign-off",
                isPassed: plan.isProofApproved,
                isManual: true,
                manualKey: "proofApproved"
            )
        ]

        // Pace & Bottleneck Advisor
        let advice = buildPaceAdvice(
            status: status,
            stages: stages,
            effectiveTargetPages: effectiveTargetPages,
            missingArtPages: missingArtPages,
            unfinishedArtPages: unfinishedArtPages,
            remainingLetteringPages: totalRemainingLetteringPages,
            rawWorkdaysNeeded: rawWorkdaysNeeded,
            totalWorkdaysNeeded: totalWorkdaysNeeded,
            availableWorkdays: workdaysUntilFinish,
            bufferWorkdays: bufferWorkdays,
            coverDays: coverDays,
            contingencyMultiplier: contingencyMultiplier,
            plannedPublishDate: plannedPublishDate,
            finishDate: finishDate,
            projectedFinishDate: projectedFinish,
            startDay: startDay,
            rates: rates,
            calendar: calendar
        )

        return PublishPlannerReport(
            effectiveTargetPages: effectiveTargetPages,
            autoTargetPages: autoTargetPages,
            placedPages: placedPages,
            readyArtPages: readyArtPages,
            unfinishedArtPages: unfinishedArtPages,
            missingArtPages: missingArtPages,
            unplacedReadyVaultHintCount: unplacedReadyHint,
            totalLetteredPages: chapterLetteredPagesTotal,
            remainingLetteringPages: totalRemainingLetteringPages,
            rawWorkdaysNeeded: rawWorkdaysNeeded,
            contingencyWorkdays: contingencyDays,
            totalWorkdaysNeeded: totalWorkdaysNeeded,
            plannedPublishDate: plannedPublishDate,
            uploadDate: uploadDate,
            finishDate: finishDate,
            calendarDaysLeft: calDaysLeft,
            calendarDaysUntilFinish: calDaysUntilFinish,
            workdaysUntilFinish: workdaysUntilFinish,
            availableWorkdays: workdaysUntilFinish,
            bufferWorkdays: bufferWorkdays,
            projectedFinishDate: projectedFinish,
            status: status,
            dailyWorkload: dailyAndGantt.daily,
            ganttTracks: dailyAndGantt.tracks,
            ganttSpanEndDate: dailyAndGantt.spanEndDate,
            stages: stages,
            chapterMilestones: milestones,
            readinessItems: readinessItems,
            paceAdvice: advice,
            effectiveRates: rates
        )
    }

    // MARK: - Daily SOLL/IST, Blocker, Dependency & Gantt Builder

    private static func buildDailyAndGantt(
        startDay: Date,
        finishDate: Date?,
        uploadDate: Date?,
        plannedPublishDate: Date?,
        workdaysUntilFinish: Int?,
        missingArtPages: Int,
        unfinishedArtPages: Int,
        readyArtPages: Int,
        chapterLetteredPagesTotal: Int,
        totalRemainingLetteringPages: Int,
        missingArtDays: Double,
        unfinishedArtDays: Double,
        speechBubblesDays: Double,
        coverDays: Double,
        rates: EffectivePlannerRates,
        activityLogs: [ProductionActivityEntry],
        placedAssetIds: Set<String>,
        calendar: Calendar
    ) -> (daily: DailyWorkloadReport, tracks: [ScheduleGanttTrack], spanEndDate: Date) {
        let todayKey = dayKey(for: startDay, calendar: calendar)

        // Aggregate daily IST logs
        var artByDay: [String: Int] = [:]
        var bubblesByDay: [String: Int] = [:]
        for entry in activityLogs {
            switch entry.activityType {
            case .artReady:
                if entry.assetId == nil || placedAssetIds.contains(entry.assetId!) {
                    artByDay[entry.dayKey, default: 0] += entry.delta
                }
            case .speechBubbles:
                bubblesByDay[entry.dayKey, default: 0] += entry.delta
            }
        }

        let artIstToday = max(0, artByDay[todayKey] ?? 0)
        let bubblesIstToday = max(0, bubblesByDay[todayKey] ?? 0)

        var recentSevenDays: [DailyProductionSummary] = []
        recentSevenDays.reserveCapacity(7)
        for offset in stride(from: -6, through: 0, by: 1) {
            let d = calendar.date(byAdding: .day, value: offset, to: startDay) ?? startDay
            let k = dayKey(for: d, calendar: calendar)
            recentSevenDays.append(
                DailyProductionSummary(
                    dayKey: k,
                    date: d,
                    artReadyCount: max(0, artByDay[k] ?? 0),
                    speechBubblesCount: max(0, bubblesByDay[k] ?? 0)
                )
            )
        }

        let remainingArtTotal = missingArtPages + unfinishedArtPages
        let artCapacityDays = missingArtDays + unfinishedArtDays
        let artWholeDays = Int(ceil(artCapacityDays))
        let bubblesWholeDays = Int(ceil(speechBubblesDays))
        let coverWholeDays = Int(ceil(coverDays))
        let readyArtAvailableForBubbles = max(0, readyArtPages - chapterLetteredPagesTotal)

        let artSollToday: Int
        let artRequiredPerWorkday: Double
        let artDeadlineDate: Date?
        let bubblesSollToday: Int
        let bubblesRequiredPerWorkday: Double
        let idealBubblesStartDate: Date?
        let effectiveBubblesStartDate: Date?
        let workdaysUntilBubblesStart: Int?
        let mustStartBubblesNow: Bool
        let isEarlyBubblesStartForced: Bool
        let earlyStartReason: String?

        let bubblesEndTarget: Date
        if let finishDate {
            let prodWorkdays = max(0, (workdaysUntilFinish ?? 0) - coverWholeDays)
            if coverWholeDays > 0 {
                let coverStart = subtractWorkdaysInclusive(
                    endingOn: finishDate,
                    workdays: coverWholeDays,
                    workingWeekdays: rates.workingWeekdays,
                    calendar: calendar
                )
                bubblesEndTarget = previousWorkday(before: coverStart, workingWeekdays: rates.workingWeekdays, calendar: calendar)
            } else {
                bubblesEndTarget = finishDate
            }

            if totalRemainingLetteringPages > 0 {
                let idealStart = subtractWorkdaysInclusive(
                    endingOn: bubblesEndTarget,
                    workdays: max(1, bubblesWholeDays),
                    workingWeekdays: rates.workingWeekdays,
                    calendar: calendar
                )
                idealBubblesStartDate = idealStart
                let artWindowWorkdays = max(0, prodWorkdays - bubblesWholeDays)
                artDeadlineDate = previousWorkday(before: idealStart, workingWeekdays: rates.workingWeekdays, calendar: calendar)

                let artDaysBudget = max(1, artWindowWorkdays > 0 ? artWindowWorkdays : max(1, prodWorkdays))
                artRequiredPerWorkday = Double(remainingArtTotal) / Double(artDaysBudget)
                artSollToday = (remainingArtTotal + artIstToday) > 0
                    ? Int(ceil(Double(remainingArtTotal + artIstToday) / Double(artDaysBudget)))
                    : 0

                let artOverflowWorkdays = max(0, artWholeDays - artWindowWorkdays)
                if prodWorkdays <= bubblesWholeDays {
                    mustStartBubblesNow = true
                    isEarlyBubblesStartForced = false
                    effectiveBubblesStartDate = startDay
                    workdaysUntilBubblesStart = 0
                    let daysBudget = max(1, prodWorkdays)
                    bubblesRequiredPerWorkday = Double(totalRemainingLetteringPages) / Double(daysBudget)
                    bubblesSollToday = Int(ceil(Double(totalRemainingLetteringPages + bubblesIstToday) / Double(daysBudget)))
                    earlyStartReason = artWindowWorkdays == 0 && remainingArtTotal > 0
                        ? "Remaining time until Finish Date already matches the Speech Bubbles window (\(max(0, prodWorkdays))d). Speech Bubbles must run in parallel with missing Artwork starting today."
                        : nil
                } else if artOverflowWorkdays > 0 {
                    let rawShiftedStart = subtractWorkdaysInclusive(
                        endingOn: idealStart,
                        workdays: artOverflowWorkdays + 1,
                        workingWeekdays: rates.workingWeekdays,
                        calendar: calendar
                    )
                    let clampedStart = max(startDay, rawShiftedStart)
                    isEarlyBubblesStartForced = true
                    effectiveBubblesStartDate = clampedStart

                    let wdUntilStart = countWorkdays(
                        from: startDay,
                        to: clampedStart,
                        workingWeekdays: rates.workingWeekdays,
                        calendar: calendar
                    )
                    workdaysUntilBubblesStart = wdUntilStart

                    if clampedStart <= startDay {
                        mustStartBubblesNow = true
                        let daysBudget = max(1, prodWorkdays)
                        bubblesRequiredPerWorkday = Double(totalRemainingLetteringPages) / Double(daysBudget)
                        bubblesSollToday = Int(ceil(Double(totalRemainingLetteringPages + bubblesIstToday) / Double(daysBudget)))
                        earlyStartReason = "Artwork requires ~\(formatNumber(artCapacityDays)) workdays (\(artOverflowWorkdays)d longer than the Artwork window). Start Speech Bubbles in parallel today (\(bubblesSollToday) p/day) to meet your Finish Date."
                    } else {
                        mustStartBubblesNow = false
                        bubblesRequiredPerWorkday = rates.speechBubblesPagesPerDay
                        bubblesSollToday = 0
                        earlyStartReason = "Artwork takes \(artOverflowWorkdays) workday\(artOverflowWorkdays == 1 ? "" : "s") longer than planned serially — start Speech Bubbles early on \(OmniFormatters.shortMonthDay(clampedStart))."
                    }
                } else {
                    mustStartBubblesNow = false
                    isEarlyBubblesStartForced = false
                    effectiveBubblesStartDate = idealStart
                    workdaysUntilBubblesStart = countWorkdays(
                        from: startDay,
                        to: idealStart,
                        workingWeekdays: rates.workingWeekdays,
                        calendar: calendar
                    )
                    bubblesRequiredPerWorkday = rates.speechBubblesPagesPerDay
                    bubblesSollToday = 0
                    earlyStartReason = nil
                }
            } else {
                idealBubblesStartDate = nil
                effectiveBubblesStartDate = nil
                workdaysUntilBubblesStart = nil
                mustStartBubblesNow = false
                isEarlyBubblesStartForced = false
                earlyStartReason = nil
                bubblesRequiredPerWorkday = 0.0
                bubblesSollToday = 0

                artDeadlineDate = bubblesEndTarget
                let artBudget = max(1, prodWorkdays)
                artRequiredPerWorkday = Double(remainingArtTotal) / Double(artBudget)
                artSollToday = (remainingArtTotal + artIstToday) > 0
                    ? Int(ceil(Double(remainingArtTotal + artIstToday) / Double(artBudget)))
                    : 0
            }
        } else {
            // No target date set yet — derive baseline from configured daily rates
            bubblesEndTarget = addWorkdaysInclusive(
                from: startDay,
                workdays: artWholeDays + bubblesWholeDays,
                plannedOffDays: rates.plannedOffDays,
                workingWeekdays: rates.workingWeekdays,
                calendar: calendar
            )
            let missingRate = rates.missingArtPagesPerDay
            artRequiredPerWorkday = remainingArtTotal > 0 ? missingRate : 0
            artSollToday = remainingArtTotal > 0 ? min(remainingArtTotal + artIstToday, Int(ceil(missingRate))) : 0
            artDeadlineDate = remainingArtTotal > 0
                ? addWorkdaysInclusive(from: startDay, workdays: max(1, artWholeDays), workingWeekdays: rates.workingWeekdays, calendar: calendar)
                : startDay
            if totalRemainingLetteringPages > 0 {
                let idealNoDateStart = remainingArtTotal == 0
                    ? startDay
                    : addWorkdaysInclusive(from: startDay, workdays: artWholeDays + 1, workingWeekdays: rates.workingWeekdays, calendar: calendar)
                idealBubblesStartDate = idealNoDateStart
                effectiveBubblesStartDate = idealNoDateStart
                workdaysUntilBubblesStart = remainingArtTotal == 0 ? 0 : artWholeDays
                mustStartBubblesNow = remainingArtTotal == 0
                isEarlyBubblesStartForced = false
                earlyStartReason = nil
                bubblesRequiredPerWorkday = rates.speechBubblesPagesPerDay
                bubblesSollToday = remainingArtTotal == 0
                    ? min(totalRemainingLetteringPages + bubblesIstToday, Int(ceil(rates.speechBubblesPagesPerDay)))
                    : 0
            } else {
                idealBubblesStartDate = nil
                effectiveBubblesStartDate = nil
                workdaysUntilBubblesStart = nil
                mustStartBubblesNow = false
                isEarlyBubblesStartForced = false
                earlyStartReason = nil
                bubblesRequiredPerWorkday = 0.0
                bubblesSollToday = 0
            }
        }

        let artRemainingToday = max(0, artSollToday - artIstToday)
        let bubblesRemainingToday = max(0, bubblesSollToday - bubblesIstToday)
        let bubblesDoableToday = min(bubblesRemainingToday, readyArtAvailableForBubbles)
        let bubblesBlockedToday = max(0, bubblesRemainingToday - readyArtAvailableForBubbles)

        let daily = DailyWorkloadReport(
            artSollToday: artSollToday,
            artIstToday: artIstToday,
            artRemainingToday: artRemainingToday,
            artRequiredPerWorkday: artRequiredPerWorkday,
            artDeadlineDate: artDeadlineDate,
            bubblesSollToday: bubblesSollToday,
            bubblesIstToday: bubblesIstToday,
            bubblesRemainingToday: bubblesRemainingToday,
            bubblesRequiredPerWorkday: bubblesRequiredPerWorkday,
            readyArtAvailableForBubbles: readyArtAvailableForBubbles,
            bubblesDoableToday: bubblesDoableToday,
            bubblesBlockedToday: bubblesBlockedToday,
            idealBubblesStartDate: idealBubblesStartDate,
            effectiveBubblesStartDate: effectiveBubblesStartDate,
            workdaysUntilBubblesStart: workdaysUntilBubblesStart,
            mustStartBubblesNow: mustStartBubblesNow,
            isEarlyBubblesStartForced: isEarlyBubblesStartForced,
            earlyStartReason: earlyStartReason,
            recentSevenDays: recentSevenDays
        )

        // Build Graphical Gantt Tracks
        var tracks: [ScheduleGanttTrack] = []
        let artEnd = remainingArtTotal == 0
            ? startDay
            : addWorkdaysInclusive(
                from: startDay,
                workdays: max(1, artWholeDays),
                plannedOffDays: rates.plannedOffDays,
                workingWeekdays: rates.workingWeekdays,
                calendar: calendar
            )
        let artIsLate = artDeadlineDate.map { artEnd > $0 } ?? false
        tracks.append(
            ScheduleGanttTrack(
                id: "track.artwork",
                title: "Artwork (Missing & Unfinished)",
                subtitle: remainingArtTotal == 0 ? "Complete ✓" : "\(remainingArtTotal)p · ~\(artWholeDays)d",
                startDate: startDay,
                endDate: artEnd,
                isLate: artIsLate,
                isParallelOverlap: false,
                tone: .artwork
            )
        )

        let bubblesStart = effectiveBubblesStartDate ?? artEnd
        let bubblesDurationDays = totalRemainingLetteringPages == 0 ? 0 : max(1, bubblesWholeDays)
        let bubblesEnd = totalRemainingLetteringPages == 0
            ? bubblesStart
            : addWorkdaysInclusive(
                from: bubblesStart,
                workdays: bubblesDurationDays,
                workingWeekdays: rates.workingWeekdays,
                calendar: calendar
            )
        let bubblesIsLate = finishDate != nil && bubblesEnd > bubblesEndTarget
        tracks.append(
            ScheduleGanttTrack(
                id: "track.bubbles",
                title: "Speech Bubbles & Layout",
                subtitle: totalRemainingLetteringPages == 0
                    ? "Complete ✓"
                    : "\(totalRemainingLetteringPages)p · ~\(bubblesDurationDays)d\(isEarlyBubblesStartForced ? " (Parallel!)" : "")",
                startDate: bubblesStart,
                endDate: bubblesEnd,
                isLate: bubblesIsLate,
                isParallelOverlap: isEarlyBubblesStartForced,
                tone: .speechBubbles
            )
        )

        if coverWholeDays > 0 {
            let coverStart = max(bubblesEnd, startDay)
            let coverEnd = addWorkdaysInclusive(
                from: coverStart,
                workdays: coverWholeDays,
                workingWeekdays: rates.workingWeekdays,
                calendar: calendar
            )
            tracks.append(
                ScheduleGanttTrack(
                    id: "track.cover",
                    title: "Cover & Proofreading",
                    subtitle: "\(coverWholeDays)d fixed",
                    startDate: coverStart,
                    endDate: coverEnd,
                    isLate: finishDate.map { coverEnd > $0 } ?? false,
                    isParallelOverlap: false,
                    tone: .cover
                )
            )
        }

        if let finishDate, let uploadDate {
            tracks.append(
                ScheduleGanttTrack(
                    id: "track.pre_upload",
                    title: "Finish → Upload Buffer",
                    subtitle: "\(rates.finishBeforeUploadCalendarDays)d",
                    startDate: finishDate,
                    endDate: uploadDate,
                    isLate: false,
                    isParallelOverlap: false,
                    tone: .preUpload
                )
            )
        }

        if let uploadDate, let plannedPublishDate {
            tracks.append(
                ScheduleGanttTrack(
                    id: "track.upload_lead",
                    title: "Upload → Publishing",
                    subtitle: "\(rates.uploadLeadCalendarDays)d",
                    startDate: uploadDate,
                    endDate: plannedPublishDate,
                    isLate: false,
                    isParallelOverlap: false,
                    tone: .uploadLead
                )
            )
        }

        let maxTrackEnd = tracks.map(\.endDate).max() ?? startDay
        let spanEnd = max(plannedPublishDate ?? maxTrackEnd, maxTrackEnd)

        return (daily, tracks, max(startDay, spanEnd))
    }

    private static func buildPaceAdvice(
        status: PublishRunwayStatus,
        stages: [PublishPlannerStageEstimate],
        effectiveTargetPages: Int,
        missingArtPages: Int,
        unfinishedArtPages: Int,
        remainingLetteringPages: Int,
        rawWorkdaysNeeded: Double,
        totalWorkdaysNeeded: Double,
        availableWorkdays: Int?,
        bufferWorkdays: Double?,
        coverDays: Double,
        contingencyMultiplier: Double,
        plannedPublishDate: Date?,
        finishDate: Date?,
        projectedFinishDate: Date,
        startDay: Date,
        rates: EffectivePlannerRates,
        calendar: Calendar
    ) -> PublishPaceAdvice {
        let nonContingency = stages.filter { $0.id != .contingency }
        let bottleneck = nonContingency.max(by: { $0.workdays < $1.workdays })
        let bottleneckTitle = (bottleneck?.workdays ?? 0) > 0 ? (bottleneck?.title ?? "Production") : "Complete"
        let bottleneckDays = bottleneck?.workdays ?? 0

        var options: [String] = []
        var recommendedPublish: Date? = nil
        let pageWorkdays = max(0.0, rawWorkdaysNeeded - coverDays)

        switch status {
        case .complete:
            return PublishPaceAdvice(
                bottleneckStageTitle: "All Stages Complete",
                bottleneckWorkdays: 0,
                headline: "All planned Artwork, Speech Bubbles & Pre-Flight stages are complete.",
                options: ["Run final PDF/X-1a Merge in Pre-Flight & Merge before Upload Date."],
                recommendedPublishDate: nil
            )

        case .noDateSet:
            let calDays = max(1, (calendar.dateComponents([.day], from: startDay, to: projectedFinishDate).day ?? 0) + 1)
            return PublishPaceAdvice(
                bottleneckStageTitle: bottleneckTitle,
                bottleneckWorkdays: bottleneckDays,
                headline: "Set a Publishing Date above to derive your Upload Date, Finish Date & daily targets.",
                options: [
                    "At current capacity (\(rates.workingWeekdays.count) workdays/wk), projected Finish Date is ~\(calDays) calendar days from today.",
                    "Largest remaining stage: \(bottleneckTitle) (\(formatNumber(bottleneckDays)) workdays)."
                ],
                recommendedPublishDate: nil
            )

        case .behind:
            let avail = Double(availableWorkdays ?? 0)
            let deficit = abs(bufferWorkdays ?? 0)
            let availPageBudgetRaw = (avail / max(1.0, contingencyMultiplier)) - coverDays
            if availPageBudgetRaw > 0.5 && pageWorkdays > 0 {
                let speedFactor = pageWorkdays / availPageBudgetRaw
                let reqMissing = rates.missingArtPagesPerDay * speedFactor
                let reqBubbles = rates.speechBubblesPagesPerDay * speedFactor
                var paceParts: [String] = []
                if missingArtPages > 0 {
                    paceParts.append("\(formatNumber(reqMissing)) Artwork p/day")
                }
                if remainingLetteringPages > 0 {
                    paceParts.append("\(formatNumber(reqBubbles)) Bubbles p/day")
                }
                if !paceParts.isEmpty {
                    options.append("Increase output by \(String(format: "%.1fx", speedFactor)): \(paceParts.joined(separator: " + ")) until Finish Date.")
                }
            } else {
                options.append("Remaining production (\(formatNumber(rawWorkdaysNeeded))d) exceeds remaining workdays before Finish Date.")
            }

            if rates.workingWeekdays.count < 7, let finishDate {
                var expandedDays = rates.workingWeekdays
                if !expandedDays.contains(7) {
                    expandedDays.insert(7)
                } else if !expandedDays.contains(1) {
                    expandedDays.insert(1)
                }
                let extraAvail = countWorkdaysInclusive(
                    from: startDay,
                    to: finishDate,
                    workingWeekdays: expandedDays,
                    plannedOffDays: rates.plannedOffDays,
                    calendar: calendar
                )
                let gained = extraAvail - (availableWorkdays ?? 0)
                if gained > 0 {
                    options.append("Adding 1 extra working day/week frees up +\(gained) workday\(gained == 1 ? "" : "s") before Finish Date.")
                }
            }

            let totalLeadDays = rates.uploadLeadCalendarDays + rates.finishBeforeUploadCalendarDays
            let suggestedPublish = calendar.date(byAdding: .day, value: totalLeadDays, to: projectedFinishDate) ?? projectedFinishDate
            recommendedPublish = suggestedPublish
            let shiftCal = max(1, calendar.dateComponents([.day], from: plannedPublishDate ?? startDay, to: suggestedPublish).day ?? 1)
            let dateStr = OmniFormatters.mediumDate(suggestedPublish)
            options.append("Or shift Publishing Date by +\(shiftCal) calendar days to \(dateStr).")

            return PublishPaceAdvice(
                bottleneckStageTitle: bottleneckTitle,
                bottleneckWorkdays: bottleneckDays,
                headline: "Behind Finish Date by \(formatNumber(deficit)) workdays. Biggest bottleneck: \(bottleneckTitle) (\(formatNumber(bottleneckDays))d).",
                options: options,
                recommendedPublishDate: recommendedPublish
            )

        case .tight:
            let buf = bufferWorkdays ?? 0
            options.append("Stay on pace until Finish Date (\(formatNumber(buf))d spare vs. \(formatNumber(rates.onTrackBufferDays))d safety target).")
            options.append("Primary focus: \(bottleneckTitle) (\(formatNumber(bottleneckDays)) workdays remaining).")
            return PublishPaceAdvice(
                bottleneckStageTitle: bottleneckTitle,
                bottleneckWorkdays: bottleneckDays,
                headline: "Tight runway before Finish Date (\(formatNumber(buf)) workdays spare).",
                options: options,
                recommendedPublishDate: nil
            )

        case .onTrack:
            let buf = bufferWorkdays ?? 0
            options.append("+\(formatNumber(buf)) spare workdays before Finish Date (plus \(rates.finishBeforeUploadCalendarDays + rates.uploadLeadCalendarDays)d Upload/Launch buffer).")
            options.append("Largest remaining stage: \(bottleneckTitle) (\(formatNumber(bottleneckDays)) workdays).")
            return PublishPaceAdvice(
                bottleneckStageTitle: bottleneckTitle,
                bottleneckWorkdays: bottleneckDays,
                headline: "On track: +\(formatNumber(buf)) workdays buffer before Finish Date.",
                options: options,
                recommendedPublishDate: nil
            )
        }
    }
}

// MARK: - Cover & Print Spec Engine

public struct PrintSpecEngine: Sendable {
    public static let mmPerInch: Double = 25.4
    public static let targetDPI: Double = 300.0

    public static func mmToInches(_ mm: Double) -> Double {
        mm / mmPerInch
    }

    public static func inchesToMm(_ inches: Double) -> Double {
        inches * mmPerInch
    }

    public static func mmToPixels(_ mm: Double, dpi: Double = targetDPI) -> Int {
        max(0, Int((mm / mmPerInch * dpi).rounded()))
    }

    public static func formatDimension(_ mm: Double, unit: PrintMeasurementUnit) -> String {
        switch unit {
        case .millimeters:
            return String(format: "%.2f mm", mm)
        case .inches:
            return String(format: "%.3f\"", mmToInches(mm))
        }
    }

    public static func buildReport(
        plan: ProjectPublishPlan,
        preFlight: PreFlightReport,
        effectiveTargetPages: Int
    ) -> PrintSpecReport {
        let bookPages: Int
        if plan.pageCountSource == .mergedPdfPages && preFlight.totalPdfPages > 0 {
            bookPages = preFlight.totalPdfPages
        } else {
            bookPages = max(0, effectiveTargetPages)
        }

        let trimW = max(40.0, plan.trimWidthMm)
        let trimH = max(40.0, plan.trimHeightMm)
        let bleed = max(0.0, plan.bleedMm)
        let safeMargin = max(0.0, plan.safeMarginMm)
        let caliper = max(0.01, plan.paperCaliperMmPerPage)
        let coverThick = max(0.0, plan.coverThicknessMm)

        let spineMm = (Double(bookPages) * caliper) + coverThick
        let fullWrapW = (trimW * 2.0) + spineMm + (bleed * 2.0)
        let fullWrapH = trimH + (bleed * 2.0)
        let singleBleedW = trimW + bleed // Spine edge has 0 outer bleed; top/bottom/outer edge have bleed
        let singleBleedH = trimH + (bleed * 2.0)

        let fullWrapPx = PixelDimensions(width: mmToPixels(fullWrapW), height: mmToPixels(fullWrapH))
        let singleBleedPx = PixelDimensions(width: mmToPixels(singleBleedW), height: mmToPixels(singleBleedH))
        let spinePx = mmToPixels(spineMm)

        let fullWrapInspection = inspectCoverFile(
            slot: .fullWrap,
            path: plan.fullWrapCoverPath,
            expectedWidthMm: fullWrapW,
            expectedHeightMm: fullWrapH
        )
        let frontInspection = inspectCoverFile(
            slot: .front,
            path: plan.frontCoverPath,
            expectedWidthMm: singleBleedW,
            expectedHeightMm: singleBleedH
        )
        let backInspection = inspectCoverFile(
            slot: .back,
            path: plan.backCoverPath,
            expectedWidthMm: singleBleedW,
            expectedHeightMm: singleBleedH
        )

        let isbnRes = validateISBN13(plan.isbn13)

        let copySummary = """
        Full-Wrap Cover (\(bookPages) pages)
        Trim: \(String(format: "%.2f × %.2f mm", trimW, trimH)) (\(String(format: "%.3f × %.3f in", mmToInches(trimW), mmToInches(trimH))))
        Bleed: \(String(format: "%.2f mm", bleed)) (\(String(format: "%.3f in", mmToInches(bleed))))
        Spine Width: \(String(format: "%.2f mm", spineMm)) (\(String(format: "%.3f in", mmToInches(spineMm)))) · \(spinePx) px @ 300 DPI
        Full Wrap w/ Bleed: \(String(format: "%.2f × %.2f mm", fullWrapW, fullWrapH)) · \(String(format: "%.3f × %.3f in", mmToInches(fullWrapW), mmToInches(fullWrapH))) · \(fullWrapPx.width) × \(fullWrapPx.height) px @ 300 DPI
        """

        let coverReady: Bool
        if fullWrapInspection.status == .valid || fullWrapInspection.status == .linkedSource {
            coverReady = true
        } else {
            let frontOK = (frontInspection.status == .valid || frontInspection.status == .linkedSource)
            let backOK = (backInspection.status == .valid || backInspection.status == .linkedSource)
            coverReady = frontOK && backOK
        }

        return PrintSpecReport(
            bookPageCount: bookPages,
            spineWidthMm: spineMm,
            fullWrapWidthMm: fullWrapW,
            fullWrapHeightMm: fullWrapH,
            singleCoverBleedWidthMm: singleBleedW,
            singleCoverBleedHeightMm: singleBleedH,
            trimWidthMm: trimW,
            trimHeightMm: trimH,
            bleedMm: bleed,
            safeMarginMm: safeMargin,
            fullWrapPx300: fullWrapPx,
            singleBleedPx300: singleBleedPx,
            spinePx300: spinePx,
            frontInspection: frontInspection,
            backInspection: backInspection,
            fullWrapInspection: fullWrapInspection,
            isbnValidation: isbnRes,
            affinityCopySummary: copySummary,
            isCoverReady: coverReady
        )
    }

    public static func inspectCoverFile(
        slot: CoverSlotKind,
        path rawPath: String?,
        expectedWidthMm: Double,
        expectedHeightMm: Double
    ) -> CoverAssetInspection {
        let clean = rawPath?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !clean.isEmpty else {
            return CoverAssetInspection(
                slot: slot,
                path: nil,
                filename: nil,
                status: .missing,
                detail: "No file attached yet",
                pixelWidth: nil,
                pixelHeight: nil,
                effectiveDPI: nil,
                pdfWidthMm: nil,
                pdfHeightMm: nil,
                fileSizeText: "—"
            )
        }

        let url = URL(fileURLWithPath: clean)
        let filename = url.lastPathComponent
        let fm = FileManager.default
        guard fm.fileExists(atPath: clean) else {
            return CoverAssetInspection(
                slot: slot,
                path: clean,
                filename: filename,
                status: .fileNotFound,
                detail: "Missing on disk at linked path",
                pixelWidth: nil,
                pixelHeight: nil,
                effectiveDPI: nil,
                pdfWidthMm: nil,
                pdfHeightMm: nil,
                fileSizeText: "—"
            )
        }

        let fileSize = ((try? fm.attributesOfItem(atPath: clean))?[.size] as? NSNumber)?.int64Value ?? 0
        let sizeText = fileSize > 0 ? ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file) : "—"
        let ext = url.pathExtension.lowercased()

        if ["afpub", "afdesign", "afphoto"].contains(ext) {
            return CoverAssetInspection(
                slot: slot,
                path: clean,
                filename: filename,
                status: .linkedSource,
                detail: "Affinity source linked (\(sizeText)) — export PDF or 300 DPI PNG for dimension verification",
                pixelWidth: nil,
                pixelHeight: nil,
                effectiveDPI: nil,
                pdfWidthMm: nil,
                pdfHeightMm: nil,
                fileSizeText: sizeText
            )
        }

        if ext == "pdf" {
            guard let pdfDoc = PDFDocument(url: url),
                  let firstPage = pdfDoc.page(at: 0) else {
                return CoverAssetInspection(
                    slot: slot,
                    path: clean,
                    filename: filename,
                    status: .failed,
                    detail: "Unreadable PDF cover document",
                    pixelWidth: nil,
                    pixelHeight: nil,
                    effectiveDPI: nil,
                    pdfWidthMm: nil,
                    pdfHeightMm: nil,
                    fileSizeText: sizeText
                )
            }
            let box = firstPage.bounds(for: .mediaBox)
            let actualWMm = (Double(box.width) / 72.0) * mmPerInch
            let actualHMm = (Double(box.height) / 72.0) * mmPerInch
            let deltaW = abs(actualWMm - expectedWidthMm)
            let deltaH = abs(actualHMm - expectedHeightMm)
            let matches = deltaW <= 2.5 && deltaH <= 2.5

            return CoverAssetInspection(
                slot: slot,
                path: clean,
                filename: filename,
                status: matches ? .valid : .warning,
                detail: matches
                    ? String(format: "PDF %.1f × %.1f mm matches specs ✓", actualWMm, actualHMm)
                    : String(format: "PDF %.1f × %.1f mm (expected %.1f × %.1f mm)", actualWMm, actualHMm, expectedWidthMm, expectedHeightMm),
                pixelWidth: nil,
                pixelHeight: nil,
                effectiveDPI: nil,
                pdfWidthMm: actualWMm,
                pdfHeightMm: actualHMm,
                fileSizeText: sizeText
            )
        }

        // Raster image inspection (PNG / JPG / TIFF / WebP)
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let pxW = props[kCGImagePropertyPixelWidth] as? Int,
              let pxH = props[kCGImagePropertyPixelHeight] as? Int,
              pxW > 0, pxH > 0 else {
            return CoverAssetInspection(
                slot: slot,
                path: clean,
                filename: filename,
                status: .failed,
                detail: "Unreadable image dimensions",
                pixelWidth: nil,
                pixelHeight: nil,
                effectiveDPI: nil,
                pdfWidthMm: nil,
                pdfHeightMm: nil,
                fileSizeText: sizeText
            )
        }

        let expectedWIn = max(0.5, mmToInches(expectedWidthMm))
        let expectedHIn = max(0.5, mmToInches(expectedHeightMm))
        let dpiW = Double(pxW) / expectedWIn
        let dpiH = Double(pxH) / expectedHIn
        let effectiveDPI = min(dpiW, dpiH)

        let actualAspect = Double(pxW) / Double(pxH)
        let expectedAspect = expectedWidthMm / max(1.0, expectedHeightMm)
        let aspectDiffRatio = abs(actualAspect - expectedAspect) / max(0.001, expectedAspect)
        let aspectOK = aspectDiffRatio <= 0.04

        let status: CoverAssetVerificationStatus
        let detail: String
        if effectiveDPI >= 295.0 && aspectOK {
            status = .valid
            detail = "\(pxW) × \(pxH) px · \(Int(effectiveDPI.rounded())) DPI @ target size ✓"
        } else if effectiveDPI >= 200.0 {
            status = .warning
            if !aspectOK {
                detail = "\(pxW) × \(pxH) px · \(Int(effectiveDPI.rounded())) DPI (aspect ratio differs by \(Int((aspectDiffRatio * 100).rounded()))%)"
            } else {
                detail = "\(pxW) × \(pxH) px · \(Int(effectiveDPI.rounded())) DPI (below 300 DPI print target)"
            }
        } else {
            status = .failed
            detail = "\(pxW) × \(pxH) px · \(Int(effectiveDPI.rounded())) DPI (too low for print; need \(mmToPixels(expectedWidthMm)) × \(mmToPixels(expectedHeightMm)) px)"
        }

        return CoverAssetInspection(
            slot: slot,
            path: clean,
            filename: filename,
            status: status,
            detail: detail,
            pixelWidth: pxW,
            pixelHeight: pxH,
            effectiveDPI: effectiveDPI,
            pdfWidthMm: nil,
            pdfHeightMm: nil,
            fileSizeText: sizeText
        )
    }

    public static func validateISBN13(_ raw: String) -> ISBNValidationResult {
        let stripped = raw
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: " ", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !stripped.isEmpty else { return .empty }
        guard stripped.count == 13 else {
            return .invalid(reason: "ISBN-13 must have 13 digits (currently \(stripped.count))")
        }
        let digits = stripped.compactMap { Int(String($0)) }
        guard digits.count == 13 else {
            return .invalid(reason: "ISBN-13 must contain digits 0–9 only")
        }
        let prefix3 = stripped.prefix(3)
        guard prefix3 == "978" || prefix3 == "979" else {
            return .invalid(reason: "ISBN-13 must start with 978 or 979")
        }

        var sum = 0
        for idx in 0..<12 {
            let weight = (idx % 2 == 0) ? 1 : 3
            sum += digits[idx] * weight
        }
        let checkDigit = (10 - (sum % 10)) % 10
        guard checkDigit == digits[12] else {
            return .invalid(reason: "Invalid ISBN-13 check digit (expected \(checkDigit), got \(digits[12]))")
        }

        let formatted = "\(stripped.prefix(3))-\(stripped.dropFirst(3).prefix(1))-\(stripped.dropFirst(4).prefix(4))-\(stripped.dropFirst(8).prefix(4))-\(stripped.suffix(1))"
        return .valid(formatted: formatted)
    }
}
