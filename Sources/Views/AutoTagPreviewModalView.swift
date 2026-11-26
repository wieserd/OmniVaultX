import SwiftUI

public struct AutoTagPreviewModalView: View {
    @ObservedObject var vaultStore: VaultStore
    let proposals: [AutoTagBatchProposal]

    @State private var checkedIds: Set<String>

    public init(vaultStore: VaultStore, proposals: [AutoTagBatchProposal]) {
        self.vaultStore = vaultStore
        self.proposals = proposals
        self._checkedIds = State(initialValue: Set(proposals.filter(\.hasChanges).map(\.id)))
    }

    private var selectedProposals: [AutoTagBatchProposal] {
        proposals.filter { checkedIds.contains($0.id) }
    }

    private var allChecked: Bool {
        !proposals.isEmpty && checkedIds.count == proposals.count
    }

    public var body: some View {
        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea()
                .onTapGesture {
                    vaultStore.autoTagProposals = nil
                }

            VStack(spacing: 0) {
                headerBar
                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
                proposalListBody
                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
                footerBar
            }
            .frame(maxWidth: 760, maxHeight: 580)
            .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.94)
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 1.0))
            .padding(28)
        }
    }

    private var headerBar: some View {
        HStack(spacing: 10) {
            OmniIcon(.sparkle, size: 15, color: OmniTheme.highlight, hasGlow: true)

            VStack(alignment: .leading, spacing: 2) {
                Text("SMART AUTO-TAGGER PREVIEW")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1.4)
                    .foregroundColor(OmniTheme.textPrimary)

                Text("\(proposals.count) image(s) with new suggestions (scanned \(vaultStore.autoTagScannedCount) image(s))")
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textSecondary)
            }

            Spacer()

            Button(allChecked ? "Select None" : "Select All") {
                if allChecked {
                    checkedIds.removeAll()
                } else {
                    checkedIds = Set(proposals.map(\.id))
                }
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(OmniTheme.highlight)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
            .pointingHandCursor()
        }
        .padding(16)
    }

    private var proposalListBody: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(proposals) { proposal in
                    proposalRow(proposal)
                }
            }
            .padding(16)
        }
    }

    private func proposalRow(_ proposal: AutoTagBatchProposal) -> some View {
        let isChecked = checkedIds.contains(proposal.id)

        return HStack(alignment: .top, spacing: 12) {
            Button {
                if isChecked {
                    checkedIds.remove(proposal.id)
                } else {
                    checkedIds.insert(proposal.id)
                }
            } label: {
                Image(systemName: isChecked ? "checkmark.square.fill" : "square")
                    .font(.system(size: 16))
                    .foregroundColor(isChecked ? OmniTheme.highlight : OmniTheme.textMuted)
                    .padding(.top, 16)
            }
            .buttonStyle(.plain)
            .pointingHandCursor()

            ComicPageThumbnailView(cacheKey: proposal.asset.id, fileURL: proposal.asset.fileURL, maxPixelSize: 220, cornerRadius: 7)
                .frame(width: 48, height: 72)
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(proposal.asset.filename)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)
                        .lineLimit(1)

                    if let charName = proposal.proposedCharacterName {
                        HStack(spacing: 4) {
                            Text("+")
                                .font(.system(size: 9.5, weight: .bold))
                            Text(charName)
                                .font(.system(size: 10, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(OmniTheme.burgundy.opacity(0.9)))
                        .overlay(Capsule().stroke(OmniTheme.highlight.opacity(0.6), lineWidth: 0.7))
                    }
                }

                if !proposal.newTags.isEmpty {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 6)], alignment: .leading, spacing: 5) {
                        ForEach(proposal.newTags, id: \.self) { tag in
                            let source = proposal.reasons[tag] ?? "prompt"
                            HStack(spacing: 4) {
                                Text("#\(tag)")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(1)
                                Text(source)
                                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(source == "prompt" ? OmniTheme.statusSuccess : OmniTheme.highlight)
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.75)))
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))
                        }
                    }
                }
            }

            Spacer(minLength: 4)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 11).fill(isChecked ? OmniTheme.bgDeep.opacity(0.72) : OmniTheme.bgDeep.opacity(0.42)))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(isChecked ? OmniTheme.highlight.opacity(0.45) : OmniTheme.borderSubtle, lineWidth: 0.9))
    }

    private var footerBar: some View {
        HStack(spacing: 10) {
            Text("\(selectedProposals.count) of \(proposals.count) selected")
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)

            Spacer()

            Button("Cancel") {
                vaultStore.autoTagProposals = nil
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(OmniTheme.textSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .pointingHandCursor()

            Button("Apply to \(selectedProposals.count) Image(s)") {
                vaultStore.applyAutoTagProposals(selectedProposals)
            }
            .buttonStyle(.plain)
            .disabled(selectedProposals.isEmpty)
            .opacity(selectedProposals.isEmpty ? 0.45 : 1.0)
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.highlight.opacity(0.6), lineWidth: 0.9))
            .pointingHandCursor()
        }
        .padding(16)
    }
}
