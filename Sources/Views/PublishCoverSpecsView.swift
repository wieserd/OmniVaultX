import SwiftUI
import AppKit

public struct PublishCoverSpecsView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState

    @State private var unitOverride: PrintMeasurementUnit? = nil

    public init(vaultStore: VaultStore, navState: NavigationState) {
        self.vaultStore = vaultStore
        self.navState = navState
    }

    private var activeUnit: PrintMeasurementUnit {
        unitOverride ?? vaultStore.publishPlannerSettings.defaultPrintUnit
    }

    public var body: some View {
        let plan = vaultStore.projectPublishPlan
        let spec = vaultStore.printSpecReport

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                topConfigBar(plan: plan, spec: spec)

                HStack(alignment: .top, spacing: 14) {
                    trimAndPaperCard(plan: plan, spec: spec)
                    spineAndWrapBlueprintCard(plan: plan, spec: spec)
                }

                coverAssetsCard(spec: spec)

                releaseMetadataCard(plan: plan, spec: spec)
            }
            .padding(18)
        }
    }

    // MARK: - Top Unit & Page Source Bar

    private func topConfigBar(plan: ProjectPublishPlan, spec: PrintSpecReport) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("DISPLAY UNITS")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(1.1)
                    .foregroundColor(OmniTheme.textMuted)

                Picker(
                    "",
                    selection: Binding(
                        get: { activeUnit },
                        set: { unitOverride = $0 }
                    )
                ) {
                    ForEach(PrintMeasurementUnit.allCases) { unit in
                        Text(unit.displayName).tag(unit)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 260)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("SPINE PAGE COUNT SOURCE")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(1.1)
                    .foregroundColor(OmniTheme.textMuted)

                Picker(
                    "",
                    selection: Binding(
                        get: { plan.pageCountSource },
                        set: { nextSource in
                            vaultStore.updateProjectPublishPlan { $0.pageCountSource = nextSource }
                        }
                    )
                ) {
                    ForEach(PrintPageCountSource.allCases) { source in
                        Text(source.displayName).tag(source)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 290)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("CALCULATED INTERIOR PAGES")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
                Text("\(spec.bookPageCount) PAGES")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(OmniTheme.highlight)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(OmniTheme.bgDeep.opacity(0.52)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }

    // MARK: - Trim, Bleed & Paper Stock Card

    private func trimAndPaperCard(plan: ProjectPublishPlan, spec: PrintSpecReport) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("TRIM SIZE, BLEED & PAPER STOCK")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(1.3)
                .foregroundColor(OmniTheme.textSecondary)

            VStack(alignment: .leading, spacing: 6) {
                Text("Trim Preset")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(OmniTheme.textPrimary)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 126), spacing: 6)], spacing: 6) {
                    ForEach(PrintTrimPreset.allPresets) { preset in
                        let selected = plan.trimPresetId == preset.id
                        Button {
                            vaultStore.updateProjectPublishPlan { p in
                                p.trimPresetId = preset.id
                                if preset.id != "custom" {
                                    p.trimWidthMm = preset.widthMm
                                    p.trimHeightMm = preset.heightMm
                                    p.bleedMm = preset.bleedMm
                                    p.safeMarginMm = preset.safeMarginMm
                                }
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(preset.name)
                                    .font(.system(size: 10.5, weight: .bold))
                                    .lineLimit(1)
                                Text(preset.subtitle)
                                    .font(.system(size: 9))
                                    .foregroundColor(selected ? Color.white.opacity(0.85) : OmniTheme.textMuted)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .foregroundColor(selected ? .white : OmniTheme.textPrimary)
                            .background(RoundedRectangle(cornerRadius: 7).fill(selected ? OmniTheme.burgundy.opacity(0.85) : OmniTheme.bgCard.opacity(0.45)))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(selected ? OmniTheme.highlight : OmniTheme.borderSubtle, lineWidth: selected ? 1.1 : 0.7))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                NumericDimensionField(
                    label: "Trim Width",
                    unit: activeUnit,
                    mmValue: plan.trimWidthMm
                ) { newMm in
                    vaultStore.updateProjectPublishPlan {
                        $0.trimPresetId = "custom"
                        $0.trimWidthMm = max(40.0, newMm)
                    }
                }

                NumericDimensionField(
                    label: "Trim Height",
                    unit: activeUnit,
                    mmValue: plan.trimHeightMm
                ) { newMm in
                    vaultStore.updateProjectPublishPlan {
                        $0.trimPresetId = "custom"
                        $0.trimHeightMm = max(40.0, newMm)
                    }
                }

                NumericDimensionField(
                    label: "Outer Bleed",
                    unit: activeUnit,
                    mmValue: plan.bleedMm
                ) { newMm in
                    vaultStore.updateProjectPublishPlan {
                        $0.bleedMm = max(0.0, newMm)
                    }
                }

                NumericDimensionField(
                    label: "Safe Margin",
                    unit: activeUnit,
                    mmValue: plan.safeMarginMm
                ) { newMm in
                    vaultStore.updateProjectPublishPlan {
                        $0.safeMarginMm = max(0.0, newMm)
                    }
                }
            }

            Divider().overlay(OmniTheme.borderSubtle)

            VStack(alignment: .leading, spacing: 6) {
                Text("Paper Stock & Printer Caliper")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(OmniTheme.textPrimary)

                Picker(
                    "",
                    selection: Binding(
                        get: { plan.paperStockPresetId },
                        set: { nextId in
                            vaultStore.updateProjectPublishPlan { p in
                                p.paperStockPresetId = nextId
                                if nextId != "custom", let preset = PrintPaperStockPreset.preset(id: nextId) {
                                    p.paperCaliperMmPerPage = preset.caliperMmPerPage
                                    p.coverThicknessMm = preset.coverThicknessMm
                                }
                            }
                        }
                    )
                ) {
                    ForEach(PrintPaperStockPreset.allPresets) { preset in
                        Text("\(preset.name) — \(preset.subtitle)").tag(preset.id)
                    }
                }
                .labelsHidden()

                HStack(spacing: 8) {
                    RawDecimalField(
                        label: "Paper Caliper (mm/page)",
                        value: plan.paperCaliperMmPerPage,
                        decimals: 4
                    ) { nextVal in
                        vaultStore.updateProjectPublishPlan {
                            $0.paperStockPresetId = "custom"
                            $0.paperCaliperMmPerPage = max(0.01, nextVal)
                        }
                    }

                    RawDecimalField(
                        label: "Cover Cardstock (mm)",
                        value: plan.coverThicknessMm,
                        decimals: 2
                    ) { nextVal in
                        vaultStore.updateProjectPublishPlan {
                            $0.paperStockPresetId = "custom"
                            $0.coverThicknessMm = max(0.0, nextVal)
                        }
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(OmniTheme.bgDeep.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }

    // MARK: - Live Spine & Full-Wrap Cover Calculator Card

    private func spineAndWrapBlueprintCard(plan: ProjectPublishPlan, spec: PrintSpecReport) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("SPINE & FULL-WRAP COVER BLUEPRINT")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textSecondary)
                Spacer()
                Button {
                    vaultStore.copyPrintDimensionsToClipboard()
                } label: {
                    HStack(spacing: 5) {
                        OmniIcon(.copy, size: 11, color: .white)
                        Text("Copy for Affinity")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }

            // Proportional Cover Wrap Diagram
            fullWrapDiagram(spec: spec)

            VStack(spacing: 8) {
                specRow(
                    title: "FULL-WRAP COVER (w/ Bleed)",
                    mmText: String(format: "%.2f × %.2f mm", spec.fullWrapWidthMm, spec.fullWrapHeightMm),
                    inText: String(format: "%.3f\" × %.3f\"", PrintSpecEngine.mmToInches(spec.fullWrapWidthMm), PrintSpecEngine.mmToInches(spec.fullWrapHeightMm)),
                    pxText: "\(spec.fullWrapPx300.width) × \(spec.fullWrapPx300.height) px @ 300 DPI",
                    accent: OmniTheme.highlight
                )

                specRow(
                    title: "SPINE WIDTH (\(spec.bookPageCount) pages)",
                    mmText: String(format: "%.2f mm", spec.spineWidthMm),
                    inText: String(format: "%.3f\"", PrintSpecEngine.mmToInches(spec.spineWidthMm)),
                    pxText: "\(spec.spinePx300) px wide @ 300 DPI",
                    accent: OmniTheme.accentTeal
                )

                specRow(
                    title: "SINGLE COVER (Front or Back w/ Bleed)",
                    mmText: String(format: "%.2f × %.2f mm", spec.singleCoverBleedWidthMm, spec.singleCoverBleedHeightMm),
                    inText: String(format: "%.3f\" × %.3f\"", PrintSpecEngine.mmToInches(spec.singleCoverBleedWidthMm), PrintSpecEngine.mmToInches(spec.singleCoverBleedHeightMm)),
                    pxText: "\(spec.singleBleedPx300.width) × \(spec.singleBleedPx300.height) px @ 300 DPI",
                    accent: OmniTheme.textPrimary
                )

                specRow(
                    title: "TRIM & BLEED",
                    mmText: String(format: "%.2f × %.2f mm (+%.2f mm bleed)", spec.trimWidthMm, spec.trimHeightMm, spec.bleedMm),
                    inText: String(format: "%.3f\" × %.3f\" (+%.3f\" bleed)", PrintSpecEngine.mmToInches(spec.trimWidthMm), PrintSpecEngine.mmToInches(spec.trimHeightMm), PrintSpecEngine.mmToInches(spec.bleedMm)),
                    pxText: String(format: "Safe margin: %.2f mm inside trim", spec.safeMarginMm),
                    accent: OmniTheme.textSecondary
                )
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(OmniTheme.bgDeep.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }

    private func fullWrapDiagram(spec: PrintSpecReport) -> some View {
        let spineRatio = max(0.05, min(0.18, spec.spineWidthMm / max(1.0, spec.fullWrapWidthMm)))

        return VStack(spacing: 6) {
            GeometryReader { geo in
                let totalW = geo.size.width
                let spineW = totalW * spineRatio
                let panelW = max(20, (totalW - spineW - 8) / 2.0)

                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .foregroundColor(OmniTheme.highlight.opacity(0.65))

                    HStack(spacing: 4) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(OmniTheme.bgCard.opacity(0.75))
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                            VStack(spacing: 2) {
                                Text("BACK")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundColor(OmniTheme.textPrimary)
                                Text(PrintSpecEngine.formatDimension(spec.trimWidthMm, unit: activeUnit))
                                    .font(.system(size: 9, design: .monospaced))
                                    .foregroundColor(OmniTheme.textMuted)
                            }
                        }
                        .frame(width: panelW)

                        ZStack {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(OmniTheme.burgundy.opacity(0.55))
                                .overlay(RoundedRectangle(cornerRadius: 4).stroke(OmniTheme.accentTeal.opacity(0.6), lineWidth: 0.9))
                            Text(PrintSpecEngine.formatDimension(spec.spineWidthMm, unit: activeUnit))
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.accentTeal)
                                .rotationEffect(.degrees(-90))
                                .fixedSize()
                        }
                        .frame(width: spineW)

                        ZStack {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(OmniTheme.bgCard.opacity(0.75))
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                            VStack(spacing: 2) {
                                Text("FRONT")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundColor(OmniTheme.textPrimary)
                                Text(PrintSpecEngine.formatDimension(spec.trimWidthMm, unit: activeUnit))
                                    .font(.system(size: 9, design: .monospaced))
                                    .foregroundColor(OmniTheme.textMuted)
                            }
                        }
                        .frame(width: panelW)
                    }
                    .padding(6)
                }
            }
            .frame(height: 112)

            Text("Dashed border = Outer Bleed · Total Height \(PrintSpecEngine.formatDimension(spec.fullWrapHeightMm, unit: activeUnit))")
                .font(.system(size: 9.5, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
        }
    }

    private func specRow(title: String, mmText: String, inText: String, pxText: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(title)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)
                Spacer()
                Text(activeUnit == .millimeters ? mmText : inText)
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(accent)
            }
            HStack {
                Text(activeUnit == .millimeters ? inText : mmText)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(OmniTheme.textSecondary)
                Spacer()
                Text(pxText)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(OmniTheme.textSecondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.45)))
    }

    // MARK: - Cover Asset Slots Card

    private func coverAssetsCard(spec: PrintSpecReport) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("COVER ARTWORK & 300 DPI PRE-FLIGHT")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textSecondary)
                Spacer()
                Text(spec.isCoverReady ? "COVER SPECS READY ✓" : "ATTACH FULL-WRAP OR FRONT+BACK")
                    .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                    .foregroundColor(spec.isCoverReady ? OmniTheme.statusSuccess : OmniTheme.statusWarning)
            }

            coverSlotRow(inspection: spec.fullWrapInspection)
            coverSlotRow(inspection: spec.frontInspection)
            coverSlotRow(inspection: spec.backInspection)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14).fill(OmniTheme.bgDeep.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }

    private func coverSlotRow(inspection: CoverAssetInspection) -> some View {
        let badgeColor: Color = {
            switch inspection.status {
            case .valid: return OmniTheme.statusSuccess
            case .linkedSource: return OmniTheme.accentTeal
            case .warning, .fileNotFound: return OmniTheme.statusWarning
            case .failed: return OmniTheme.highlight
            case .missing: return OmniTheme.textMuted
            }
        }()

        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(inspection.slot.displayName.uppercased())
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textPrimary)

                    Text(inspection.status.badgeLabel)
                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                        .foregroundColor(badgeColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(badgeColor.opacity(0.15)))
                }

                Text(inspection.filename ?? "Not linked yet")
                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(inspection.filename == nil ? OmniTheme.textMuted : OmniTheme.textPrimary)
                    .lineLimit(1)

                Text(inspection.detail)
                    .font(.system(size: 10.5))
                    .foregroundColor(OmniTheme.textSecondary)
                    .lineLimit(2)
            }

            Spacer()

            if let path = inspection.path, FileManager.default.fileExists(atPath: path) {
                Button("Open") {
                    NSWorkspace.shared.open(URL(fileURLWithPath: path))
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
                .pointingHandCursor()

                Button("Reveal") {
                    vaultStore.revealInFinder(URL(fileURLWithPath: path))
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.65)))
                .pointingHandCursor()
            }

            Button(inspection.path == nil ? "Attach File…" : "Replace…") {
                vaultStore.chooseCoverAsset(for: inspection.slot)
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.redGradient))
            .pointingHandCursor()

            if inspection.path != nil {
                Button("Remove") {
                    vaultStore.clearCoverAsset(for: inspection.slot)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundColor(OmniTheme.textSecondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.6)))
                .pointingHandCursor()
            }
        }
        .padding(11)
        .background(RoundedRectangle(cornerRadius: 10).fill(OmniTheme.bgCard.opacity(0.42)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
    }

    // MARK: - Release Metadata & ISBN Card

    private func releaseMetadataCard(plan: ProjectPublishPlan, spec: PrintSpecReport) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("RELEASE METADATA & ISBN-13")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textSecondary)
                Spacer()
                isbnStatusBadge(spec.isbnValidation)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
                ReleaseTextField(
                    label: "ISBN-13",
                    placeholder: "978-0-0000-0000-0",
                    text: plan.isbn13
                ) { next in
                    vaultStore.updateProjectPublishPlan { $0.isbn13 = next }
                }

                ReleaseTextField(
                    label: "Edition",
                    placeholder: "First Edition",
                    text: plan.edition
                ) { next in
                    vaultStore.updateProjectPublishPlan { $0.edition = next }
                }

                ReleaseTextField(
                    label: "Author / Creator",
                    placeholder: "Daniel Wieser",
                    text: plan.authorName
                ) { next in
                    vaultStore.updateProjectPublishPlan { $0.authorName = next }
                }

                ReleaseTextField(
                    label: "Publisher / Imprint",
                    placeholder: "Independent / Studio Name",
                    text: plan.publisherName
                ) { next in
                    vaultStore.updateProjectPublishPlan { $0.publisherName = next }
                }

                ReleaseTextField(
                    label: "Retail List Price",
                    placeholder: "$19.99 / €18.90",
                    text: plan.listPrice
                ) { next in
                    vaultStore.updateProjectPublishPlan { $0.listPrice = next }
                }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14).fill(OmniTheme.bgDeep.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))
    }

    @ViewBuilder
    private func isbnStatusBadge(_ result: ISBNValidationResult) -> some View {
        switch result {
        case .empty:
            Text("NO ISBN SET")
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
        case .valid(let formatted):
            Text("VALID ✓ \(formatted)")
                .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                .foregroundColor(OmniTheme.statusSuccess)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(OmniTheme.statusSuccess.opacity(0.15)))
        case .invalid(let reason):
            Text(reason.uppercased())
                .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                .foregroundColor(OmniTheme.highlight)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(OmniTheme.highlight.opacity(0.15)))
        }
    }
}

// MARK: - Buffered Numeric & Text Inputs

private struct NumericDimensionField: View {
    let label: String
    let unit: PrintMeasurementUnit
    let mmValue: Double
    let onCommitMm: (Double) -> Void

    @State private var draft: String = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(label) (\(unit.shortLabel))")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(OmniTheme.textSecondary)
            TextField("", text: $draft)
                .textFieldStyle(.plain)
                .focused($isFocused)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.7)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                .onSubmit { commit() }
        }
        .onAppear { syncFromModel() }
        .onChange(of: mmValue) { _, _ in
            if !isFocused { syncFromModel() }
        }
        .onChange(of: unit) { _, _ in
            syncFromModel()
        }
        .onChange(of: isFocused) { _, focused in
            if !focused { commit() }
        }
    }

    private func syncFromModel() {
        switch unit {
        case .millimeters:
            draft = String(format: "%.2f", mmValue)
        case .inches:
            draft = String(format: "%.3f", PrintSpecEngine.mmToInches(mmValue))
        }
    }

    private func commit() {
        let clean = draft.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parsed = Double(clean), parsed.isFinite else {
            syncFromModel()
            return
        }
        let targetMm = (unit == .millimeters) ? parsed : PrintSpecEngine.inchesToMm(parsed)
        onCommitMm(targetMm)
        syncFromModel()
    }
}

private struct RawDecimalField: View {
    let label: String
    let value: Double
    let decimals: Int
    let onCommit: (Double) -> Void

    @State private var draft: String = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(OmniTheme.textSecondary)
            TextField("", text: $draft)
                .textFieldStyle(.plain)
                .focused($isFocused)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.7)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                .onSubmit { commit() }
        }
        .onAppear { syncFromModel() }
        .onChange(of: value) { _, _ in
            if !isFocused { syncFromModel() }
        }
        .onChange(of: isFocused) { _, focused in
            if !focused { commit() }
        }
    }

    private func syncFromModel() {
        draft = String(format: "%.\(decimals)f", value)
    }

    private func commit() {
        let clean = draft.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parsed = Double(clean), parsed.isFinite else {
            syncFromModel()
            return
        }
        onCommit(parsed)
        syncFromModel()
    }
}

private struct ReleaseTextField: View {
    let label: String
    let placeholder: String
    let text: String
    let onCommit: (String) -> Void

    @State private var draft: String = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(OmniTheme.textSecondary)
            TextField(placeholder, text: $draft)
                .textFieldStyle(.plain)
                .focused($isFocused)
                .font(.system(size: 12, design: .monospaced))
                .foregroundColor(OmniTheme.textPrimary)
                .padding(.horizontal, 9)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.7)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                .onSubmit { onCommit(draft) }
        }
        .onAppear { draft = text }
        .onChange(of: text) { _, newVal in
            if !isFocused { draft = newVal }
        }
        .onChange(of: isFocused) { _, focused in
            if !focused && draft != text { onCommit(draft) }
        }
    }
}
