import SwiftUI

public struct ProjectSwitcherDropdownView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var vaultStore: VaultStore

    @State private var hoveredProjectId: String? = nil
    @State private var showNewProjectField: Bool = false
    @State private var newProjectName: String = ""

    public init(navState: NavigationState, vaultStore: VaultStore) {
        self.navState = navState
        self.vaultStore = vaultStore
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black.opacity(0.001)
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(.smooth(duration: 0.16)) {
                        navState.isProjectSwitcherOpen = false
                    }
                }

            VStack(alignment: .leading, spacing: 6) {
                Text("COMIC PROJECTS")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .tracking(1.4)
                    .foregroundColor(OmniTheme.textMuted)
                    .padding(.horizontal, 10)
                    .padding(.top, 6)

                ForEach(vaultStore.projects) { project in
                    projectRow(project)
                }

                Divider().overlay(OmniTheme.borderSubtle).padding(.vertical, 2)

                if showNewProjectField {
                    HStack(spacing: 6) {
                        TextField("Project name…", text: $newProjectName)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12))
                            .foregroundColor(OmniTheme.textPrimary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgDeep.opacity(0.75)))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.9))
                            .onSubmit {
                                createProject()
                            }

                        Button("OK") {
                            createProject()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.redGradient))
                        .pointingHandCursor()
                    }
                    .padding(.horizontal, 6)
                    .padding(.bottom, 4)
                } else {
                    Button {
                        showNewProjectField = true
                    } label: {
                        HStack(spacing: 6) {
                            OmniIcon(.plus, size: 11, color: OmniTheme.highlight)
                            Text("New Project")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(OmniTheme.highlight)
                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }
            .padding(8)
            .frame(width: 270)
            .obsidianGlassPanel(cornerRadius: 14, fillOpacity: 0.90)
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(OmniTheme.highlight.opacity(0.35), lineWidth: 1.0)
            )
            .padding(.top, 98)
            .padding(.leading, 224)
        }
    }

    private func projectRow(_ project: ComicProject) -> some View {
        let isSelected = vaultStore.selectedProject?.id == project.id
        let isHovered = hoveredProjectId == project.id
        let imageCount = vaultStore.projectAssetCounts[project.id] ?? 0

        return Button {
            withAnimation(.smooth(duration: 0.18)) {
                vaultStore.selectedProjectId = project.id
                navState.isProjectSwitcherOpen = false
            }
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(project.name)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)

                    HStack(spacing: 6) {
                        Text(project.volume)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(OmniTheme.textSecondary)

                        Text("\(imageCount) \(imageCount == 1 ? "image" : "images")")
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundColor(imageCount > 0 ? OmniTheme.textSecondary : OmniTheme.textMuted)

                        Text(project.status)
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundColor(project.status == "ACTIVE" ? OmniTheme.highlight : OmniTheme.textMuted)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(
                                Capsule()
                                    .fill(project.status == "ACTIVE" ? OmniTheme.burgundy.opacity(0.6) : OmniTheme.bgDeep.opacity(0.7))
                            )
                    }
                }

                Spacer()

                if isSelected {
                    OmniIcon(.check, size: 12, color: OmniTheme.highlight, hasGlow: true)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(
                        isSelected
                            ? OmniTheme.burgundy.opacity(0.45)
                            : (isHovered ? Color.white.opacity(0.06) : Color.clear)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(isSelected ? OmniTheme.highlight.opacity(0.40) : Color.clear, lineWidth: 0.9)
            )
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.smooth(duration: 0.12)) {
                hoveredProjectId = hovering ? project.id : (hoveredProjectId == project.id ? nil : hoveredProjectId)
            }
        }
        .pointingHandCursor()
    }

    private func createProject() {
        let trimmed = newProjectName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        vaultStore.createProject(name: trimmed)
        newProjectName = ""
        showNewProjectField = false
        navState.isProjectSwitcherOpen = false
    }
}
