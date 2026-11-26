import SwiftUI

public struct RenameAssetModalView: View {
    @ObservedObject var vaultStore: VaultStore
    let asset: VaultAsset

    @State private var baseName: String
    @State private var confirmFinishedRename: Bool = false
    @FocusState private var isFocused: Bool

    public init(vaultStore: VaultStore, asset: VaultAsset) {
        self.vaultStore = vaultStore
        self.asset = asset
        let initialBase = (asset.filename as NSString).deletingPathExtension
        self._baseName = State(initialValue: initialBase)
    }

    private var canConfirmRename: Bool {
        !asset.isFinished || confirmFinishedRename
    }

    private var previewFilename: String {
        let ext = asset.fileExtension.isEmpty ? asset.fileURL.pathExtension : asset.fileExtension
        let trimmed = baseName.trimmingCharacters(in: .whitespacesAndNewlines)
        return ext.isEmpty ? trimmed : "\(trimmed).\(ext)"
    }

    public var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .onTapGesture {
                    vaultStore.renamingAsset = nil
                }

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    OmniIcon(.file, size: 14, color: OmniTheme.highlight, hasGlow: true)
                    Text("RENAME FILE")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .tracking(1.4)
                        .foregroundColor(OmniTheme.textPrimary)
                    Spacer()
                }

                if asset.isFinished {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 12))
                                .foregroundColor(OmniTheme.statusWarning)
                            Text("Finished ✓ Image — Linked Affinity Warning")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(OmniTheme.statusWarning)
                        }

                        Text("This image is marked Finished ✓. Renaming changes its disk path and can break image links in Affinity Publisher chapters.")
                            .font(.system(size: 11))
                            .foregroundColor(OmniTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        Toggle("I understand — rename this Finished file anyway", isOn: $confirmFinishedRename)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(OmniTheme.textPrimary)
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.statusWarning.opacity(0.1)))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.statusWarning.opacity(0.45), lineWidth: 0.9))
                }

                TextField("New filename…", text: $baseName)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgDeep.opacity(0.75)))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.highlight.opacity(0.5), lineWidth: 1.0))
                    .focused($isFocused)
                    .onSubmit {
                        if canConfirmRename {
                            vaultStore.renameAsset(asset, newBaseName: baseName)
                        }
                    }

                Text("→ \(previewFilename)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(OmniTheme.textSecondary)
                    .lineLimit(1)

                HStack {
                    Spacer()
                    Button("Cancel") {
                        vaultStore.renamingAsset = nil
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(OmniTheme.textSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .pointingHandCursor()

                    Button("Rename") {
                        vaultStore.renameAsset(asset, newBaseName: baseName)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                    .disabled(!canConfirmRename)
                    .opacity(canConfirmRename ? 1.0 : 0.45)
                    .pointingHandCursor()
                }
            }
            .padding(20)
            .frame(width: 460)
            .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.92)
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 1.0))
        }
        .onAppear {
            DispatchQueue.main.async {
                isFocused = true
            }
        }
    }
}
