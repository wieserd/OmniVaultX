import SwiftUI
import AppKit

public enum OmniTheme {
    // Exact User Palette
    public static let obsidian = Color(red: 0x10 / 255.0, green: 0x0D / 255.0, blue: 0x10 / 255.0)   // #100D10
    public static let graphite = Color(red: 0x21 / 255.0, green: 0x15 / 255.0, blue: 0x1A / 255.0)   // #21151A
    public static let burgundy = Color(red: 0x50 / 255.0, green: 0x15 / 255.0, blue: 0x22 / 255.0)   // #501522
    public static let crimson  = Color(red: 0xA5 / 255.0, green: 0x23 / 255.0, blue: 0x38 / 255.0)   // #A52338
    public static let highlight = Color(red: 0xF0 / 255.0, green: 0x44 / 255.0, blue: 0x55 / 255.0) // #F04455

    // Functional Theme Tokens (No Blue)
    public static let bgDeep = obsidian
    public static let bgSurface = graphite
    public static let bgGlass = Color(red: 0x21 / 255.0, green: 0x15 / 255.0, blue: 0x1A / 255.0).opacity(0.65)
    public static let bgGlassHover = Color(red: 0x50 / 255.0, green: 0x15 / 255.0, blue: 0x22 / 255.0).opacity(0.70)

    // Dark Industrial / Crimson Design System tokens (SRS 13.1)
    public static let bgMain = obsidian                                                                // #100D10
    public static let bgSecondary = Color(red: 0x19 / 255.0, green: 0x14 / 255.0, blue: 0x18 / 255.0) // #191418
    public static let bgCard = Color(red: 0x21 / 255.0, green: 0x19 / 255.0, blue: 0x1E / 255.0)      // #21191E
    public static let borderSubtle = Color(red: 0x38 / 255.0, green: 0x25 / 255.0, blue: 0x2C / 255.0) // #38252C
    public static let accentPrimary = Color(red: 0xC5 / 255.0, green: 0x2E / 255.0, blue: 0x43 / 255.0) // #C52E43
    public static let accentSecondary = Color(red: 0x85 / 255.0, green: 0x20 / 255.0, blue: 0x33 / 255.0) // #852033
    public static let textPrimary = Color(red: 0xF1 / 255.0, green: 0xE9 / 255.0, blue: 0xEB / 255.0)    // #F1E9EB
    public static let textSecondary = Color(red: 0xA9 / 255.0, green: 0x9B / 255.0, blue: 0xA0 / 255.0)  // #A99BA0
    public static let textMuted = Color(red: 0x74 / 255.0, green: 0x67 / 255.0, blue: 0x6D / 255.0)      // #74676D

    // Red Accents & Highlights
    public static let redPrimary = highlight
    public static let redDim = highlight.opacity(0.20)
    public static let redGlow = highlight.opacity(0.45)
    public static let redSecondary = crimson
    public static let accentRed = crimson

    // Status Colors (Warm / Blood / Fire / Gold)
    public static let statusSuccess = Color(red: 0.15, green: 0.85, blue: 0.45) // emerald for online/success
    public static let statusWarning = Color(red: 1.0, green: 0.65, blue: 0.15)  // amber
    public static let accentTeal = Color(red: 0.20, green: 0.85, blue: 0.80)     // cyber teal for candidate viewport

    // Aliases
    public static let danger = crimson
    public static let warning = statusWarning
    public static let success = statusSuccess
    public static let surfaceDark = bgCard

    // Gradients
    public static let redGradient = LinearGradient(
        colors: [highlight, crimson],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static let burgundyCrimsonGradient = LinearGradient(
        colors: [crimson, burgundy],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static let glassBorderGradient = LinearGradient(
        colors: [
            Color.white.opacity(0.20),
            highlight.opacity(0.25),
            burgundy.opacity(0.15),
            Color.white.opacity(0.03)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static let activeBorderGradient = LinearGradient(
        colors: [highlight, crimson],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

// MARK: - Native AppKit Vibrancy Visual Effect
public struct VisualEffectView: NSViewRepresentable {
    public var material: NSVisualEffectView.Material = .hudWindow
    public var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    public var state: NSVisualEffectView.State = .active

    public init(
        material: NSVisualEffectView.Material = .hudWindow,
        blendingMode: NSVisualEffectView.BlendingMode = .behindWindow,
        state: NSVisualEffectView.State = .active
    ) {
        self.material = material
        self.blendingMode = blendingMode
        self.state = state
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        return view
    }

    public func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = state
    }
}

// MARK: - Red Glassmorphic Card ViewModifier
public struct GlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 12
    var isSelected: Bool = false
    var isHovered: Bool = false

    public func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(isHovered ? OmniTheme.bgGlassHover : OmniTheme.bgGlass)
                    .background(
                        VisualEffectView(material: .popover, blendingMode: .withinWindow)
                            .cornerRadius(cornerRadius)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(
                        isSelected ? OmniTheme.activeBorderGradient : OmniTheme.glassBorderGradient,
                        lineWidth: isSelected ? 1.8 : 1.0
                    )
            )
            .shadow(
                color: isSelected ? OmniTheme.highlight.opacity(0.35) : (isHovered ? OmniTheme.crimson.opacity(0.35) : Color.black.opacity(0.3)),
                radius: isSelected ? 12 : (isHovered ? 8 : 4),
                x: 0,
                y: isHovered ? 4 : 2
            )
    }
}

// MARK: - Floating Obsidian Glass Panel ViewModifier
/// Layered frosted Red Obsidian Glass surface for macro layout regions.
public struct ObsidianGlassPanelModifier: ViewModifier {
    var cornerRadius: CGFloat = 16
    var fillOpacity: Double = 0.64

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                ZStack {
                    shape
                        .fill(.ultraThinMaterial)
                    shape
                        .fill(OmniTheme.graphite.opacity(fillOpacity))
                    shape
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.05),
                                    Color.clear,
                                    OmniTheme.burgundy.opacity(0.10)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            }
            .clipShape(shape)
            .overlay(
                shape
                    .stroke(OmniTheme.glassBorderGradient, lineWidth: 1.0)
            )
            .shadow(color: Color.black.opacity(0.45), radius: 14, x: 0, y: 6)
    }
}

public extension View {
    func glassCard(cornerRadius: CGFloat = 12, isSelected: Bool = false, isHovered: Bool = false) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius, isSelected: isSelected, isHovered: isHovered))
    }

    func obsidianGlassPanel(cornerRadius: CGFloat = 16, fillOpacity: Double = 0.64) -> some View {
        modifier(ObsidianGlassPanelModifier(cornerRadius: cornerRadius, fillOpacity: fillOpacity))
    }

    func cyberGlow(color: Color = OmniTheme.highlight, radius: CGFloat = 8, opacity: Double = 0.45) -> some View {
        self.shadow(color: color.opacity(opacity), radius: radius)
    }

    func pointingHandCursor() -> some View {
        self.onHover { isHovered in
            if isHovered {
                NSCursor.pointingHand.push()
            } else {
                NSCursor.pop()
            }
        }
    }
}

public extension Color {
    init(hex: String) {
        let clean = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: clean).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch clean.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: Double(a) / 255.0
        )
    }
}
