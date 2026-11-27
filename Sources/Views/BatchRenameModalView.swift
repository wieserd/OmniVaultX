import SwiftUI

public struct BatchRenameModalView: View {
    public enum RenameMode: String, CaseIterable {
        case clean
        case pattern

        var label: String {
            switch self {
            case .clean: return "Clean Names (Recommended)"
            case .pattern: return "Custom Pattern"
            }
        }
    }

    @ObservedObject var vaultStore: VaultStore
    let assets: [VaultAsset]

    @State private var mode: RenameMode = .clean
    @State private var pattern: String = "{character}_{tags}_{seq}_{shortId}"
    @State private var startSequence: Int = 1
    @State private var sequencePadding: Int = 2
    @State private var skipFinishedAssets: Bool = true

    public init(vaultStore: VaultStore, assets: [VaultAsset]) {
        self.vaultStore = vaultStore
        self.assets = assets
    }

    private var finishedTargetCount: Int {
        assets.filter(\.isFinished).count
    }

    private var previewPlans: [(asset: VaultAsset, desiredFilename: String, changed: Bool, skippedFinished: Bool)] {
        assets.enumerated().map { idx, asset in
            if skipFinishedAssets && asset.isFinished {
                return (asset, asset.filename, false, true)
            }
            let charName = vaultStore.characterName(for: asset.characterId)
            let ext = asset.fileExtension.isEmpty ? asset.fileURL.pathExtension : asset.fileExtension
            let nextName: String
            switch mode {
            case .clean:
                nextName = ImageIntegrityEngine.buildCleanFilename(
                    characterName: charName,
                    tags: asset.tags,
                    shortId: asset.shortId,
                    ext: ext
                )
            case .pattern:
                nextName = ImageIntegrityEngine.renderBatchFilename(
                    pattern: pattern,
                    characterName: charName,
                    tags: asset.tags,
                    shortId: asset.shortId,
                    originalFilename: asset.originalFilename.isEmpty ? asset.filename : asset.originalFilename,
                    sequenceIndex: startSequence + idx,
                    sequencePadding: sequencePadding,
                    ext: ext
                )
            }
            return (asset, nextName, nextName != asset.filename, false)
        }
    }

    private var changedPlansCount: Int {
        previewPlans.filter(\.changed).count
    }

    public var body: some View {
        let plans = previewPlans

        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea()
                .onTapGesture {
                    vaultStore.batchRenameAssetsTarget = nil
                }

            VStack(spacing: 0) {
                headerBar
                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
                controlsSection
                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
                previewList(plans: plans)
                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
                footerBar(plans: plans)
            }
            .frame(maxWidth: 740, maxHeight: 580)
            .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.94)
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 1.0))
            .padding(28)
        }
    }

    private var headerBar: some View {
        HStack(spacing: 10) {
            OmniIcon(.file, size: 15, color: OmniTheme.highlight, hasGlow: true)

            VStack(alignment: .leading, spacing: 2) {
                Text("BATCH RENAME")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1.4)
                    .foregroundColor(OmniTheme.textPrimary)

                Text("Rebuild clean names from Character & Tags or apply a custom naming pattern across \(assets.count) image(s).")
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textSecondary)
            }

            Spacer()
        }
        .padding(16)
    }

    private var controlsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            OmniSegmentedPicker(
                selection: $mode,
                options: RenameMode.allCases.map { ($0, $0.label) }
            )

            if mode == .pattern {
                VStack(alignment: .leading, spacing: 8) {
                    TextField("Pattern (e.g. {character}_{tags}_{seq}_{shortId})", text: $pattern)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5, design: .monospaced))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(9)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.75)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.9))

                    HStack(spacing: 6) {
                        Text("TOKENS:")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)

                        ForEach(["{character}", "{tags}", "{seq}", "{shortId}", "{orig}"], id: \.self) { token in
                            Button(token) {
                                pattern += pattern.isEmpty || pattern.hasSuffix("_") || pattern.hasSuffix("-") ? token : "_\(token)"
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(OmniTheme.highlight)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.7)))
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                            .pointingHandCursor()
                        }

                        Spacer()

                        HStack(spacing: 6) {
                            Text("Start:")
                                .font(.system(size: 10.5))
                                .foregroundColor(OmniTheme.textSecondary)
                            OmniStepper(
                                value: $startSequence,
                                in: 0...9999,
                                step: 1,
                                showsValue: true,
                                valueMinWidth: 32
                            )
                        }

                        OmniSegmentedPicker(
                            selection: $sequencePadding,
                            options: [(2, "2 digits"), (3, "3 digits")],
                            fontSize: 10.5,
                            compact: true
                        )
                        .frame(width: 138)
                    }
                }
            }

            if finishedTargetCount > 0 {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(OmniTheme.statusWarning)

                    Text("\(finishedTargetCount) Finished ✓ image(s) in selection — renaming changes paths used by linked Affinity files.")
                        .font(.system(size: 10.5))
                        .foregroundColor(OmniTheme.textSecondary)
                        .lineLimit(2)

                    Spacer()

                    Toggle("Skip Finished ✓ files (\(finishedTargetCount))", isOn: $skipFinishedAssets)
                        .toggleStyle(.checkbox)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.statusWarning.opacity(0.1)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.statusWarning.opacity(0.4), lineWidth: 0.8))
            }
        }
        .padding(16)
    }

    private func previewList(plans: [(asset: VaultAsset, desiredFilename: String, changed: Bool, skippedFinished: Bool)]) -> some View {
        ScrollView {
            LazyVStack(spacing: 6) {
                ForEach(Array(plans.enumerated()), id: \.element.asset.id) { _, plan in
                    previewRow(
                        asset: plan.asset,
                        desiredFilename: plan.desiredFilename,
                        changed: plan.changed,
                        skippedFinished: plan.skippedFinished
                    )
                }
            }
            .padding(16)
        }
    }

    private func previewRow(asset: VaultAsset, desiredFilename: String, changed: Bool, skippedFinished: Bool) -> some View {
        HStack(spacing: 10) {
            ComicPageThumbnailView(cacheKey: asset.id, fileURL: asset.fileURL, maxPixelSize: 160, cornerRadius: 5)
                .frame(width: 28, height: 42)
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))

            Text(asset.filename)
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(OmniTheme.textSecondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            Image(systemName: "arrow.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(changed ? OmniTheme.statusSuccess : (skippedFinished ? OmniTheme.statusWarning.opacity(0.75) : OmniTheme.textMuted.opacity(0.4)))

            Text(changed ? desiredFilename : (skippedFinished ? "skipped (Finished ✓)" : "unchanged"))
                .font(.system(size: 11, weight: changed ? .semibold : .regular, design: .monospaced))
                .foregroundColor(changed ? OmniTheme.textPrimary : (skippedFinished ? OmniTheme.statusWarning : OmniTheme.textMuted))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))
    }

    private func footerBar(plans: [(asset: VaultAsset, desiredFilename: String, changed: Bool, skippedFinished: Bool)]) -> some View {
        let changeCount = plans.filter(\.changed).count

        return HStack(spacing: 10) {
            Text("\(changeCount) file(s) will be renamed")
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)

            Spacer()

            Button("Cancel") {
                vaultStore.batchRenameAssetsTarget = nil
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(OmniTheme.textSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .pointingHandCursor()

            Button("Rename \(changeCount) File(s)") {
                let mapped = plans.filter(\.changed).map { (asset: $0.asset, desiredFilename: $0.desiredFilename) }
                vaultStore.executeBatchRename(plans: mapped)
            }
            .buttonStyle(.plain)
            .disabled(changeCount == 0)
            .opacity(changeCount == 0 ? 0.45 : 1.0)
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
