import SwiftUI

public struct StoryConflictModalView: View {
    @ObservedObject var vaultStore: VaultStore
    let conflict: StoryPlacementConflict

    public init(vaultStore: VaultStore, conflict: StoryPlacementConflict) {
        self.vaultStore = vaultStore
        self.conflict = conflict
    }

    public var body: some View {
        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea()
                .onTapGesture {
                    vaultStore.resolveCurrentConflict(.cancel)
                }

            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(OmniTheme.statusWarning)

                    Text("IMAGE ALREADY IN STORY")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .tracking(1.4)
                        .foregroundColor(OmniTheme.statusWarning)

                    Spacer()
                }

                HStack(spacing: 12) {
                    ComicPageThumbnailView(cacheKey: conflict.asset.id, fileURL: conflict.asset.fileURL, maxPixelSize: 260, cornerRadius: 9)
                        .frame(width: 64, height: 96)
                        .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 1.0))

                    VStack(alignment: .leading, spacing: 6) {
                        Text(conflict.asset.filename)
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(OmniTheme.textPrimary)
                            .lineLimit(2)

                        Text("Target: \(conflict.targetChapter.title) › \(conflict.targetBeat.title)")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(OmniTheme.highlight)
                            .lineLimit(2)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("CURRENTLY PLACED IN:")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)

                    ForEach(conflict.existingLocations) { loc in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(OmniTheme.statusWarning)
                                .frame(width: 6, height: 6)
                            Text("\(loc.chapterTitle) › \(loc.beatTitle)")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.75)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.statusWarning.opacity(0.35), lineWidth: 0.9))
                    }
                }

                HStack(spacing: 10) {
                    Button("Cancel") {
                        vaultStore.resolveCurrentConflict(.cancel)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(OmniTheme.textSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .pointingHandCursor()

                    Spacer()

                    Button("Reuse in Both") {
                        vaultStore.resolveCurrentConflict(.reuseInBoth)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.85)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
                    .pointingHandCursor()

                    Button("Move Here") {
                        vaultStore.resolveCurrentConflict(.moveHere)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.highlight.opacity(0.7), lineWidth: 1.0))
                    .pointingHandCursor()
                }
            }
            .padding(22)
            .frame(width: 470)
            .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.92)
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(OmniTheme.statusWarning.opacity(0.5), lineWidth: 1.0))
        }
    }
}
