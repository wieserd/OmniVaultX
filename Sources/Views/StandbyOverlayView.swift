import SwiftUI

public struct StandbyOverlayView: View {
    @ObservedObject var vaultStore: VaultStore

    public init(vaultStore: VaultStore) {
        self.vaultStore = vaultStore
    }

    public var body: some View {
        VStack {
            Spacer()

            HStack {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Text("OMNIVAULT")
                            .font(.system(size: 20, weight: .regular, design: .rounded))
                            .tracking(3.0)
                            .foregroundColor(OmniTheme.textPrimary)

                        Text("X")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundColor(OmniTheme.highlight)
                            .cyberGlow(color: OmniTheme.highlight, radius: 8, opacity: 0.65)
                    }

                    if let project = vaultStore.selectedProject {
                        HStack(spacing: 8) {
                            OmniIcon(.projects, size: 11, color: OmniTheme.highlight)

                            Text("\(project.name) · \(project.volume)")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(OmniTheme.textPrimary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule()
                                .fill(OmniTheme.bgDeep.opacity(0.55))
                        )
                        .overlay(
                            Capsule()
                                .stroke(OmniTheme.borderSubtle, lineWidth: 0.9)
                        )
                    }

                    Text("STANDBY — SELECT A MODE OR PRESS ESC")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .tracking(1.3)
                        .foregroundColor(OmniTheme.textSecondary)
                }
                .padding(24)
                .obsidianGlassPanel(cornerRadius: 16, fillOpacity: 0.62)

                Spacer()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
