import SwiftUI
import AppKit

extension RightInspectorView {

    // MARK: - Live Finish Inspector

    @ViewBuilder
    var finishInspector: some View {
        let speechBubbleBlue = Color(red: 0.30, green: 0.68, blue: 1.0)

        if let page = vaultStore.selectedFinishPage {
            let asset = page.asset

            inspectorSection(title: "SELECTED STORY PAGE", icon: .photo) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        ComicPageThumbnailView(cacheKey: asset.id, fileURL: asset.fileURL, maxPixelSize: 240, cornerRadius: 7)
                            .frame(width: 52, height: 78)
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                        VStack(alignment: .leading, spacing: 3) {
                            Text(asset.filename)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)
                                .lineLimit(1)
                            Text("Page #\(page.globalPageNumber) · \(page.chapter.title)")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(OmniTheme.highlight)
                                .lineLimit(1)
                            Text("\(page.beat.title) · \(asset.width)×\(asset.height)")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(OmniTheme.textMuted)
                                .lineLimit(1)
                        }
                    }
                }
            }

            inspectorSection(title: "PAGE STATUS", icon: .checklist) {
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("ART")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)

                        HStack(spacing: 3) {
                            pageStatusButton(
                                title: "Open",
                                isActive: asset.workflowStage == nil,
                                tint: OmniTheme.textPrimary,
                                neutralActiveFill: true
                            ) {
                                vaultStore.setWorkflowStage(nil, forAssetIds: [asset.id])
                            }
                            pageStatusButton(
                                title: "Rework",
                                isActive: asset.workflowStage == .rework,
                                tint: OmniTheme.statusWarning
                            ) {
                                vaultStore.setWorkflowStage(.rework, forAssetIds: [asset.id])
                            }
                            pageStatusButton(
                                title: "Upscaling",
                                isActive: asset.workflowStage == .upscaling,
                                tint: OmniTheme.highlight
                            ) {
                                vaultStore.setWorkflowStage(.upscaling, forAssetIds: [asset.id])
                            }
                            pageStatusButton(
                                title: "Ready ✓",
                                isActive: asset.workflowStage == .ready,
                                tint: OmniTheme.statusSuccess
                            ) {
                                vaultStore.setWorkflowStage(.ready, forAssetIds: [asset.id])
                            }
                        }
                        .padding(3)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(OmniTheme.bgDeep.opacity(0.8)))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("SPEECH BUBBLES")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)

                        HStack(spacing: 3) {
                            pageStatusButton(
                                title: "Open",
                                isActive: !page.placement.isSpeechBubbleDone,
                                tint: OmniTheme.textPrimary,
                                neutralActiveFill: true
                            ) {
                                vaultStore.setPlacementSpeechBubbleDone(page.placement, done: false)
                            }
                            pageStatusButton(
                                title: "Done ✓",
                                isActive: page.placement.isSpeechBubbleDone,
                                tint: speechBubbleBlue
                            ) {
                                vaultStore.setPlacementSpeechBubbleDone(page.placement, done: true)
                            }
                        }
                        .padding(3)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(OmniTheme.bgDeep.opacity(0.8)))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                    }
                }
            }

            inspectorSection(title: "SPEECH BUBBLES & NOTES", icon: .scriptStudio) {
                placementNotesEditorContent(for: page.placement)
            }

            inspectorSection(title: "UTILITIES", icon: .folder) {
                VStack(spacing: 6) {
                    HStack(spacing: 6) {
                        actionChip(vaultStore.externalEditorButtonTitle) {
                            vaultStore.editAssetInAffinity(asset)
                        }
                        actionChip("Replace File…") {
                            vaultStore.openReplaceFilePicker(for: asset)
                        }
                    }
                    HStack(spacing: 6) {
                        actionChip("Show in Story") {
                            vaultStore.selectedChapterId = page.chapter.id
                            vaultStore.selectedBeatId = page.beat.id
                            vaultStore.selectedPlacementId = page.placement.id
                            navState.openSubTab("story.chapters", in: .story)
                        }
                        actionChip("Show in Vault") {
                            vaultStore.clearVaultFilters()
                            vaultStore.selectVaultAsset(asset)
                            navState.openSubTab("vault.assets", in: .vault)
                        }
                    }
                    HStack(spacing: 6) {
                        actionChip("Finder") {
                            vaultStore.revealInFinder(asset.fileURL)
                        }
                        actionChip("Sync Chapter") {
                            vaultStore.syncChapterToAffinity(page.chapter)
                        }
                    }
                    HStack(spacing: 6) {
                        actionChip("Copy Ch. Script") {
                            vaultStore.copyChapterScriptToClipboard(page.chapter)
                        }
                        actionChip("Export Ch. .txt") {
                            vaultStore.exportChapterScriptToTxt(page.chapter)
                        }
                    }
                }
            }
        } else {
            emptyInspectorState("Select any placed page in the Status Ledger to inspect metadata, update Art or Speech Bubble status, and edit page notes.")
        }
    }

    // MARK: - Live Publish Inspector

    var publishInspector: some View {
        let report = vaultStore.preFlightReport
        let planner = vaultStore.publishPlannerReport
        let missingCount = report.chaptersMissingPdf.count

        return VStack(spacing: 12) {
            publishRunwayInspectorCard(planner: planner)

            inspectorSection(title: "CHAPTER PDF PRE-FLIGHT", icon: .cover) {
                VStack(alignment: .leading, spacing: 8) {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        metricTile(label: "CHAPTER PDFs", value: "\(report.chaptersWithReadyPdfCount) / \(report.totalChapters)")
                        metricTile(label: "MISSING PDFs", value: "\(missingCount)")
                        metricTile(label: "PDF PAGES", value: "\(report.totalPdfPages)")
                        metricTile(label: "AFFINITY FILES", value: "\(report.chaptersWithAffinityCount) / \(report.totalChapters)")
                    }

                    if !report.chaptersMissingPdf.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("MISSING CHAPTER PDFs")
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.statusWarning)

                            ForEach(report.chaptersMissingPdf.prefix(5)) { ch in
                                HStack(spacing: 5) {
                                    Circle()
                                        .fill(OmniTheme.statusWarning)
                                        .frame(width: 5, height: 5)
                                    Text(String(format: "%02d · %@", ch.chapterIndex + 1, ch.chapter.title))
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundColor(OmniTheme.textPrimary)
                                        .lineLimit(1)
                                }
                            }
                            if report.chaptersMissingPdf.count > 5 {
                                Text("+\(report.chaptersMissingPdf.count - 5) more")
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundColor(OmniTheme.textMuted)
                            }
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.statusWarning.opacity(0.08)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.statusWarning.opacity(0.35), lineWidth: 0.8))
                    }
                }
            }

            inspectorSection(title: "FINAL PDF/X-1a MERGE", icon: .externalLink) {
                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("COLOR PROFILE")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)
                        Text(vaultStore.selectedPublishICCProfile.displayName)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(OmniTheme.textPrimary)
                            .lineLimit(2)
                    }

                    Button {
                        vaultStore.mergeFinalBookPDF()
                    } label: {
                        Text(vaultStore.isExportingPublish ? "Merging PDF/X-1a…" : "Merge Final PDF/X-1a…")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                    }
                    .buttonStyle(.plain)
                    .disabled(vaultStore.isExportingPublish || report.totalChapters == 0)
                    .opacity(vaultStore.isExportingPublish || report.totalChapters == 0 ? 0.5 : 1.0)
                    .pointingHandCursor()
                }
            }
        }
    }

    private func publishRunwayInspectorCard(planner: PublishPlannerReport) -> some View {
        let accent: Color = {
            switch planner.status {
            case .onTrack, .complete: return OmniTheme.statusSuccess
            case .tight: return OmniTheme.statusWarning
            case .behind: return OmniTheme.highlight
            case .noDateSet: return OmniTheme.textMuted
            }
        }()

        let finishStr = planner.finishDate.map { OmniFormatters.shortMonthDay($0) }
            ?? OmniFormatters.shortMonthDay(planner.projectedFinishDate)
        let untilFinishStr = planner.workdaysUntilFinish.map { "\($0)d" } ?? "—"
        let daily = planner.dailyWorkload
        let target = max(1, planner.effectiveTargetPages)
        let artRatio = planner.effectiveTargetPages == 0 ? 0.0 : Double(planner.readyArtPages) / Double(target)
        let bubblesRatio = planner.effectiveTargetPages == 0 ? 0.0 : Double(planner.totalLetteredPages) / Double(target)

        return inspectorSection(title: "PUBLICATION RUNWAY", icon: .timelineStudio) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Circle().fill(accent).frame(width: 6, height: 6)
                    Text(planner.status.badgeLabel)
                        .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                        .foregroundColor(accent)
                    Spacer()
                    if let buf = planner.bufferWorkdays {
                        Text("\(buf >= 0 ? "+" : "-")\(PublishPlannerEngine.formatNumber(abs(buf)))d")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(accent)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 6).fill(accent.opacity(0.14)))

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    metricTile(label: "TO FINISH", value: untilFinishStr)
                    metricTile(label: "FINISH DATE", value: finishStr)
                    metricTile(label: "ART TODAY", value: "\(daily.artIstToday) / \(daily.artSollToday)")
                    metricTile(
                        label: daily.bubblesBlockedToday > 0 ? "BUBBLES (BLOCKED \(daily.bubblesBlockedToday))" : "BUBBLES TODAY",
                        value: "\(daily.bubblesIstToday) / \(daily.bubblesSollToday)"
                    )
                }

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("Total (50/50)")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textPrimary)
                        Spacer()
                        Text("\(planner.totalProgressPercent)%")
                            .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                            .foregroundColor(OmniTheme.statusSuccess)
                    }
                    OmniProgressBar(progress: planner.totalProgressRatio, height: 5)
                        .padding(.bottom, 3)

                    HStack {
                        Text("Artwork")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)
                        Spacer()
                        Text("\(planner.readyArtPages)/\(planner.effectiveTargetPages)")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.statusSuccess)
                    }
                    OmniProgressBar(progress: artRatio, height: 5)

                    HStack {
                        Text("Bubbles")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)
                        Spacer()
                        Text("\(planner.totalLetteredPages)/\(planner.effectiveTargetPages)")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.statusSuccess)
                    }
                    OmniProgressBar(progress: bubblesRatio, height: 5)
                }

                if navState.activeSubTab.id != "publish.overview" {
                    Button("Open Planner Overview →") {
                        navState.openSubTab("publish.overview", in: .publish)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(OmniTheme.highlight)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.burgundy.opacity(0.4)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.highlight.opacity(0.35), lineWidth: 0.8))
                    .pointingHandCursor()
                }
            }
        }
    }

    private func pageStatusButton(
        title: String,
        isActive: Bool,
        tint: Color,
        neutralActiveFill: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: isActive ? .bold : .medium))
                .foregroundColor(
                    isActive
                        ? (neutralActiveFill ? OmniTheme.textPrimary : .white)
                        : OmniTheme.textSecondary
                )
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(
                            isActive
                                ? (neutralActiveFill ? OmniTheme.bgCard : tint.opacity(0.82))
                                : Color.clear
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(
                            isActive
                                ? (neutralActiveFill ? OmniTheme.borderSubtle : tint.opacity(0.6))
                                : Color.clear,
                            lineWidth: 0.8
                        )
                )
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }
}
