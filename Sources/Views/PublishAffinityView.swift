import SwiftUI
import AppKit
import UniformTypeIdentifiers

public struct PublishAffinityView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState

    public init(vaultStore: VaultStore, navState: NavigationState) {
        self.vaultStore = vaultStore
        self.navState = navState
    }

    public var body: some View {
        let report = vaultStore.preFlightReport

        Group {
            switch navState.activeSubTab.id {
            case "publish.cover":
                PublishCoverSpecsView(vaultStore: vaultStore, navState: navState)
            case "publish.preflight":
                preflightAndMergeTab(report: report)
            case "publish.manifest":
                manifestTab(report: report)
            default:
                PublishOverviewView(vaultStore: vaultStore, navState: navState)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
    }

    // MARK: - Pre-Flight & PDF/X-1a Merge (`publish.preflight`)

    private func preflightAndMergeTab(report: PreFlightReport) -> some View {
        VStack(spacing: 0) {
            readinessBanner(report: report)

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            if report.totalChapters == 0 {
                emptyPublishState
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if let errorMsg = vaultStore.publishMergeErrorMessage {
                            mergeErrorBanner(message: errorMsg)
                        }

                        telemetrySummaryRow(report: report)
                        mergeControlsCard(report: report)
                        chapterAttachmentsSection(report: report)
                    }
                    .padding(18)
                }
            }
        }
    }

    private func readinessBanner(report: PreFlightReport) -> some View {
        let pdfPct = Int((report.pdfCompletionRatio * 100.0).rounded())

        return HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(report.isPdfMergeReady ? OmniTheme.statusSuccess.opacity(0.22) : OmniTheme.statusWarning.opacity(0.2))
                    .frame(width: 38, height: 38)
                Image(systemName: report.isPdfMergeReady ? "checkmark.seal.fill" : "doc.text.fill")
                    .font(.system(size: 16))
                    .foregroundColor(report.isPdfMergeReady ? OmniTheme.statusSuccess : OmniTheme.statusWarning)
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(report.totalChapters == 0
                         ? "NO STORY CHAPTERS YET"
                         : (report.isPdfMergeReady
                            ? "PRE-FLIGHT COMPLETE — \(report.chaptersWithReadyPdfCount) / \(report.totalChapters) CHAPTER PDFs READY ✓ (\(report.totalPdfPages) PAGES)"
                            : "PRE-FLIGHT: \(report.chaptersWithReadyPdfCount) / \(report.totalChapters) CHAPTER PDFs READY (\(pdfPct)%)"))
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .tracking(1.0)
                        .foregroundColor(report.isPdfMergeReady ? OmniTheme.statusSuccess : OmniTheme.textPrimary)

                    if report.chaptersWithOutdatedPdfCount > 0 {
                        Text("\(report.chaptersWithOutdatedPdfCount) OUTDATED")
                            .font(.system(size: 9, weight: .heavy, design: .monospaced))
                            .foregroundColor(.black)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(OmniTheme.statusWarning))
                    }
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 4).fill(OmniTheme.bgDeep.opacity(0.75))
                        RoundedRectangle(cornerRadius: 4)
                            .fill(report.isPdfMergeReady ? OmniTheme.statusSuccess : OmniTheme.highlight)
                            .frame(width: max(0, geo.size.width * report.pdfCompletionRatio))
                    }
                }
                .frame(height: 5)
                .frame(maxWidth: 420)

                Text(report.isPdfMergeReady
                     ? "Every chapter has a valid PDF attached. Click 'Merge Final PDF/X-1a…' to combine them in exact Story order."
                     : "Link each chapter's finished Affinity file (.afpub/.afdesign/.afphoto) and exported PDF below. Merge unlocks when 100% of chapters have a PDF.")
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textSecondary)
            }

            Spacer()

            if report.unfinishedCount > 0 {
                Button("Unfinished Art (\(report.unfinishedCount)) →") {
                    vaultStore.finishFilterMode = .unfinished
                    vaultStore.finishFilterChapterId = nil
                    navState.openSubTab("finish.workbench", in: .finish)
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(OmniTheme.highlight)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.burgundy.opacity(0.45)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.highlight.opacity(0.4), lineWidth: 0.9))
                .pointingHandCursor()
            }
        }
        .padding(16)
    }

    private func mergeErrorBanner(message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.octagon.fill")
                .font(.system(size: 16))
                .foregroundColor(OmniTheme.highlight)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 3) {
                Text("PDF/X-1a PRE-FLIGHT BLOCKED")
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .tracking(1.1)
                    .foregroundColor(OmniTheme.highlight)

                Text(message)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(OmniTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()

            Button {
                vaultStore.publishMergeErrorMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(OmniTheme.textSecondary)
                    .padding(5)
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 11).fill(OmniTheme.burgundy.opacity(0.42)))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(OmniTheme.highlight.opacity(0.75), lineWidth: 1.1))
    }

    private func telemetrySummaryRow(report: PreFlightReport) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: 10)], spacing: 10) {
            manifestTile(
                label: "CHAPTER PDFs ✓",
                value: "\(report.chaptersWithReadyPdfCount) / \(report.totalChapters)",
                accent: report.isPdfMergeReady ? OmniTheme.statusSuccess : OmniTheme.highlight
            )
            manifestTile(
                label: "TOTAL PDF PAGES",
                value: "\(report.totalPdfPages)",
                accent: report.totalPdfPages > 0 ? OmniTheme.textPrimary : OmniTheme.textMuted
            )
            manifestTile(
                label: "AFFINITY LINKED",
                value: "\(report.chaptersWithAffinityCount) / \(report.totalChapters)",
                accent: report.chaptersWithAffinityCount == report.totalChapters && report.totalChapters > 0 ? OmniTheme.statusSuccess : OmniTheme.textPrimary
            )
            manifestTile(
                label: "ART FINISHED ✓",
                value: "\(report.finishedCount) / \(report.totalPlaced)",
                accent: report.isReadyToPublish ? OmniTheme.statusSuccess : OmniTheme.textSecondary
            )
        }
    }

    private func mergeControlsCard(report: PreFlightReport) -> some View {
        let profiles = vaultStore.availablePublishICCProfiles

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("PDF/X-1a MERGE & COLOR PROFILE")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.2)
                        .foregroundColor(OmniTheme.textSecondary)

                    Menu {
                        ForEach(profiles) { opt in
                            Button {
                                vaultStore.selectedPublishICCProfile = opt
                            } label: {
                                if vaultStore.selectedPublishICCProfile == opt {
                                    Label(opt.displayName, systemImage: "checkmark")
                                } else {
                                    Text(opt.displayName)
                                }
                            }
                        }
                        Divider()
                        Button("Choose Custom .icc / .icm Profile…") {
                            vaultStore.chooseCustomICCProfile()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(OmniTheme.highlight)
                            Text(vaultStore.selectedPublishICCProfile.displayName)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)
                                .lineLimit(1)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 9.5))
                                .foregroundColor(OmniTheme.textSecondary)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.7)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .pointingHandCursor()
                }

                Spacer()

                Toggle(isOn: $vaultStore.copyImportedChapterPDFs) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Copy imported PDFs into project folder")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(OmniTheme.textPrimary)
                        Text("Off = link only (images & Affinity files are never copied)")
                            .font(.system(size: 10))
                            .foregroundColor(OmniTheme.textMuted)
                    }
                }
                .toggleStyle(.switch)
                .tint(OmniTheme.highlight)

                Button {
                    vaultStore.mergeFinalBookPDF()
                } label: {
                    HStack(spacing: 7) {
                        if vaultStore.isExportingPublish {
                            ProgressView()
                                .controlSize(.small)
                                .tint(.white)
                        } else {
                            Image(systemName: "doc.on.doc.fill")
                                .font(.system(size: 12, weight: .bold))
                        }
                        Text(vaultStore.isExportingPublish ? "Merging PDF/X-1a…" : "Merge Final PDF/X-1a…")
                            .font(.system(size: 12.5, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.redGradient))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.highlight.opacity(0.65), lineWidth: 1.0))
                }
                .buttonStyle(.plain)
                .disabled(vaultStore.isExportingPublish || report.totalChapters == 0)
                .opacity(vaultStore.isExportingPublish || report.totalChapters == 0 ? 0.5 : 1.0)
                .pointingHandCursor()
            }

            if let merged = vaultStore.lastPublishMergeResult {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundColor(OmniTheme.statusSuccess)

                    Text("Merged \(merged.destinationURL.lastPathComponent) — \(merged.mergedChapterCount) chapters, \(merged.totalPageCount) pages, \(merged.fileSizeText) (\(merged.engineUsed))")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(OmniTheme.textPrimary)
                        .lineLimit(1)

                    Spacer()

                    Button("Open PDF") {
                        NSWorkspace.shared.open(merged.destinationURL)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(OmniTheme.statusSuccess)
                    .pointingHandCursor()

                    Button("Reveal") {
                        vaultStore.revealInFinder(merged.destinationURL)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(OmniTheme.textSecondary)
                    .pointingHandCursor()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.statusSuccess.opacity(0.12)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.statusSuccess.opacity(0.4), lineWidth: 0.8))
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 13).fill(OmniTheme.bgDeep.opacity(0.58)))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }

    private func chapterAttachmentsSection(report: PreFlightReport) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("CHAPTER AFFINITY PROJECTS & PDF PRE-FLIGHT")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textSecondary)

                Spacer()

                Text("Drag & drop .afpub / .afdesign / .afphoto or .pdf directly onto any chapter")
                    .font(.system(size: 10.5))
                    .foregroundColor(OmniTheme.textMuted)
            }

            ForEach(report.chapterSummaries) { summary in
                ChapterPublishRowView(summary: summary, vaultStore: vaultStore)
            }
        }
    }

    private var emptyPublishState: some View {
        VStack(spacing: 14) {
            Spacer()
            OmniIcon(.cover, size: 30, color: OmniTheme.highlight, hasGlow: true)
            Text("No Story Chapters Yet")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundColor(OmniTheme.textPrimary)
            Text("Create Chapters in Story first, finish your lettering in Affinity, and attach each chapter's Affinity file and exported PDF here.")
                .font(.system(size: 12.5))
                .foregroundColor(OmniTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 440)
            Button("Go to Story") {
                navState.openSubTab("story.chapters", in: .story)
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.redGradient))
            .pointingHandCursor()
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Manifest Telemetry (`publish.manifest`)

    private func manifestTab(report: PreFlightReport) -> some View {
        let totalChapters = vaultStore.storyChapters.count
        let totalBeats = vaultStore.storyBeats.count
        let targetPages = vaultStore.storyChapters.reduce(0) { $0 + $1.targetPages }
        let unusedVault = vaultStore.assets.filter { !$0.isInStory }.count
        let artPct = Int((report.completionRatio * 100.0).rounded())
        let pdfPct = Int((report.pdfCompletionRatio * 100.0).rounded())

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("VOLUME MANIFEST — \((vaultStore.selectedProject?.name ?? "").uppercased())")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1.4)
                    .foregroundColor(OmniTheme.textPrimary)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 12)], spacing: 12) {
                    manifestTile(label: "CHAPTER PDFs ✓", value: "\(report.chaptersWithReadyPdfCount)/\(totalChapters) (\(pdfPct)%)", accent: report.isPdfMergeReady ? OmniTheme.statusSuccess : OmniTheme.highlight)
                    manifestTile(label: "TOTAL PDF PAGES", value: "\(report.totalPdfPages)")
                    manifestTile(label: "AFFINITY FILES", value: "\(report.chaptersWithAffinityCount)/\(totalChapters)")
                    manifestTile(label: "CHAPTERS / BEATS", value: "\(totalChapters) / \(totalBeats)")
                    manifestTile(label: "PLACED IMAGES", value: "\(report.totalPlaced)")
                    manifestTile(label: "ART FINISHED ✓", value: "\(report.finishedCount) (\(artPct)%)", accent: report.isReadyToPublish ? OmniTheme.statusSuccess : OmniTheme.textPrimary)
                    manifestTile(label: "TARGET PAGES", value: "\(targetPages)")
                    manifestTile(label: "VAULT UNUSED", value: "\(unusedVault)")
                }

                if !report.chapterSummaries.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("CHAPTER BREAKDOWN (PDF PRE-FLIGHT & ART FINISHED ✓)")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(1.3)
                            .foregroundColor(OmniTheme.textSecondary)

                        ForEach(report.chapterSummaries) { summary in
                            let target = max(1, summary.chapter.targetPages)
                            let placedRatio = min(1.0, Double(summary.totalPlaced) / Double(target))
                            let finishedRatio = min(1.0, Double(summary.finishedCount) / Double(target))

                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 8) {
                                    Circle().fill(Color(hex: summary.chapter.colorHex)).frame(width: 8, height: 8)
                                    Text(String(format: "%02d · %@", summary.chapterIndex + 1, summary.chapter.title))
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundColor(OmniTheme.textPrimary)

                                    Spacer()

                                    Text(summary.isPdfReady ? "PDF ✓ \(summary.chapterPdfPageCount)p" : "NO PDF")
                                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                        .foregroundColor(summary.isPdfReady ? OmniTheme.statusSuccess : OmniTheme.statusWarning)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill((summary.isPdfReady ? OmniTheme.statusSuccess : OmniTheme.statusWarning).opacity(0.16)))

                                    Text("\(summary.finishedCount) ✓ / \(summary.totalPlaced) placed / \(summary.chapter.targetPages) target")
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .foregroundColor(summary.isChapterFinished ? OmniTheme.statusSuccess : OmniTheme.textSecondary)
                                }

                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        RoundedRectangle(cornerRadius: 4)
                                            .fill(OmniTheme.bgDeep.opacity(0.75))
                                        RoundedRectangle(cornerRadius: 4)
                                            .fill(Color(hex: summary.chapter.colorHex).opacity(0.45))
                                            .frame(width: max(0, geo.size.width * placedRatio))
                                        RoundedRectangle(cornerRadius: 4)
                                            .fill(OmniTheme.statusSuccess)
                                            .frame(width: max(0, geo.size.width * finishedRatio))
                                    }
                                }
                                .frame(height: 6)
                            }
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.bgDeep.opacity(0.5)))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(summary.isPdfReady ? OmniTheme.statusSuccess.opacity(0.4) : OmniTheme.borderSubtle, lineWidth: 0.9))
                        }
                    }
                }

                exportHistorySection
            }
            .padding(20)
        }
    }

    private var exportHistorySection: some View {
        let records = vaultStore.publishExportHistory

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("EXPORT HISTORY (FINAL PDF/X-1a)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textSecondary)
                Spacer()
                Text("\(records.count) RECORD\(records.count == 1 ? "" : "S")")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
            }

            if records.isEmpty {
                HStack(spacing: 10) {
                    OmniIcon(.file, size: 15, color: OmniTheme.textMuted)
                    Text("No final PDF/X-1a merges recorded yet for this project. Every completed merge in Pre-Flight & Merge is logged here automatically.")
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textSecondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.bgDeep.opacity(0.45)))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
            } else {
                VStack(spacing: 8) {
                    ForEach(records) { record in
                        HStack(spacing: 10) {
                            Image(systemName: record.isFilePresent ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                                .font(.system(size: 13))
                                .foregroundColor(record.isFilePresent ? OmniTheme.statusSuccess : OmniTheme.statusWarning)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(record.filename)
                                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(1)
                                Text("\(DateFormatter.localizedString(from: record.exportedDate, dateStyle: .medium, timeStyle: .short)) · \(record.mergedChapterCount) ch · \(record.totalPageCount)p · \(record.fileSizeText) · \(record.iccProfileName)")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(OmniTheme.textSecondary)
                                    .lineLimit(1)
                            }

                            Spacer()

                            if record.isFilePresent {
                                Button("Open") {
                                    NSWorkspace.shared.open(URL(fileURLWithPath: record.outputPath))
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundColor(OmniTheme.textPrimary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.75)))
                                .pointingHandCursor()

                                Button("Reveal") {
                                    vaultStore.revealInFinder(URL(fileURLWithPath: record.outputPath))
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundColor(OmniTheme.textPrimary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.75)))
                                .pointingHandCursor()
                            } else {
                                Text("Moved/Deleted")
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundColor(OmniTheme.statusWarning)
                            }

                            Button {
                                vaultStore.deletePublishExportRecord(record)
                            } label: {
                                OmniIcon(.trash, size: 11, color: OmniTheme.textMuted)
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                        }
                        .padding(11)
                        .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.bgDeep.opacity(0.5)))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                    }
                }
            }
        }
    }

    private func manifestTile(label: String, value: String, accent: Color = OmniTheme.textPrimary) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundColor(accent)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(OmniTheme.bgDeep.opacity(0.54)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }
}

// MARK: - Per-Chapter Affinity & PDF Row Card

private struct ChapterPublishRowView: View {
    let summary: PreFlightChapterSummary
    @ObservedObject var vaultStore: VaultStore

    @State private var isDropTargeted: Bool = false

    private var borderColor: Color {
        if isDropTargeted { return OmniTheme.highlight }
        if summary.isChapterPdfOutdated || (summary.chapterPdfPath != nil && !summary.isPdfReady) {
            return OmniTheme.statusWarning.opacity(0.65)
        }
        if summary.isPdfReady {
            return OmniTheme.statusSuccess.opacity(0.45)
        }
        return OmniTheme.borderSubtle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            headerRow
            affinityAttachmentRow
            pdfAttachmentRow
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 11)
                .fill(isDropTargeted ? OmniTheme.burgundy.opacity(0.32) : OmniTheme.bgDeep.opacity(0.55))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11)
                .stroke(borderColor, lineWidth: isDropTargeted ? 1.8 : 0.95)
        )
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            loadDroppedFileURLs(from: providers) { urls in
                if !urls.isEmpty {
                    vaultStore.handleChapterPublishDrop(urls: urls, onto: summary.chapter)
                }
            }
            return true
        }
    }

    private var headerRow: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(Color(hex: summary.chapter.colorHex))
                .frame(width: 9, height: 9)

            Text(String(format: "%02d · %@", summary.chapterIndex + 1, summary.chapter.title))
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(OmniTheme.textPrimary)

            Text("\(summary.finishedCount)/\(summary.totalPlaced) Art ✓")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundColor(summary.isChapterFinished ? OmniTheme.statusSuccess : OmniTheme.textMuted)
                .padding(.horizontal, 7)
                .padding(.vertical, 2.5)
                .background(Capsule().fill(OmniTheme.bgCard.opacity(0.65)))

            Spacer()

            if summary.isChapterPdfOutdated {
                statusPill(label: "PDF OUTDATED", icon: "clock.badge.exclamationmark", color: OmniTheme.statusWarning)
            } else if summary.isPdfReady {
                statusPill(label: "PDF ✓ · \(summary.chapterPdfPageCount)p", icon: "checkmark.circle.fill", color: OmniTheme.statusSuccess)
            } else if summary.chapterPdfPath != nil {
                statusPill(label: "PDF MISSING", icon: "exclamationmark.triangle.fill", color: OmniTheme.statusWarning)
            } else {
                statusPill(label: "NO PDF", icon: "circle.dashed", color: OmniTheme.textMuted)
            }
        }
    }

    private var affinityAttachmentRow: some View {
        HStack(spacing: 10) {
            Text("AFFINITY")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
                .frame(width: 78, alignment: .leading)

            if let filename = summary.affinityFilename {
                Image(systemName: summary.isAffinityFilePresent ? "doc.richtext.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 11))
                    .foregroundColor(summary.isAffinityFilePresent ? OmniTheme.highlight : OmniTheme.statusWarning)

                Text(filename)
                    .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                    .foregroundColor(summary.isAffinityFilePresent ? OmniTheme.textPrimary : OmniTheme.statusWarning)
                    .lineLimit(1)

                if !summary.isAffinityFilePresent {
                    Text("(missing on disk)")
                        .font(.system(size: 10))
                        .foregroundColor(OmniTheme.statusWarning)
                }

                Spacer()

                if summary.isAffinityFilePresent {
                    symbolActionButton(
                        systemImage: "paintbrush.pointed.fill",
                        tint: .white,
                        fill: OmniTheme.burgundy.opacity(0.9),
                        border: OmniTheme.highlight.opacity(0.45),
                        helpTitle: "Open Affinity Project",
                        helpDetail: "Opens the linked Affinity document in your editor."
                    ) {
                        vaultStore.openChapterAffinityFile(summary.chapter)
                    }

                    symbolActionButton(
                        systemImage: "folder",
                        tint: OmniTheme.textPrimary,
                        fill: OmniTheme.bgCard.opacity(0.75),
                        border: OmniTheme.borderSubtle,
                        helpTitle: "Reveal Affinity File",
                        helpDetail: "Highlights this linked Affinity project in Finder."
                    ) {
                        if let path = summary.affinityFilePath {
                            vaultStore.revealInFinder(URL(fileURLWithPath: path))
                        }
                    }
                }

                symbolActionButton(
                    systemImage: "link",
                    tint: OmniTheme.textPrimary,
                    fill: OmniTheme.bgCard.opacity(0.75),
                    border: OmniTheme.borderSubtle,
                    helpTitle: "Change Affinity Link",
                    helpDetail: "Link a different .afpub, .afdesign, or .afphoto file to this chapter (never copied)."
                ) {
                    vaultStore.chooseAffinityFile(for: summary.chapter)
                }

                symbolActionButton(
                    systemImage: "xmark",
                    tint: OmniTheme.textSecondary,
                    fill: OmniTheme.bgCard.opacity(0.65),
                    border: OmniTheme.borderSubtle,
                    helpTitle: "Unlink Affinity File",
                    helpDetail: "Removes the reference to this Affinity project without deleting it."
                ) {
                    vaultStore.unlinkAffinityFile(from: summary.chapter)
                }
            } else {
                Text("No Affinity file linked")
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textMuted)

                Spacer()

                Button {
                    vaultStore.chooseAffinityFile(for: summary.chapter)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "link.badge.plus")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text("Link Affinity File…")
                            .font(.system(size: 10.5, weight: .semibold))
                    }
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.75)))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.38)))
    }

    private var pdfAttachmentRow: some View {
        HStack(spacing: 10) {
            Text("CHAPTER PDF")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
                .frame(width: 78, alignment: .leading)

            if let filename = summary.chapterPdfFilename {
                Image(systemName: summary.isPdfReady ? "doc.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 11))
                    .foregroundColor(summary.isPdfReady ? OmniTheme.statusSuccess : OmniTheme.statusWarning)

                Text(filename)
                    .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                    .foregroundColor(summary.isPdfReady ? OmniTheme.textPrimary : OmniTheme.statusWarning)
                    .lineLimit(1)

                if summary.isPdfReady {
                    Text("· \(summary.chapterPdfPageCount) pages · \(summary.chapterPdfSizeText)")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(OmniTheme.textSecondary)
                        .lineLimit(1)
                } else {
                    Text(summary.isChapterPdfPresent ? "(unreadable/0 pages)" : "(missing on disk)")
                        .font(.system(size: 10))
                        .foregroundColor(OmniTheme.statusWarning)
                }

                Spacer()

                if summary.isPdfReady {
                    symbolActionButton(
                        systemImage: "eye",
                        tint: OmniTheme.textPrimary,
                        fill: OmniTheme.bgCard.opacity(0.75),
                        border: OmniTheme.borderSubtle,
                        helpTitle: "Open Chapter PDF",
                        helpDetail: "Opens the attached chapter PDF in Preview."
                    ) {
                        vaultStore.openChapterPDF(summary.chapter)
                    }
                }

                if summary.isChapterPdfPresent {
                    symbolActionButton(
                        systemImage: "folder",
                        tint: OmniTheme.textPrimary,
                        fill: OmniTheme.bgCard.opacity(0.75),
                        border: OmniTheme.borderSubtle,
                        helpTitle: "Reveal PDF in Finder",
                        helpDetail: "Highlights this chapter PDF in Finder."
                    ) {
                        if let path = summary.chapterPdfPath {
                            vaultStore.revealInFinder(URL(fileURLWithPath: path))
                        }
                    }
                }

                symbolActionButton(
                    systemImage: "doc.badge.plus",
                    tint: .white,
                    fill: OmniTheme.burgundy.opacity(0.85),
                    border: OmniTheme.highlight.opacity(0.45),
                    helpTitle: "Replace Chapter PDF",
                    helpDetail: "Attach a newly exported PDF from Affinity for this chapter."
                ) {
                    vaultStore.chooseChapterPDF(for: summary.chapter)
                }

                symbolActionButton(
                    systemImage: "xmark",
                    tint: OmniTheme.textSecondary,
                    fill: OmniTheme.bgCard.opacity(0.65),
                    border: OmniTheme.borderSubtle,
                    helpTitle: "Remove Chapter PDF",
                    helpDetail: "Detaches this PDF from Pre-Flight without deleting your file."
                ) {
                    vaultStore.unlinkChapterPDF(from: summary.chapter)
                }
            } else {
                Text("No exported PDF attached yet")
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.statusWarning.opacity(0.9))

                Spacer()

                Button {
                    vaultStore.chooseChapterPDF(for: summary.chapter)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 10.5, weight: .bold))
                        Text("Attach Chapter PDF…")
                            .font(.system(size: 10.5, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.38)))
    }

    private func statusPill(label: String, icon: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 10.5, weight: .bold))
            Text(label)
                .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
        }
        .foregroundColor(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(Capsule().fill(color.opacity(0.16)))
    }

    private func symbolActionButton(
        systemImage: String,
        tint: Color,
        fill: Color,
        border: Color,
        helpTitle: String,
        helpDetail: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(tint)
                .frame(width: 26, height: 24)
                .background(RoundedRectangle(cornerRadius: 6).fill(fill))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(border, lineWidth: 0.7))
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .omniHelpOverlay(title: helpTitle, detail: helpDetail, systemImage: systemImage)
    }

    private func loadDroppedFileURLs(from providers: [NSItemProvider], completion: @escaping ([URL]) -> Void) {
        let group = DispatchGroup()
        var urls: [URL] = []
        let lock = NSLock()

        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            group.enter()
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                defer { group.leave() }
                var resolved: URL? = nil
                if let data = item as? Data {
                    resolved = URL(dataRepresentation: data, relativeTo: nil)
                } else if let url = item as? URL {
                    resolved = url
                } else if let str = item as? String {
                    resolved = URL(string: str)
                }
                if let resolved {
                    lock.lock()
                    urls.append(resolved)
                    lock.unlock()
                }
            }
        }

        group.notify(queue: .main) {
            completion(urls)
        }
    }
}
