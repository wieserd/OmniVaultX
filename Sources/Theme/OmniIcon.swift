import SwiftUI

/// Lucide-inspired lightweight vector iconography for OmniVaultX
public struct OmniIcon: View {
    public enum IconType: Sendable {
        case vault
        case grid
        case characters
        case projects
        case scenes
        case prompts
        case checklist
        case template
        case tag
        case settings
        case scan
        case search
        case folder
        case plus
        case refresh
        case externalLink
        case zoomIn
        case zoomOut
        case check
        case copy
        case cpu
        case hash
        case shield
        case sparkle
        case file
        case photo
        case inbox
        case slicer
        case storyboard
        case terminal
        case tree
        case storyTemplate
        case scriptStudio
        case loreLedger
        case timelineStudio
        case trash
        case help
        case cover

        var sfSymbolName: String {
            switch self {
            case .vault: return "shippingbox.fill"
            case .grid: return "square.grid.2x2"
            case .characters: return "person.crop.rectangle.stack"
            case .projects: return "book.closed"
            case .scenes: return "film.stack"
            case .prompts: return "sparkles.rectangle.stack"
            case .checklist: return "checklist.checked"
            case .template: return "doc.badge.gearshape"
            case .tag: return "tag"
            case .settings: return "slider.horizontal.3"
            case .scan: return "viewfinder"
            case .search: return "magnifyingglass"
            case .folder: return "folder"
            case .plus: return "plus"
            case .refresh: return "arrow.triangle.2.circlepath"
            case .externalLink: return "arrow.up.right.square"
            case .zoomIn: return "plus.magnifyingglass"
            case .zoomOut: return "minus.magnifyingglass"
            case .check: return "checkmark"
            case .copy: return "doc.on.doc"
            case .cpu: return "cpu"
            case .hash: return "number"
            case .shield: return "shield.lefthalf.filled"
            case .sparkle: return "sparkles"
            case .file: return "doc.fill"
            case .photo: return "photo.fill"
            case .inbox: return "tray.and.arrow.down.fill"
            case .slicer: return "scissors"
            case .storyboard: return "square.grid.3x2"
            case .terminal: return "terminal"
            case .tree: return "list.bullet.indent"
            case .storyTemplate: return "square.grid.3x3.topleft.filled"
            case .scriptStudio: return "doc.text.below.ecg.fill"
            case .loreLedger: return "sparkles.rectangle.stack"
            case .timelineStudio: return "clock.arrow.2.circlepath"
            case .trash: return "trash"
            case .help: return "questionmark.circle"
            case .cover: return "book.pages"
            }
        }
    }

    let type: IconType
    var size: CGFloat = 16
    var color: Color = OmniTheme.highlight
    var hasGlow: Bool = false

    public init(_ type: IconType, size: CGFloat = 16, color: Color = OmniTheme.highlight, hasGlow: Bool = false) {
        self.type = type
        self.size = size
        self.color = color
        self.hasGlow = hasGlow
    }

    public var body: some View {
        Image(systemName: type.sfSymbolName)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .foregroundColor(color)
            .shadow(color: hasGlow ? color.opacity(0.6) : .clear, radius: hasGlow ? 6 : 0)
    }
}
