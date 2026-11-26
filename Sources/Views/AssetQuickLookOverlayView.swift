import SwiftUI

public struct AssetQuickLookOverlayView: View {
    @ObservedObject var vaultStore: VaultStore
    let asset: VaultAsset

    public init(vaultStore: VaultStore, asset: VaultAsset) {
        self.vaultStore = vaultStore
        self.asset = asset
    }

    public var body: some View {
        let liveAsset = vaultStore.asset(forId: asset.id) ?? asset

        ZStack {
            Color.black.opacity(0.78)
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(.smooth(duration: 0.16)) {
                        vaultStore.quickLookAsset = nil
                    }
                }

            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    Text(liveAsset.filename)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)
                        .lineLimit(1)

                    if let charName = vaultStore.characterName(for: liveAsset.characterId) {
                        Text(charName)
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(OmniTheme.burgundy.opacity(0.85)))
                            .overlay(Capsule().stroke(OmniTheme.highlight.opacity(0.55), lineWidth: 0.8))
                    }

                    Spacer()

                    Text("\(liveAsset.width)×\(liveAsset.height) · \(liveAsset.megapixelsText) · \(liveAsset.fileSizeText)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(OmniTheme.textSecondary)

                    Button {
                        vaultStore.editAssetInAffinity(liveAsset)
                    } label: {
                        Text(vaultStore.externalEditorButtonTitle)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.9))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()

                    Button {
                        vaultStore.openReplaceFilePicker(for: liveAsset)
                    } label: {
                        Text("Replace…")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()

                    Button {
                        vaultStore.revealInFinder(liveAsset.fileURL)
                    } label: {
                        Text("Reveal in Finder")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()

                    Button {
                        withAnimation(.smooth(duration: 0.16)) {
                            vaultStore.quickLookAsset = nil
                        }
                    } label: {
                        Text("ESC")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.highlight)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.9))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }

                AsyncFullImageView(fileURL: liveAsset.fileURL, maxPixelSize: 2200)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(RoundedRectangle(cornerRadius: 12).fill(OmniTheme.bgDeep.opacity(0.85)))
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                if !liveAsset.tags.isEmpty || (liveAsset.prompt != nil && !(liveAsset.prompt ?? "").isEmpty) {
                    VStack(alignment: .leading, spacing: 8) {
                        if !liveAsset.tags.isEmpty {
                            HStack(spacing: 6) {
                                ForEach(liveAsset.tags, id: \.self) { tag in
                                    Text("#\(tag)")
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundColor(OmniTheme.textPrimary)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Capsule().fill(OmniTheme.burgundy.opacity(0.5)))
                                }
                                Spacer()
                            }
                        }

                        if let prompt = liveAsset.prompt, !prompt.isEmpty {
                            Text(prompt)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(OmniTheme.textSecondary)
                                .lineLimit(3)
                                .textSelection(.enabled)
                        }
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: 1060, maxHeight: 740)
            .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.90)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 1.0)
            )
            .padding(32)
        }
    }
}
