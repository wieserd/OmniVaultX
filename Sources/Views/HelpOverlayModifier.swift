import SwiftUI
import AppKit
import QuartzCore

// MARK: - 500ms Hover Help Overlay Controller & Modifier

@MainActor
public final class HelpOverlayController {
    public static let shared = HelpOverlayController()

    private var panel: NSPanel?
    private var hostingView: NSHostingView<AnyView>?
    private var pendingTask: Task<Void, Never>?
    private weak var activeAnchor: NSView?
    private var activeToken: UUID?
    private var eventMonitor: Any?
    private var resignObserver: NSObjectProtocol?

    private init() {
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .scrollWheel]) { event in
            Task { @MainActor in
                HelpOverlayController.shared.hide()
            }
            return event
        }
        resignObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in
                HelpOverlayController.shared.hide()
            }
        }
    }

    public func scheduleShow(
        anchor: NSView?,
        title: String,
        detail: String,
        systemImage: String?,
        delayMilliseconds: UInt64 = 500
    ) {
        guard let anchor else { return }

        pendingTask?.cancel()
        pendingTask = nil

        if activeAnchor !== anchor {
            panel?.orderOut(nil)
        }

        let token = UUID()
        activeToken = token
        activeAnchor = anchor

        pendingTask = Task { @MainActor [weak self, weak anchor] in
            if delayMilliseconds > 0 {
                try? await Task.sleep(nanoseconds: delayMilliseconds * 1_000_000)
            }
            guard !Task.isCancelled,
                  let self,
                  self.activeToken == token,
                  let anchor,
                  let window = anchor.window,
                  NSApp.isActive,
                  window.isVisible,
                  window.isKeyWindow else {
                return
            }

            let rectInWindow = anchor.convert(anchor.bounds, to: nil)
            let anchorScreenRect = window.convertToScreen(rectInWindow)
            let screen = window.screen ?? NSScreen.main

            self.presentPanel(
                anchorScreenRect: anchorScreenRect,
                screen: screen,
                title: title,
                detail: detail,
                systemImage: systemImage
            )
        }
    }

    public func cancel(for anchor: NSView?) {
        if let anchor, let active = activeAnchor, active !== anchor {
            return
        }
        pendingTask?.cancel()
        pendingTask = nil
        activeToken = nil
        activeAnchor = nil
        panel?.orderOut(nil)
    }

    public func hide() {
        cancel(for: nil)
    }

    private func ensurePanel() -> (NSPanel, NSHostingView<AnyView>) {
        if let panel, let hostingView {
            return (panel, hostingView)
        }

        let newPanel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        newPanel.isOpaque = false
        newPanel.backgroundColor = .clear
        newPanel.hasShadow = false
        newPanel.ignoresMouseEvents = true
        newPanel.level = .popUpMenu
        newPanel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
        newPanel.isReleasedWhenClosed = false

        let host = NSHostingView(rootView: AnyView(EmptyView()))
        newPanel.contentView = host

        self.panel = newPanel
        self.hostingView = host
        return (newPanel, host)
    }

    private func presentPanel(
        anchorScreenRect: NSRect,
        screen: NSScreen?,
        title: String,
        detail: String,
        systemImage: String?
    ) {
        let (panel, hosting) = ensurePanel()
        let shadowPadding: CGFloat = 12

        let content = AnyView(
            HelpOverlayBubbleView(
                title: title,
                detail: detail,
                systemImage: systemImage,
                outerPadding: shadowPadding
            )
        )
        hosting.rootView = content
        hosting.layoutSubtreeIfNeeded()

        let size = hosting.fittingSize
        guard size.width > 1, size.height > 1 else { return }
        hosting.frame = NSRect(origin: .zero, size: size)

        let visibleFrame = screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let bubbleHeight = size.height - (shadowPadding * 2)

        // Default placement: 4pt above the hovered button
        var originY = anchorScreenRect.maxY + 4 - shadowPadding
        let bubbleTop = originY + size.height - shadowPadding
        if bubbleTop > visibleFrame.maxY - 6 {
            // Flip cleanly below the hovered button if near top edge
            originY = anchorScreenRect.minY - 4 - bubbleHeight - shadowPadding
        }
        originY = max(visibleFrame.minY + 4 - shadowPadding, min(originY, visibleFrame.maxY - size.height + shadowPadding - 4))

        var originX = anchorScreenRect.midX - (size.width / 2.0)
        let minX = visibleFrame.minX + 6 - shadowPadding
        let maxX = visibleFrame.maxX - 6 - size.width + shadowPadding
        originX = max(minX, min(originX, maxX))

        panel.setFrame(NSRect(x: originX, y: originY, width: size.width, height: size.height), display: true)
        panel.alphaValue = 0
        panel.orderFront(nil)

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.13
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1.0
        }
    }
}

// MARK: - Styled Help Overlay Bubble

private struct HelpOverlayBubbleView: View {
    let title: String
    let detail: String
    let systemImage: String?
    let outerPadding: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                if let systemImage, !systemImage.isEmpty {
                    Image(systemName: systemImage)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(OmniTheme.highlight)
                }
                Text(title)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(OmniTheme.textPrimary)
                    .lineLimit(1)
            }

            if !detail.isEmpty {
                Text(detail)
                    .font(.system(size: 10.5, weight: .regular))
                    .foregroundColor(OmniTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
            }
        }
        .frame(maxWidth: 225, alignment: .leading)
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(OmniTheme.bgDeep.opacity(0.96))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(OmniTheme.highlight.opacity(0.55), lineWidth: 1.0)
        )
        .shadow(color: Color.black.opacity(0.55), radius: 10, y: 4)
        .padding(outerPadding)
    }
}

// MARK: - Passthrough NSView Anchor & Modifier

private final class WeakNSViewBox {
    weak var view: NSView?
}

private final class PassthroughAnchorNSView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}

private struct HelpOverlayAnchorRepresentable: NSViewRepresentable {
    let onResolve: (NSView) -> Void

    func makeNSView(context: Context) -> PassthroughAnchorNSView {
        let view = PassthroughAnchorNSView()
        onResolve(view)
        return view
    }

    func updateNSView(_ nsView: PassthroughAnchorNSView, context: Context) {
        onResolve(nsView)
    }
}

public struct OmniHelpOverlayModifier: ViewModifier {
    let title: String
    let detail: String
    let systemImage: String?
    let delayMilliseconds: UInt64

    @State private var anchorBox = WeakNSViewBox()

    public func body(content: Content) -> some View {
        content
            .background(
                HelpOverlayAnchorRepresentable { view in
                    anchorBox.view = view
                }
            )
            .onHover { hovering in
                if hovering {
                    HelpOverlayController.shared.scheduleShow(
                        anchor: anchorBox.view,
                        title: title,
                        detail: detail,
                        systemImage: systemImage,
                        delayMilliseconds: delayMilliseconds
                    )
                } else {
                    HelpOverlayController.shared.cancel(for: anchorBox.view)
                }
            }
            .onDisappear {
                HelpOverlayController.shared.cancel(for: anchorBox.view)
            }
    }
}

extension View {
    public func omniHelpOverlay(
        title: String,
        detail: String,
        systemImage: String? = nil,
        delayMilliseconds: UInt64 = 500
    ) -> some View {
        modifier(
            OmniHelpOverlayModifier(
                title: title,
                detail: detail,
                systemImage: systemImage,
                delayMilliseconds: delayMilliseconds
            )
        )
    }
}
