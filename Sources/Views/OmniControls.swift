import SwiftUI
import AppKit

// MARK: - Safe Hover Pointing-Hand Cursor Modifier

private struct OmniSafeHoverCursorModifier: ViewModifier {
    let active: Bool
    @State private var cursorPushed: Bool = false

    func body(content: Content) -> some View {
        content
            .onHover { hovering in
                updateCursor(hovering && active)
            }
            .onChange(of: active) { _, newActive in
                if !newActive {
                    updateCursor(false)
                }
            }
            .onDisappear {
                updateCursor(false)
            }
    }

    private func updateCursor(_ shouldPush: Bool) {
        if shouldPush, !cursorPushed {
            NSCursor.pointingHand.push()
            cursorPushed = true
        } else if !shouldPush, cursorPushed {
            NSCursor.pop()
            cursorPushed = false
        }
    }
}

private extension View {
    func omniSafeHoverCursor(active: Bool = true) -> some View {
        modifier(OmniSafeHoverCursorModifier(active: active))
    }
}

// MARK: - OmniSegmentedPicker

public struct OmniSegmentedOption<Value: Hashable>: Identifiable {
    public let value: Value
    public let label: String

    public var id: Value { value }

    public init(_ value: Value, label: String) {
        self.value = value
        self.label = label
    }
}

public struct OmniSegmentedPicker<Value: Hashable>: View {
    @Binding public var selection: Value
    public let options: [OmniSegmentedOption<Value>]
    public var fontSize: CGFloat
    public var compact: Bool

    @Environment(\.isEnabled) private var isEnabled
    @State private var hoveredValue: Value? = nil

    public init(
        selection: Binding<Value>,
        options: [OmniSegmentedOption<Value>],
        fontSize: CGFloat = 11,
        compact: Bool = false
    ) {
        self._selection = selection
        self.options = options
        self.fontSize = fontSize
        self.compact = compact
    }

    public init(
        selection: Binding<Value>,
        options: [(Value, String)],
        fontSize: CGFloat = 11,
        compact: Bool = false
    ) {
        self._selection = selection
        self.options = options.map { OmniSegmentedOption($0.0, label: $0.1) }
        self.fontSize = fontSize
        self.compact = compact
    }

    public var body: some View {
        let trackShape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        let segmentShape = RoundedRectangle(cornerRadius: 6, style: .continuous)

        HStack(spacing: 3) {
            ForEach(options) { option in
                let isSelected = selection == option.value
                let isHovered = hoveredValue == option.value && isEnabled

                Button {
                    withAnimation(.easeInOut(duration: 0.14)) {
                        selection = option.value
                    }
                } label: {
                    Text(option.label)
                        .font(.system(size: fontSize, weight: isSelected ? .bold : .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .foregroundColor(
                            isSelected ? .white : (isHovered ? OmniTheme.textPrimary : OmniTheme.textSecondary)
                        )
                        .padding(.horizontal, compact ? 8 : 11)
                        .padding(.vertical, compact ? 4 : 6)
                        .frame(maxWidth: .infinity)
                        .background {
                            if isSelected {
                                segmentShape
                                    .fill(OmniTheme.burgundyCrimsonGradient)
                                    .overlay(
                                        segmentShape.stroke(OmniTheme.highlight.opacity(0.55), lineWidth: 0.9)
                                    )
                                    .shadow(color: OmniTheme.crimson.opacity(0.28), radius: 4, x: 0, y: 1)
                            } else if isHovered {
                                segmentShape.fill(OmniTheme.bgCard.opacity(0.75))
                            } else {
                                Color.clear
                            }
                        }
                        .contentShape(segmentShape)
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    hoveredValue = hovering ? option.value : (hoveredValue == option.value ? nil : hoveredValue)
                }
                .omniSafeHoverCursor(active: isEnabled)
            }
        }
        .padding(3)
        .background(trackShape.fill(OmniTheme.bgDeep.opacity(0.82)))
        .overlay(trackShape.stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
        .opacity(isEnabled ? 1.0 : 0.55)
        .onChange(of: isEnabled) { _, enabled in
            if !enabled {
                hoveredValue = nil
            }
        }
    }
}

// MARK: - OmniDropdownMenu

public struct OmniDropdownOption<Value: Hashable>: Identifiable {
    public let value: Value
    public let label: String

    public var id: Value { value }

    public init(_ value: Value, label: String) {
        self.value = value
        self.label = label
    }
}

public struct OmniDropdownMenu<Value: Hashable>: View {
    @Binding public var selection: Value
    public let options: [OmniDropdownOption<Value>]
    public var placeholder: String
    public var fontSize: CGFloat
    public var fullWidth: Bool

    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered: Bool = false

    public init(
        selection: Binding<Value>,
        options: [OmniDropdownOption<Value>],
        placeholder: String = "Select…",
        fontSize: CGFloat = 11.5,
        fullWidth: Bool = true
    ) {
        self._selection = selection
        self.options = options
        self.placeholder = placeholder
        self.fontSize = fontSize
        self.fullWidth = fullWidth
    }

    public init(
        selection: Binding<Value>,
        options: [(Value, String)],
        placeholder: String = "Select…",
        fontSize: CGFloat = 11.5,
        fullWidth: Bool = true
    ) {
        self._selection = selection
        self.options = options.map { OmniDropdownOption($0.0, label: $0.1) }
        self.placeholder = placeholder
        self.fontSize = fontSize
        self.fullWidth = fullWidth
    }

    private var selectedLabel: String {
        options.first(where: { $0.value == selection })?.label ?? placeholder
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)

        Menu {
            ForEach(options) { option in
                Button {
                    selection = option.value
                } label: {
                    HStack {
                        Text(option.label)
                        if option.value == selection {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(selectedLabel)
                    .font(.system(size: fontSize, weight: .semibold))
                    .foregroundColor(isEnabled ? OmniTheme.textPrimary : OmniTheme.textMuted)
                    .lineLimit(1)
                    .truncationMode(.tail)

                if fullWidth {
                    Spacer(minLength: 6)
                }

                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(isHovered && isEnabled ? OmniTheme.highlight : OmniTheme.textSecondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: fullWidth ? .infinity : nil, alignment: .leading)
            .background(
                shape.fill(isHovered && isEnabled ? OmniTheme.bgCard.opacity(0.95) : OmniTheme.bgDeep.opacity(0.75))
            )
            .overlay(
                shape.stroke(
                    isHovered && isEnabled ? OmniTheme.highlight.opacity(0.55) : OmniTheme.borderSubtle,
                    lineWidth: 0.9
                )
            )
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .opacity(isEnabled ? 1.0 : 0.55)
        .onHover { hovering in
            isHovered = hovering
        }
        .omniSafeHoverCursor(active: isEnabled)
    }
}

// MARK: - OmniStepper

public struct OmniStepper: View {
    private let displayText: String?
    private let valueMinWidth: CGFloat
    private let canDecrement: Bool
    private let canIncrement: Bool
    private let decrementAction: () -> Void
    private let incrementAction: () -> Void

    @Environment(\.isEnabled) private var isEnabled
    @State private var minusHovered: Bool = false
    @State private var plusHovered: Bool = false

    public init(
        value: Binding<Int>,
        in range: ClosedRange<Int>,
        step: Int = 1,
        showsValue: Bool = false,
        valueText: String? = nil,
        valueMinWidth: CGFloat = 34
    ) {
        let cur = value.wrappedValue
        self.displayText = valueText ?? (showsValue ? "\(cur)" : nil)
        self.valueMinWidth = valueMinWidth
        self.canDecrement = cur > range.lowerBound
        self.canIncrement = cur < range.upperBound
        self.decrementAction = {
            value.wrappedValue = max(range.lowerBound, cur - step)
        }
        self.incrementAction = {
            value.wrappedValue = min(range.upperBound, cur + step)
        }
    }

    public init(
        value: Binding<Double>,
        in range: ClosedRange<Double>,
        step: Double = 1.0,
        showsValue: Bool = false,
        valueText: String? = nil,
        valueMinWidth: CGFloat = 40
    ) {
        let cur = value.wrappedValue
        self.displayText = valueText ?? (showsValue ? PublishPlannerEngine.formatNumber(cur) : nil)
        self.valueMinWidth = valueMinWidth
        self.canDecrement = cur > range.lowerBound + 1e-9
        self.canIncrement = cur < range.upperBound - 1e-9
        self.decrementAction = {
            let rounded = ((cur - step) * 10_000.0).rounded() / 10_000.0
            value.wrappedValue = min(range.upperBound, max(range.lowerBound, rounded))
        }
        self.incrementAction = {
            let rounded = ((cur + step) * 10_000.0).rounded() / 10_000.0
            value.wrappedValue = min(range.upperBound, max(range.lowerBound, rounded))
        }
    }

    public var body: some View {
        let containerShape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        let minusActive = canDecrement && isEnabled
        let plusActive = canIncrement && isEnabled

        HStack(spacing: 0) {
            Button(action: decrementAction) {
                Image(systemName: "minus")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundColor(
                        minusActive
                            ? (minusHovered ? OmniTheme.highlight : OmniTheme.textPrimary)
                            : OmniTheme.textMuted.opacity(0.3)
                    )
                    .frame(width: 26, height: 24)
                    .background(minusHovered && minusActive ? OmniTheme.burgundy.opacity(0.7) : Color.clear)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!minusActive)
            .onHover { minusHovered = $0 }
            .omniSafeHoverCursor(active: minusActive)

            Rectangle()
                .fill(OmniTheme.borderSubtle)
                .frame(width: 0.8, height: 16)

            if let displayText {
                Text(displayText)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(.horizontal, 7)
                    .frame(minWidth: valueMinWidth)

                Rectangle()
                    .fill(OmniTheme.borderSubtle)
                    .frame(width: 0.8, height: 16)
            }

            Button(action: incrementAction) {
                Image(systemName: "plus")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundColor(
                        plusActive
                            ? (plusHovered ? OmniTheme.highlight : OmniTheme.textPrimary)
                            : OmniTheme.textMuted.opacity(0.3)
                    )
                    .frame(width: 26, height: 24)
                    .background(plusHovered && plusActive ? OmniTheme.burgundy.opacity(0.7) : Color.clear)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!plusActive)
            .onHover { plusHovered = $0 }
            .omniSafeHoverCursor(active: plusActive)
        }
        .background(containerShape.fill(OmniTheme.bgDeep.opacity(0.82)))
        .clipShape(containerShape)
        .overlay(containerShape.stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
        .fixedSize()
        .opacity(isEnabled ? 1.0 : 0.55)
    }
}

// MARK: - OmniDatePicker

public struct OmniDatePicker: View {
    @Binding public var selection: Date

    @Environment(\.isEnabled) private var isEnabled
    @State private var showPopover: Bool = false
    @State private var isHovered: Bool = false

    public init(selection: Binding<Date>) {
        self._selection = selection
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        let activeBorder = (isHovered || showPopover) && isEnabled

        Button {
            showPopover.toggle()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "calendar")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(OmniTheme.highlight)

                Text(OmniFormatters.mediumDate(selection))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(OmniTheme.textPrimary)

                Image(systemName: "chevron.down")
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundColor(activeBorder ? OmniTheme.highlight : OmniTheme.textSecondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5.5)
            .background(
                shape.fill(activeBorder ? OmniTheme.bgCard.opacity(0.95) : OmniTheme.bgDeep.opacity(0.75))
            )
            .overlay(
                shape.stroke(activeBorder ? OmniTheme.highlight.opacity(0.55) : OmniTheme.borderSubtle, lineWidth: 0.9)
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .omniSafeHoverCursor(active: isEnabled)
        .opacity(isEnabled ? 1.0 : 0.55)
        .popover(isPresented: $showPopover, arrowEdge: .bottom) {
            VStack(spacing: 10) {
                DatePicker("", selection: $selection, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .tint(OmniTheme.highlight)

                HStack {
                    Button("Today") {
                        selection = Date()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(OmniTheme.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.8)))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                    .omniSafeHoverCursor()

                    Spacer()

                    Button("Done") {
                        showPopover = false
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
                    .omniSafeHoverCursor()
                }
            }
            .padding(12)
            .background(OmniTheme.obsidian)
            .preferredColorScheme(.dark)
        }
    }
}
