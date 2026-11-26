import Foundation
import CoreGraphics
import ImageIO
import PDFKit

// MARK: - Publication Planner Engine

public struct PublishPlannerEngine: Sendable {

    /// Counts working weekdays in `[startDay, endDay)` matching `workingWeekdays`,
    /// minus optional `plannedOffDays` (floored at 0).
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
            let wd = calendar.component(.weekday, from: day)
            if validDays.contains(wd) {
                count += 1
            }
        }
        return max(0, count - max(0, plannedOffDays))
    }

    /// Projects the calendar date on which `workdaysNeeded` (+ `plannedOffDays`) working days finish,
    /// counting starting from `startDay` (so `workdaysNeeded <= availableWorkdays` yields a date strictly before `plannedPublishDate`).
    public static func projectedFinishDate(
        from startDay: Date,
        workdaysNeeded: Double,
        plannedOffDays: Int = 0,
        workingWeekdays: Set<Int>,
        calendar: Calendar = .current
    ) -> Date {
        let validDays = PublishPlannerSettings.sanitizeWeekdays(workingWeekdays)
        let start = calendar.startOfDay(for: startDay)
        let wholeNeeded = Int(ceil(max(0.0, workdaysNeeded))) + max(0, plannedOffDays)
        guard wholeNeeded > 0 else { return start }

        var counted = 0
        var offset = 0
        let maxSearchDays = 36500 // 100-year safety guard
        while offset < maxSearchDays {
            if let candidate = calendar.date(byAdding: .day, value: offset, to: start) {
                let wd = calendar.component(.weekday, from: candidate)
                if validDays.contains(wd) {
                    counted += 1
                    if counted >= wholeNeeded {
                        return candidate
                    }
                }
            }
            offset += 1
        }
        return calendar.date(byAdding: .day, value: maxSearchDays, to: start) ?? start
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
            coverAndProofreadingDays: coverDays,
            printUploadBufferDays: bufferDays,
            contingencyPercent: contingencyPct,
            workingWeekdays: weekdays,
            onTrackBufferDays: PublishPlannerSettings.clampDays(settings.onTrackBufferDays),
            plannedOffDays: max(0, plan.plannedOffDays)
        )
    }

    public static func formatPagesPerDay(_ rate: Double) -> String {
        let rateText = formatNumber(rate)
        let daysPer15 = 15.0 / max(0.5, rate)
        if abs(rate - 15.0) < 0.05 {
            return "\(rateText)/day (1d / 15p)"
        }
        return "\(rateText)/day (\(formatNumber(daysPer15))d / 15p)"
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

        // Any target pages above chapter target sums still require speech bubbles / layout
        let extraUnassignedTargetPages = max(0, effectiveTargetPages - chapterSumPagesForLettering)
        let totalRemainingLetteringPages = chapterRemainingLetteringTotal + extraUnassignedTargetPages

        // 5 Stages + Contingency
        let missingArtDays = Double(missingArtPages) / rates.missingArtPagesPerDay
        let unfinishedArtDays = Double(unfinishedArtPages) / rates.unfinishedArtPagesPerDay
        let speechBubblesDays = Double(totalRemainingLetteringPages) / rates.speechBubblesPagesPerDay
        let coverDays = plan.isCoverAndProofreadingDone ? 0.0 : rates.coverAndProofreadingDays
        let bufferStageDays = plan.isPrintUploadBufferDone ? 0.0 : rates.printUploadBufferDays

        let rawWorkdaysNeeded = missingArtDays + unfinishedArtDays + speechBubblesDays + coverDays + bufferStageDays
        let contingencyDays = rawWorkdaysNeeded * (rates.contingencyPercent / 100.0)
        let totalWorkdaysNeeded = rawWorkdaysNeeded + contingencyDays

        let stages: [PublishPlannerStageEstimate] = [
            PublishPlannerStageEstimate(
                id: .missingArt,
                title: "1. Missing Art (Gen & Select)",
                subtitle: "\(missingArtPages) page\(missingArtPages == 1 ? "" : "s") still needed in Story (\(readyArtPages) ready placed / \(effectiveTargetPages) target)",
                unitSummary: "\(missingArtPages)p",
                workdays: missingArtDays,
                isComplete: missingArtPages == 0,
                isToggleable: false,
                rateSummary: "\(formatNumber(rates.missingArtPagesPerDay)) p/day"
            ),
            PublishPlannerStageEstimate(
                id: .unfinishedArt,
                title: "2. Unfinished Art (Rework & Upscale)",
                subtitle: "\(unfinishedArtPages) placed page\(unfinishedArtPages == 1 ? "" : "s") not marked Finished ✓ yet",
                unitSummary: "\(unfinishedArtPages)p",
                workdays: unfinishedArtDays,
                isComplete: unfinishedArtPages == 0,
                isToggleable: false,
                rateSummary: "\(formatNumber(rates.unfinishedArtPagesPerDay)) p/day"
            ),
            PublishPlannerStageEstimate(
                id: .speechBubbles,
                title: "3. Speech Bubbles & Affinity Layout",
                subtitle: "\(totalRemainingLetteringPages) page\(totalRemainingLetteringPages == 1 ? "" : "s") remaining to letter & lay out",
                unitSummary: "\(totalRemainingLetteringPages)p",
                workdays: speechBubblesDays,
                isComplete: totalRemainingLetteringPages == 0,
                isToggleable: false,
                rateSummary: formatPagesPerDay(rates.speechBubblesPagesPerDay)
            ),
            PublishPlannerStageEstimate(
                id: .coverProofreading,
                title: "4. Cover Design & Proofreading",
                subtitle: plan.isCoverAndProofreadingDone ? "Marked Done ✓ for this project" : "Fixed block before final print upload",
                unitSummary: plan.isCoverAndProofreadingDone ? "Done ✓" : "\(formatNumber(coverDays))d",
                workdays: coverDays,
                isComplete: plan.isCoverAndProofreadingDone || coverDays == 0,
                isToggleable: true,
                rateSummary: "Fixed"
            ),
            PublishPlannerStageEstimate(
                id: .printUploadBuffer,
                title: "5. Print Upload & Proof Buffer",
                subtitle: plan.isPrintUploadBufferDone ? "Marked Done ✓ for this project" : "Retailer review, physical proof & upload lead time",
                unitSummary: plan.isPrintUploadBufferDone ? "Done ✓" : "\(formatNumber(bufferStageDays))d",
                workdays: bufferStageDays,
                isComplete: plan.isPrintUploadBufferDone || bufferStageDays == 0,
                isToggleable: true,
                rateSummary: "Fixed"
            ),
            PublishPlannerStageEstimate(
                id: .contingency,
                title: "Contingency Padding",
                subtitle: "\(formatNumber(rates.contingencyPercent))% safety margin across remaining work",
                unitSummary: "+\(formatNumber(rates.contingencyPercent))%",
                workdays: contingencyDays,
                isComplete: rawWorkdaysNeeded == 0 || contingencyDays == 0,
                isToggleable: false,
                rateSummary: "Safety %"
            )
        ]

        // Milestones
        let startDay = calendar.startOfDay(for: now)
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

        let plannedDate = plan.plannedPublishDate.map { calendar.startOfDay(for: $0) }
        let calDaysLeft: Int?
        let availableWorkdays: Int?
        let bufferWorkdays: Double?
        let status: PublishRunwayStatus

        if let plannedDate {
            let diff = calendar.dateComponents([.day], from: startDay, to: plannedDate).day ?? 0
            calDaysLeft = diff
            let avail = countWorkdays(
                from: startDay,
                to: plannedDate,
                workingWeekdays: rates.workingWeekdays,
                plannedOffDays: rates.plannedOffDays,
                calendar: calendar
            )
            availableWorkdays = avail
            let buf = Double(avail) - totalWorkdaysNeeded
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
            calDaysLeft = nil
            availableWorkdays = nil
            bufferWorkdays = nil
            status = (totalWorkdaysNeeded <= 0.0001 && effectiveTargetPages > 0) ? .complete : .noDateSet
        }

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
            availableWorkdays: availableWorkdays,
            bufferWorkdays: bufferWorkdays,
            coverAndUploadDays: coverDays + bufferStageDays,
            contingencyMultiplier: contingencyMultiplier,
            plannedPublishDate: plannedDate,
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
            plannedPublishDate: plannedDate,
            calendarDaysLeft: calDaysLeft,
            availableWorkdays: availableWorkdays,
            bufferWorkdays: bufferWorkdays,
            projectedFinishDate: projectedFinish,
            status: status,
            stages: stages,
            chapterMilestones: milestones,
            readinessItems: readinessItems,
            paceAdvice: advice,
            effectiveRates: rates
        )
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
        coverAndUploadDays: Double,
        contingencyMultiplier: Double,
        plannedPublishDate: Date?,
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
        var recommendedDate: Date? = nil
        let pageWorkdays = max(0.0, rawWorkdaysNeeded - coverAndUploadDays)

        switch status {
        case .complete:
            return PublishPaceAdvice(
                bottleneckStageTitle: "All Stages Complete",
                bottleneckWorkdays: 0,
                headline: "All planned page art, lettering, and fixed pre-release buffers are complete.",
                options: ["Run final PDF/X-1a Merge in Pre-Flight & Merge when ready to upload."],
                recommendedPublishDate: nil
            )

        case .noDateSet:
            let calDays = max(1, (calendar.dateComponents([.day], from: startDay, to: projectedFinishDate).day ?? 0) + 1)
            return PublishPaceAdvice(
                bottleneckStageTitle: bottleneckTitle,
                bottleneckWorkdays: bottleneckDays,
                headline: "Set a Planned Publication Date above to compare your \(formatNumber(totalWorkdaysNeeded))d workload against a real deadline.",
                options: [
                    "At your current pace (\(rates.workingWeekdays.count) workdays/wk), projected completion is ~\(calDays) calendar days from today.",
                    "Biggest workload right now: \(bottleneckTitle) (\(formatNumber(bottleneckDays)) workdays)."
                ],
                recommendedPublishDate: nil
            )

        case .behind:
            let avail = Double(availableWorkdays ?? 0)
            let deficit = abs(bufferWorkdays ?? 0)
            let availPageBudgetRaw = (avail / max(1.0, contingencyMultiplier)) - coverAndUploadDays
            if availPageBudgetRaw > 0.5 && pageWorkdays > 0 {
                let speedFactor = pageWorkdays / availPageBudgetRaw
                let reqMissing = rates.missingArtPagesPerDay * speedFactor
                let reqBubbles = rates.speechBubblesPagesPerDay * speedFactor
                var paceParts: [String] = []
                if missingArtPages > 0 {
                    paceParts.append("\(formatNumber(reqMissing)) new art p/day")
                }
                if remainingLetteringPages > 0 {
                    paceParts.append("\(formatNumber(reqBubbles)) speech-bubble p/day")
                }
                if !paceParts.isEmpty {
                    options.append("Increase page pace by \(String(format: "%.1fx", speedFactor)): \(paceParts.joined(separator: " + ")).")
                }
            } else {
                options.append("Remaining fixed buffers (\(formatNumber(coverAndUploadDays))d) plus page work exceed remaining available workdays before launch.")
            }

            if rates.workingWeekdays.count < 7, let plannedPublishDate {
                var expandedDays = rates.workingWeekdays
                if !expandedDays.contains(7) {
                    expandedDays.insert(7)
                } else if !expandedDays.contains(1) {
                    expandedDays.insert(1)
                }
                let extraAvail = countWorkdays(
                    from: startDay,
                    to: plannedPublishDate,
                    workingWeekdays: expandedDays,
                    plannedOffDays: rates.plannedOffDays,
                    calendar: calendar
                )
                let gained = extraAvail - (availableWorkdays ?? 0)
                if gained > 0 {
                    options.append("Adding 1 extra working day/week frees up +\(gained) workday\(gained == 1 ? "" : "s") before launch.")
                }
            }

            // Recommend next calendar day after projectedFinishDate so availableWorkdays >= totalWorkdaysNeeded
            let suggestedLaunch = calendar.date(byAdding: .day, value: 1, to: projectedFinishDate) ?? projectedFinishDate
            recommendedDate = suggestedLaunch
            let shiftCal = max(1, calendar.dateComponents([.day], from: plannedPublishDate ?? startDay, to: suggestedLaunch).day ?? 1)
            let dateStr = DateFormatter.localizedString(from: suggestedLaunch, dateStyle: .medium, timeStyle: .none)
            options.append("Or move Planned Publication Date by +\(shiftCal) calendar days to \(dateStr).")

            return PublishPaceAdvice(
                bottleneckStageTitle: bottleneckTitle,
                bottleneckWorkdays: bottleneckDays,
                headline: "Behind schedule by \(formatNumber(deficit)) workdays. Biggest bottleneck: \(bottleneckTitle) (\(formatNumber(bottleneckDays))d).",
                options: options,
                recommendedPublishDate: recommendedDate
            )

        case .tight:
            let buf = bufferWorkdays ?? 0
            options.append("Keep up \(formatNumber(rates.missingArtPagesPerDay)) art p/day and \(formatNumber(rates.speechBubblesPagesPerDay)) speech-bubble p/day to preserve your \(formatNumber(buf))d safety margin.")
            options.append("Primary focus: \(bottleneckTitle) (\(formatNumber(bottleneckDays)) workdays remaining).")
            if effectiveTargetPages == 0 {
                options.append("Add story chapters or set a Target Page Count for chapter-accurate forecasts.")
            }
            return PublishPaceAdvice(
                bottleneckStageTitle: bottleneckTitle,
                bottleneckWorkdays: bottleneckDays,
                headline: "Tight runway with only \(formatNumber(buf)) workdays spare (target buffer: \(formatNumber(rates.onTrackBufferDays))d).",
                options: options,
                recommendedPublishDate: nil
            )

        case .onTrack:
            let buf = bufferWorkdays ?? 0
            options.append("Maintain \(formatNumber(rates.missingArtPagesPerDay)) art p/day & \(formatNumber(rates.speechBubblesPagesPerDay)) speech-bubble p/day to hit launch comfortably.")
            options.append("Largest remaining stage: \(bottleneckTitle) (\(formatNumber(bottleneckDays)) workdays).")
            return PublishPaceAdvice(
                bottleneckStageTitle: bottleneckTitle,
                bottleneckWorkdays: bottleneckDays,
                headline: "Healthy runway: +\(formatNumber(buf)) spare workdays above your \(formatNumber(totalWorkdaysNeeded))d remaining workload.",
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
