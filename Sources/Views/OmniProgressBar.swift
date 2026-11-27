import SwiftUI

/// Unified emerald-green progress bar matching the Finish Workbench design across all OmniVaultX studios.
/// Warnings, blockers, and shortfalls are always surfaced as separate badges rather than recoloring the bar.
public struct OmniProgressBar: View {
    public let progress: Double
    public var height: CGFloat
    public var cornerRadius: CGFloat

    public init(
        progress: Double,
        height: CGFloat = 6,
        cornerRadius: CGFloat = 4
    ) {
        self.progress = min(1.0, max(0.0, progress.isFinite ? progress : 0.0))
        self.height = height
        self.cornerRadius = cornerRadius
    }

    public var body: some View {
        GeometryReader { geo in
            let fillWidth: CGFloat = {
                guard progress > 0, geo.size.width > 0 else { return 0 }
                return min(geo.size.width, max(4, geo.size.width * CGFloat(progress)))
            }()

            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(OmniTheme.bgDeep.opacity(0.78))
                if fillWidth > 0 {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(OmniTheme.statusSuccess)
                        .frame(width: fillWidth)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(OmniTheme.borderSubtle.opacity(0.45), lineWidth: 0.6)
            )
        }
        .frame(height: height)
    }
}
