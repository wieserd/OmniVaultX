import SwiftUI

/// Compact obsidian status pill centered in the 38pt window titlebar strip.
/// Mirrors `ToolbarItem(placement: .status)` placement without stealing vertical canvas height.
public struct TitlebarStatusPillView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var vaultStore: VaultStore
    public let w3Store: Workspace3Store?

    @State private var hoveredSegment: Segment? = nil

    private enum Segment: Equatable {
        case date
        case today
        case progress
    }

    private static let speechBubbleBlue = Color(red: 0.30, green: 0.68, blue: 1.0)

    public init(navState: NavigationState, vaultStore: VaultStore, w3Store: Workspace3Store? = nil) {
        self.navState = navState
        self.vaultStore = vaultStore
        self.w3Store = w3Store
    }

    public var body: some View {
        let report = vaultStore.titlebarPublishReport
        let daily = report.dailyWorkload

        HStack(spacing: 8) {
            dateSegment(report: report)

            if navState.isStudioWorkspace, let w3Store {
                segmentDivider
                W3TitlebarTMinus14Segment(navState: navState, vaultStore: vaultStore, w3Store: w3Store)
            }

            segmentDivider

            todaySegment(report: report, daily: daily)

            segmentDivider

            progressSegment(report: report)
        }
        .padding(.horizontal, 10)
        .frame(height: 26)
        .background(
            Capsule()
                .fill(OmniTheme.bgDeep.opacity(0.76))
        )
        .overlay(
            Capsule()
                .stroke(OmniTheme.borderSubtle.opacity(0.9), lineWidth: 0.9)
        )
        .shadow(color: Color.black.opacity(0.32), radius: 5, y: 2)
        .help(tooltipText(for: report))
    }

    // MARK: - Segments

    private func dateSegment(report: PublishPlannerReport) -> some View {
        let dotColor = statusDotColor(for: report.status)
        let labelText: String = {
            guard let pubDate = report.plannedPublishDate else {
                return "Set Publish Date"
            }
            let base = "Publish \(OmniFormatters.shortMonthDay(pubDate))"
            if let workdays = report.workdaysUntilFinish {
                return "\(base) · \(workdays)d to Finish"
            }
            return base
        }()

        return Button {
            withAnimation(.smooth(duration: 0.2)) {
                vaultStore.publishOverviewMode = .schedule
                navState.openSubTab("publish.overview", in: .publish)
            }
        } label: {
            HStack(spacing: 5) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 6, height: 6)

                Image(systemName: "calendar")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(OmniTheme.textSecondary)

                Text(labelText)
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundColor(report.plannedPublishDate != nil ? OmniTheme.textPrimary : OmniTheme.textSecondary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 5)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(hoveredSegment == .date ? OmniTheme.bgCard.opacity(0.55) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredSegment = hovering ? .date : (hoveredSegment == .date ? nil : hoveredSegment)
        }
        .pointingHandCursor()
    }

    private func todaySegment(report: PublishPlannerReport, daily: DailyWorkloadReport) -> some View {
        let isAllDoneToday = report.effectiveTargetPages > 0 && daily.artRemainingToday == 0 && daily.bubblesRemainingToday == 0

        return Button {
            withAnimation(.smooth(duration: 0.2)) {
                vaultStore.publishOverviewMode = .todayQuotas
                navState.openSubTab("publish.overview", in: .publish)
            }
        } label: {
            HStack(spacing: 5) {
                if report.effectiveTargetPages == 0 {
                    Text("0 pages")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                } else if isAllDoneToday {
                    Text("Today ✓")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(OmniTheme.statusSuccess)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                } else {
                    HStack(spacing: 5) {
                        Text("Today:")
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .foregroundColor(OmniTheme.textSecondary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)

                        if daily.artRemainingToday > 0 {
                            HStack(spacing: 3) {
                                Image(systemName: "paintbrush.fill")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(OmniTheme.statusSuccess)
                                Text("\(daily.artRemainingToday)")
                                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(OmniTheme.textPrimary)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                        }

                        if daily.artRemainingToday > 0 && daily.bubblesRemainingToday > 0 {
                            Text("·")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundColor(OmniTheme.textMuted)
                        }

                        if daily.bubblesRemainingToday > 0 {
                            HStack(spacing: 3) {
                                Image(systemName: "text.bubble.fill")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(Self.speechBubbleBlue)
                                Text("\(daily.bubblesRemainingToday)")
                                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(OmniTheme.textPrimary)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                        }
                    }
                }

                if daily.bubblesBlockedToday > 0 {
                    HStack(spacing: 3) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 8.5, weight: .bold))
                        Text("\(daily.bubblesBlockedToday) blocked")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .foregroundColor(OmniTheme.highlight)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(OmniTheme.highlight.opacity(0.16)))
                    .overlay(Capsule().stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.8))
                }
            }
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(hoveredSegment == .today ? OmniTheme.bgCard.opacity(0.55) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredSegment = hovering ? .today : (hoveredSegment == .today ? nil : hoveredSegment)
        }
        .pointingHandCursor()
    }

    private func progressSegment(report: PublishPlannerReport) -> some View {
        Button {
            withAnimation(.smooth(duration: 0.2)) {
                vaultStore.publishOverviewMode = .schedule
                navState.openSubTab("publish.overview", in: .publish)
            }
        } label: {
            HStack(spacing: 6) {
                OmniProgressBar(progress: report.totalProgressRatio, height: 5, cornerRadius: 3)
                    .frame(width: 68)

                Text("\(report.totalProgressPercent)%")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundColor(report.totalProgressPercent > 0 ? OmniTheme.statusSuccess : OmniTheme.textSecondary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 5)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(hoveredSegment == .progress ? OmniTheme.bgCard.opacity(0.55) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredSegment = hovering ? .progress : (hoveredSegment == .progress ? nil : hoveredSegment)
        }
        .pointingHandCursor()
    }

    private var segmentDivider: some View {
        Rectangle()
            .fill(OmniTheme.borderSubtle.opacity(0.85))
            .frame(width: 1, height: 12)
    }

    // MARK: - Helpers

    private func statusDotColor(for status: PublishRunwayStatus) -> Color {
        switch status {
        case .onTrack, .complete: return OmniTheme.statusSuccess
        case .tight: return OmniTheme.statusWarning
        case .behind: return OmniTheme.highlight
        case .noDateSet: return OmniTheme.textMuted
        }
    }

    private func tooltipText(for report: PublishPlannerReport) -> String {
        let projectName = vaultStore.selectedProject?.name ?? "Project"
        let daily = report.dailyWorkload
        var lines: [String] = [
            "\(projectName) — Total (50/50): \(report.totalProgressPercent)%",
            "Artwork Ready: \(report.readyArtPages) / \(report.effectiveTargetPages) pages",
            "Speech Bubbles: \(report.totalLetteredPages) / \(report.effectiveTargetPages) pages"
        ]
        if let finish = report.finishDate, let upload = report.uploadDate {
            lines.append("Finish: \(OmniFormatters.shortMonthDay(finish)) · Upload: \(OmniFormatters.shortMonthDay(upload))")
        }
        lines.append("Today: Art \(daily.artIstToday)/\(daily.artSollToday) · Bubbles \(daily.bubblesIstToday)/\(daily.bubblesSollToday)")
        if daily.bubblesBlockedToday > 0 {
            lines.append("Blocked today: \(daily.bubblesBlockedToday) bubble page\(daily.bubblesBlockedToday == 1 ? "" : "s") waiting on Ready ✓ Artwork")
        }
        return lines.joined(separator: "\n")
    }
}
