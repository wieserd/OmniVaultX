import SwiftUI
import Foundation

/// Persists collapsed / expanded card IDs across views in UserDefaults.
public final class OmniCardCollapseStore: ObservableObject {
    public static let shared = OmniCardCollapseStore()

    private static let storageKey = "OmniVaultX.collapsedCardIds.v1"

    @Published public private(set) var collapsedIds: Set<String>

    private init() {
        let saved = UserDefaults.standard.stringArray(forKey: Self.storageKey) ?? []
        self.collapsedIds = Set(saved)
    }

    /// Produces a stable collapse key by stripping trailing dynamic parenthetical counts/tags like " (3/7)".
    public static func normalizedId(prefix: String, title: String) -> String {
        let stripped = title.components(separatedBy: " (").first ?? title
        let cleaned = stripped
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "_")
        return "\(prefix).\(cleaned)"
    }

    public func isExpanded(id: String, defaultExpanded: Bool) -> Bool {
        if defaultExpanded {
            return !collapsedIds.contains(id)
        } else {
            return collapsedIds.contains("__expanded__:\(id)")
        }
    }

    public func toggle(id: String, defaultExpanded: Bool) {
        if defaultExpanded {
            if collapsedIds.contains(id) {
                collapsedIds.remove(id)
            } else {
                collapsedIds.insert(id)
            }
        } else {
            let key = "__expanded__:\(id)"
            if collapsedIds.contains(key) {
                collapsedIds.remove(key)
            } else {
                collapsedIds.insert(key)
            }
        }
        UserDefaults.standard.set(Array(collapsedIds), forKey: Self.storageKey)
    }
}

/// Shared collapsible Obsidian Glass card container used across OmniVaultX.
/// Clicking either the chevron arrow or anywhere across the card title/header toggles collapse state,
/// while optional trailing controls remain independently interactive.
public struct OmniCollapsibleCard<Trailing: View, Content: View>: View {
    let id: String
    let title: String
    let icon: OmniIcon.IconType?
    let iconColor: Color
    let iconSize: CGFloat
    let subtitle: String?
    let defaultExpanded: Bool
    let padding: CGFloat
    let cornerRadius: CGFloat
    let fillOpacity: Double
    let borderColor: Color
    let borderWidth: CGFloat
    let titleFontSize: CGFloat
    let titleColor: Color
    let headerSpacing: CGFloat
    @ViewBuilder let trailing: () -> Trailing
    @ViewBuilder let content: () -> Content

    @ObservedObject private var collapseStore = OmniCardCollapseStore.shared
    @State private var isHeaderHovered: Bool = false

    public init(
        id: String,
        title: String,
        icon: OmniIcon.IconType? = nil,
        iconColor: Color = OmniTheme.textSecondary,
        iconSize: CGFloat = 12,
        subtitle: String? = nil,
        defaultExpanded: Bool = true,
        padding: CGFloat = 14,
        cornerRadius: CGFloat = 14,
        fillOpacity: Double = 0.50,
        borderColor: Color = OmniTheme.borderSubtle,
        borderWidth: CGFloat = 1.0,
        titleFontSize: CGFloat = 10,
        titleColor: Color = OmniTheme.textSecondary,
        headerSpacing: CGFloat = 12,
        @ViewBuilder trailing: @escaping () -> Trailing,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.id = id
        self.title = title
        self.icon = icon
        self.iconColor = iconColor
        self.iconSize = iconSize
        self.subtitle = subtitle
        self.defaultExpanded = defaultExpanded
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.fillOpacity = fillOpacity
        self.borderColor = borderColor
        self.borderWidth = borderWidth
        self.titleFontSize = titleFontSize
        self.titleColor = titleColor
        self.headerSpacing = headerSpacing
        self.trailing = trailing
        self.content = content
    }

    public var body: some View {
        let isExpanded = collapseStore.isExpanded(id: id, defaultExpanded: defaultExpanded)

        VStack(alignment: .leading, spacing: isExpanded ? headerSpacing : 0) {
            HStack(spacing: 8) {
                Button {
                    withAnimation(.smooth(duration: 0.18)) {
                        collapseStore.toggle(id: id, defaultExpanded: defaultExpanded)
                    }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(isHeaderHovered ? OmniTheme.highlight : OmniTheme.textMuted)
                            .frame(width: 11)

                        if let icon {
                            OmniIcon(icon, size: iconSize, color: iconColor)
                        }

                        Text(title)
                            .font(.system(size: titleFontSize, weight: .bold, design: .monospaced))
                            .tracking(1.3)
                            .foregroundColor(isHeaderHovered ? OmniTheme.textPrimary : titleColor)
                            .lineLimit(1)

                        Spacer(minLength: 6)

                        if let subtitle {
                            Text(subtitle)
                                .font(.system(size: 10))
                                .foregroundColor(OmniTheme.textMuted)
                                .lineLimit(1)
                        }
                    }
                    .padding(.vertical, 2)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    withAnimation(.smooth(duration: 0.12)) {
                        isHeaderHovered = hovering
                    }
                }
                .pointingHandCursor()
                .help(isExpanded ? "Click title to collapse" : "Click title to expand")

                trailing()
            }

            if isExpanded {
                content()
            }
        }
        .padding(padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(OmniTheme.bgDeep.opacity(fillOpacity))
        )
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(borderColor, lineWidth: borderWidth)
        )
    }
}

public extension OmniCollapsibleCard where Trailing == EmptyView {
    init(
        id: String,
        title: String,
        icon: OmniIcon.IconType? = nil,
        iconColor: Color = OmniTheme.textSecondary,
        iconSize: CGFloat = 12,
        subtitle: String? = nil,
        defaultExpanded: Bool = true,
        padding: CGFloat = 14,
        cornerRadius: CGFloat = 14,
        fillOpacity: Double = 0.50,
        borderColor: Color = OmniTheme.borderSubtle,
        borderWidth: CGFloat = 1.0,
        titleFontSize: CGFloat = 10,
        titleColor: Color = OmniTheme.textSecondary,
        headerSpacing: CGFloat = 12,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(
            id: id,
            title: title,
            icon: icon,
            iconColor: iconColor,
            iconSize: iconSize,
            subtitle: subtitle,
            defaultExpanded: defaultExpanded,
            padding: padding,
            cornerRadius: cornerRadius,
            fillOpacity: fillOpacity,
            borderColor: borderColor,
            borderWidth: borderWidth,
            titleFontSize: titleFontSize,
            titleColor: titleColor,
            headerSpacing: headerSpacing,
            trailing: { EmptyView() },
            content: content
        )
    }
}
