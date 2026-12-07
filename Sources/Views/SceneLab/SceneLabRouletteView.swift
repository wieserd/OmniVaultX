import SwiftUI

// MARK: - Engine 01: Premise Roulette View

public struct SceneLabRouletteView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var slStore: SceneLabStore

    @State private var showControlsPanel: Bool = true
    @State private var showSavedSidebar: Bool = true

    public init(navState: NavigationState, slStore: SceneLabStore) {
        self.navState = navState
        self.slStore = slStore
    }

    public var body: some View {
        HStack(spacing: 12) {
            VStack(spacing: 0) {
                rouletteHeaderBar
                Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

                if showControlsPanel {
                    rouletteControlsPanel
                    Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)
                }

                rolledPremisesFeed
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.56)

            if showSavedSidebar {
                savedPremisesSidebar
                    .frame(width: 310)
                    .frame(maxHeight: .infinity)
                    .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.56)
            }
        }
    }

    // MARK: - Top Input & Spin Bar

    private var rouletteHeaderBar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                OmniIcon(.prompts, size: 14, color: OmniTheme.highlight, hasGlow: true)
                Text("PREMISE ROULETTE · ENGINE 01")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(OmniTheme.textPrimary)

                Text("LOCAL POOLS · ZERO-INPUT READY")
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.statusSuccess)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(OmniTheme.statusSuccess.opacity(0.15)))

                Spacer()

                Button(showControlsPanel ? "Hide Controls" : "Controls") {
                    withAnimation(.easeInOut(duration: 0.15)) { showControlsPanel.toggle() }
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(OmniTheme.textSecondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4.5)
                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.6)))
                .pointingHandCursor()

                Button(showSavedSidebar ? "Hide Saved" : "Saved (\(savedAndFavoritedCount))") {
                    withAnimation(.easeInOut(duration: 0.15)) { showSavedSidebar.toggle() }
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(OmniTheme.textSecondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4.5)
                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgDeep.opacity(0.6)))
                .pointingHandCursor()
            }

            HStack(spacing: 8) {
                TextField("Optional keywords, character type, setting, or leave blank for pure roulette…", text: $slStore.rouletteInput)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.75)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                    .onSubmit { slStore.rollPremises() }

                Picker("Mode", selection: $slStore.rouletteMode) {
                    ForEach(SLPremiseMode.allCases) { m in
                        Text(m.displayName).tag(m)
                    }
                }
                .labelsHidden()
                .frame(width: 170)

                Picker("Format", selection: $slStore.rouletteOutputType) {
                    ForEach(SLPremiseOutputType.allCases) { ot in
                        Text(ot.displayName).tag(ot)
                    }
                }
                .labelsHidden()
                .frame(width: 170)

                Button {
                    slStore.rollPremises()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "die.face.5.fill")
                            .font(.system(size: 11.5))
                        Text("Roll Premises")
                            .font(.system(size: 11.5, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
        }
        .padding(12)
        .background(OmniTheme.bgDeep.opacity(0.32))
    }

    // MARK: - Compact Controls Panel

    private var rouletteControlsPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                HStack(spacing: 6) {
                    Text("PRESET")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.textMuted)
                    Picker("Preset", selection: Binding(
                        get: { slStore.rouletteControls.preset },
                        set: { slStore.rouletteControls.applyPreset($0) }
                    )) {
                        ForEach(SLPremisePreset.allCases) { p in
                            Text(p.displayName).tag(p)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 145)
                }

                Picker("Length", selection: $slStore.rouletteControls.length) {
                    ForEach(SLOutputLength.allCases) { len in
                        Text(len.rawValue).tag(len)
                    }
                }
                .labelsHidden()
                .frame(width: 96)

                Stepper("Results: \(slStore.rouletteControls.resultsCount)", value: $slStore.rouletteControls.resultsCount, in: 1...10)
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(OmniTheme.textSecondary)

                Toggle("Factory Pack", isOn: $slStore.rouletteControls.includeFactoryPack)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))
                    .foregroundColor(OmniTheme.textSecondary)

                Toggle("Adult Themes", isOn: $slStore.rouletteControls.adultThemesEnabled)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))
                    .foregroundColor(slStore.rouletteControls.adultThemesEnabled ? OmniTheme.highlight : OmniTheme.textSecondary)

                Spacer()
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 185), spacing: 10)], spacing: 6) {
                controlSlider("Absurdity", value: $slStore.rouletteControls.absurdity)
                controlSlider("Coherence", value: $slStore.rouletteControls.coherence)
                controlSlider("Novelty", value: $slStore.rouletteControls.novelty)
                controlSlider("Conflict", value: $slStore.rouletteControls.conflict)
                controlSlider("Darkness", value: $slStore.rouletteControls.darkness)
                controlSlider("Romance", value: $slStore.rouletteControls.romance)
                controlSlider("Randomness", value: $slStore.rouletteControls.randomness)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(OmniTheme.bgCard.opacity(0.32))
    }

    private func controlSlider(_ label: String, value: Binding<Double>) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
                .frame(width: 72, alignment: .leading)
            Slider(value: value, in: 0...1)
            Text("\(Int(value.wrappedValue * 100))%")
                .font(.system(size: 9.5, design: .monospaced))
                .foregroundColor(OmniTheme.textSecondary)
                .frame(width: 32, alignment: .trailing)
        }
    }

    // MARK: - Active Rolled Cards

    private var rolledPremisesFeed: some View {
        Group {
            if slStore.activePremises.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: "die.face.5")
                        .font(.system(size: 32))
                        .foregroundColor(OmniTheme.highlight)
                    Text("Roll Local Story Seeds")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(OmniTheme.textPrimary)
                    Text("Click Roll Premises with zero input — or type keywords above — to combine local Character, Location, Goal, Conflict, Mechanism, and Twist pools. Lock any slot and reroll the rest.")
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textMuted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 460)
                    Button("Roll First Batch") {
                        slStore.rollPremises()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                    .pointingHandCursor()
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(slStore.activePremises) { premise in
                            PremiseRouletteResultCard(navState: navState, slStore: slStore, record: premise)
                        }
                    }
                    .padding(14)
                }
            }
        }
    }

    // MARK: - Saved & Favorites Sidebar

    private var savedPremisesSidebar: some View {
        let saved = slStore.savedPremises.filter { !$0.isRejected && ($0.isSaved || $0.isFavorite) }

        return VStack(spacing: 0) {
            HStack {
                Text("SAVED & FAVORITES (\(saved.count))")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textPrimary)
                Spacer()
                Button("Clear Unsaved") {
                    slStore.clearPremiseHistory(keepSavedAndFavorites: true)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(OmniTheme.textMuted)
                .pointingHandCursor()
            }
            .padding(12)
            .background(OmniTheme.bgDeep.opacity(0.32))

            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            if saved.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Text("No Saved Premises Yet")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(OmniTheme.textSecondary)
                    Text("Star or Save any premise card to keep it here and send to Structure Builder later.")
                        .font(.system(size: 10.5))
                        .foregroundColor(OmniTheme.textMuted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                    Spacer()
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(saved) { item in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 5) {
                                    Image(systemName: item.isFavorite ? "star.fill" : "bookmark.fill")
                                        .font(.system(size: 9.5))
                                        .foregroundColor(item.isFavorite ? OmniTheme.statusWarning : Color(hex: "#38BDF8"))
                                    Text(item.genreSlot)
                                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                        .foregroundColor(OmniTheme.textMuted)
                                        .lineLimit(1)
                                    Spacer()
                                    Button {
                                        slStore.deletePremiseRecord(item)
                                    } label: {
                                        OmniIcon(.trash, size: 10, color: OmniTheme.textMuted)
                                    }
                                    .buttonStyle(.plain)
                                }

                                Text(item.premiseText)
                                    .font(.system(size: 11))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .lineLimit(4)

                                HStack(spacing: 6) {
                                    Button("Load to Stage") {
                                        slStore.activePremises = [item] + slStore.activePremises.filter { $0.id != item.id }
                                    }
                                    .buttonStyle(.plain)
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundColor(OmniTheme.highlight)

                                    Spacer()

                                    Button("→ Structure") {
                                        slStore.sendPremiseToActiveProject(item)
                                        navState.selectSLTab(.brainstorm)
                                    }
                                    .buttonStyle(.plain)
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundColor(OmniTheme.statusSuccess)
                                }
                            }
                            .padding(9)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.5)))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))
                        }
                    }
                    .padding(10)
                }
            }
        }
    }

    private var savedAndFavoritedCount: Int {
        slStore.savedPremises.filter { !$0.isRejected && ($0.isSaved || $0.isFavorite) }.count
    }
}

private struct PremiseRouletteResultCard: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var slStore: SceneLabStore
    let record: SLPremiseRecord

    @State private var isEditingText: Bool = false
    @State private var textDraft: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(record.outputType.displayName.uppercased())
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(Color(hex: "#A855F7"))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color(hex: "#A855F7").opacity(0.15)))

                Text(record.genreSlot)
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(Color(hex: "#38BDF8"))

                Text(record.toneSlot)
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)

                Spacer()

                Text("Seed #\(String(record.seed % 100_000))")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundColor(OmniTheme.textMuted)

                Button {
                    slStore.togglePremiseFavorite(record)
                } label: {
                    Image(systemName: record.isFavorite ? "star.fill" : "star")
                        .font(.system(size: 12))
                        .foregroundColor(record.isFavorite ? OmniTheme.statusWarning : OmniTheme.textMuted)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }

            if isEditingText {
                TextEditor(text: $textDraft)
                    .font(.system(size: 12.5))
                    .foregroundColor(OmniTheme.textPrimary)
                    .scrollContentBackground(.hidden)
                    .frame(height: 74)
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.75)))
                Button("Save Edited Text") {
                    slStore.updatePremiseText(record, text: textDraft)
                    isEditingText = false
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 9)
                .padding(.vertical, 4.5)
                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
            } else {
                Text(record.premiseText)
                    .font(.system(size: 13))
                    .foregroundColor(OmniTheme.textPrimary)
                    .textSelection(.enabled)
            }

            // Lockable + Single-Slot Reroll Chips
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 6)], spacing: 6) {
                ForEach(SLPremiseSlot.allCases) { slot in
                    slotChip(slot)
                }
            }

            // Refinements Strip
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    chipButton("🎲 Reroll Unlocked") {
                        slStore.rerollPremise(record, onlySlot: nil)
                    }
                    ForEach(SLPremiseRefinement.allCases) { ref in
                        chipButton(ref.displayName) {
                            slStore.refinePremise(record, refinement: ref)
                        }
                    }
                }
            }

            Rectangle().fill(OmniTheme.borderSubtle.opacity(0.7)).frame(height: 1)

            // Result Management & Transfer Actions
            HStack(spacing: 8) {
                Button("Send to Structure Builder →") {
                    slStore.sendPremiseToActiveProject(record)
                    navState.selectSLTab(.brainstorm)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
                .pointingHandCursor()

                Button("New Project") {
                    slStore.createProjectFromPremise(record)
                    navState.selectSLTab(.brainstorm)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(OmniTheme.highlight)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.burgundy.opacity(0.32)))
                .pointingHandCursor()

                Button("Save") { slStore.savePremise(record) }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(OmniTheme.statusSuccess)
                    .pointingHandCursor()

                Button(isEditingText ? "Cancel Edit" : "Edit") {
                    textDraft = record.premiseText
                    isEditingText.toggle()
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(OmniTheme.textSecondary)
                .pointingHandCursor()

                Button("Copy") { slStore.copyPremiseToClipboard(record) }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(OmniTheme.textSecondary)
                    .pointingHandCursor()

                Menu("Export") {
                    Button("Markdown (.md)…") { slStore.exportPremise(record, format: "markdown") }
                    Button("Plain Text (.txt)…") { slStore.exportPremise(record, format: "txt") }
                    Button("JSON (.json)…") { slStore.exportPremise(record, format: "json") }
                }
                .menuStyle(.borderlessButton)
                .font(.system(size: 10.5))

                Spacer()

                Button("Reject") { slStore.rejectPremise(record) }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(OmniTheme.crimson)
                    .pointingHandCursor()
            }
        }
        .padding(13)
        .background(RoundedRectangle(cornerRadius: 12).fill(OmniTheme.bgDeep.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(OmniTheme.borderSubtle, lineWidth: 1))
    }

    private func slotChip(_ slot: SLPremiseSlot) -> some View {
        let locked = record.isLocked(slot)
        let val = record.value(for: slot)

        return HStack(spacing: 5) {
            Button {
                slStore.togglePremiseSlotLock(record, slot: slot)
            } label: {
                Image(systemName: locked ? "lock.fill" : "lock.open")
                    .font(.system(size: 9.5))
                    .foregroundColor(locked ? OmniTheme.statusWarning : OmniTheme.textMuted)
            }
            .buttonStyle(.plain)
            .help(locked ? "Unlock \(slot.displayName)" : "Lock \(slot.displayName)")

            Text("\(slot.displayName):")
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)

            Text(val)
                .font(.system(size: 10.5))
                .foregroundColor(OmniTheme.textPrimary)
                .lineLimit(1)

            Spacer(minLength: 2)

            if !locked {
                Button {
                    slStore.rerollPremise(record, onlySlot: slot)
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 9))
                        .foregroundColor(OmniTheme.highlight)
                }
                .buttonStyle(.plain)
                .help("Reroll only \(slot.displayName)")
            }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4.5)
        .background(RoundedRectangle(cornerRadius: 6).fill(locked ? OmniTheme.statusWarning.opacity(0.10) : OmniTheme.bgCard.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(locked ? OmniTheme.statusWarning.opacity(0.45) : OmniTheme.borderSubtle.opacity(0.75), lineWidth: 0.7))
    }

    private func chipButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(label, action: action)
            .buttonStyle(.plain)
            .font(.system(size: 10, weight: .semibold))
            .foregroundColor(OmniTheme.textSecondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.7)))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.7))
            .pointingHandCursor()
    }
}
