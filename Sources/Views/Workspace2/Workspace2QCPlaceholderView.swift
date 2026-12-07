import SwiftUI

public struct Workspace2QCPlaceholderView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var w2Store: Workspace2Store

    public init(navState: NavigationState, w2Store: Workspace2Store) {
        self.navState = navState
        self.w2Store = w2Store
    }

    public var body: some View {
        let report = w2Store.diagnosticsReport

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("PRODUCTION SAFEGUARDS & PHASE 2 READINESS")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(OmniTheme.textPrimary)
                        Text("Live automated checks across chapters, characters, page variables, and T-14 freeze status")
                            .font(.system(size: 11.5))
                            .foregroundColor(OmniTheme.textSecondary)
                    }
                    Spacer()
                    W2PillBadge(report.tMinus14Status.headline, color: OmniTheme.statusWarning)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 12)], spacing: 12) {
                    safeguardCard(
                        title: "Chapter Length Guardrails",
                        summary: "Standard: 10-12p (5-6 spreads) · Guardrail Max: \(w2Store.projectConfig.softWarnMaxPagesPerChapter)p",
                        metrics: [
                            ("Chapters > 12p Standard", report.overStandardChapterCount),
                            ("Chapters > \(w2Store.projectConfig.softWarnMaxPagesPerChapter)p Max", report.overMaxChapterCount)
                        ],
                        actionTitle: "Review in Planner",
                        tab: .planner
                    )

                    safeguardCard(
                        title: "Character & Scene Discipline",
                        summary: "Flags >1 character scenes, complex backgrounds, props, and missing baselines.",
                        metrics: [
                            ("Pages with >1 Character", report.multiCharRiskPages),
                            ("Complex Background Pages", report.complexBackgroundRiskPages),
                            ("Pages with Risk Props", report.propRiskPages),
                            ("Missing Character Baselines", report.charactersMissingBaselineCount)
                        ],
                        actionTitle: "Review Characters",
                        tab: .characters
                    )

                    safeguardCard(
                        title: "Progression & Candidate Readiness",
                        summary: "Ensures every page specifies scene progression and locks a single winner.",
                        metrics: [
                            ("Pages Missing Core Spec", report.missingSpecPages),
                            ("Pages Missing Diff Note", report.missingChangePages),
                            ("Pages Without Winner", max(0, report.totalPages - report.selectedPages))
                        ],
                        actionTitle: "Review Candidates",
                        tab: .candidates
                    )
                }

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        OmniIcon(.checklist, size: 15, color: OmniTheme.highlight)
                        Text("PHASE 2 MODULE SCOPE (COMING NEXT AFTER PHASE 1 REVIEW)")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.highlight)
                        Spacer()
                        W2PillBadge("Phase 2 Planned", color: OmniTheme.textMuted)
                    }

                    Text("The underlying SQLite tables (w2_qc_issues, w2_checklists, w2_exports) are already provisioned cleanly alongside Phase 1 data:")
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textSecondary)

                    VStack(alignment: .leading, spacing: 6) {
                        phase2Row("1. Facing 2-Page Spread Preview", "Interactive RTL/LTR side-by-side layout & pacing verification using selected page winners.")
                        phase2Row("2. Structured P1 / P2 / P3 QC Tracker", "Visual flaw logging linked to pages & candidates with freeze-window enforcement.")
                        phase2Row("3. T-14 Final Review & Master Checklists", "Persistent Story, Consistency, Visual/Print, and Final Review sign-off checklists.")
                        phase2Row("4. Native Test-PDF Export", "Multi-page Test-PDF generation for real reading flow & consistency sign-off on tablet/e-reader.")
                    }
                }
                .padding(14)
                .glassCard(cornerRadius: 12)
            }
            .padding(18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
    }

    private func safeguardCard(
        title: String,
        summary: String,
        metrics: [(String, Int)],
        actionTitle: String,
        tab: W2Tab
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(OmniTheme.textPrimary)
            Text(summary)
                .font(.system(size: 11))
                .foregroundColor(OmniTheme.textSecondary)

            Divider().background(OmniTheme.borderSubtle)

            ForEach(metrics, id: \.0) { label, count in
                HStack {
                    Text(label)
                        .font(.system(size: 11))
                        .foregroundColor(OmniTheme.textSecondary)
                    Spacer()
                    W2PillBadge("\(count)", color: count > 0 ? OmniTheme.statusWarning : OmniTheme.statusSuccess)
                }
            }

            Spacer(minLength: 4)

            Button(actionTitle) {
                navState.selectW2Tab(tab)
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(OmniTheme.highlight)
            .pointingHandCursor()
        }
        .padding(14)
        .glassCard(cornerRadius: 12)
    }

    private func phase2Row(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(OmniTheme.textPrimary)
            Text(detail)
                .font(.system(size: 11))
                .foregroundColor(OmniTheme.textMuted)
        }
        .padding(.vertical, 2)
    }
}
