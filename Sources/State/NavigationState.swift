import SwiftUI

public extension Notification.Name {
    static let omniVaultXEscapePressed = Notification.Name("OmniVaultXEscapePressed")
    static let omniVaultXSpacePressed = Notification.Name("OmniVaultXSpacePressed")
    static let omniVaultXTriageHotkey = Notification.Name("OmniVaultXTriageHotkey")
}

public enum LayoutHint: String, Hashable {
    case triageFilmstrip
    case triageGrid
    case vaultOverview
    case vaultAssets
    case vaultTags
    case characterRoster
    case characterQuotas
    case characterSheets
    case storyOverview
    case storyTemplates
    case storyChapters
    case storyScript
    case storyPrompts
    case finishWorkbench
    case finishAffinity
    case publishOverview
    case publishPreflight
    case publishAffinity
    case publishManifest
    case publishCover
    case publishExport
    case settingsVault
    case settingsStory
    case settingsAppsPublish
    case settingsPlanner
    case settingsDatabase
    case settingsShortcuts
    case settingsAbout
}

public struct StudioSubTab: Identifiable, Hashable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let icon: OmniIcon.IconType
    public let layoutHint: LayoutHint

    public init(id: String, title: String, subtitle: String, icon: OmniIcon.IconType, layoutHint: LayoutHint) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.layoutHint = layoutHint
    }
}

public enum StudioMode: String, CaseIterable, Identifiable {
    case triage
    case vault
    case characters
    case story
    case finish
    case publish
    case settings

    public var id: String { rawValue }

    public static var primaryModes: [StudioMode] {
        [.triage, .vault, .characters, .story, .finish, .publish]
    }

    public var title: String {
        switch self {
        case .triage: return "Triage"
        case .vault: return "Vault"
        case .characters: return "Characters"
        case .story: return "Story"
        case .finish: return "Finish"
        case .publish: return "Publish"
        case .settings: return "Settings"
        }
    }

    public var icon: OmniIcon.IconType {
        switch self {
        case .triage: return .inbox
        case .vault: return .vault
        case .characters: return .characters
        case .story: return .scenes
        case .finish: return .checklist
        case .publish: return .cover
        case .settings: return .settings
        }
    }

    public var shortcutKey: KeyEquivalent {
        switch self {
        case .triage: return "1"
        case .vault: return "2"
        case .characters: return "3"
        case .story: return "4"
        case .finish: return "5"
        case .publish: return "6"
        case .settings: return ","
        }
    }

    public var shortcutLabel: String {
        switch self {
        case .triage: return "⌘1"
        case .vault: return "⌘2"
        case .characters: return "⌘3"
        case .story: return "⌘4"
        case .finish: return "⌘5"
        case .publish: return "⌘6"
        case .settings: return "⌘,"
        }
    }

    public var inspectorTitle: String {
        switch self {
        case .triage: return "TRIAGE INSPECTOR"
        case .vault: return "ASSET INSPECTOR"
        case .characters: return "CHARACTER INSPECTOR"
        case .story: return "STORY INSPECTOR"
        case .finish: return "FINISH INSPECTOR"
        case .publish: return "PUBLISH INSPECTOR"
        case .settings: return "SETTINGS"
        }
    }

    public var supportsInspector: Bool {
        self != .settings
    }

    public var subTabs: [StudioSubTab] {
        switch self {
        case .triage:
            return [
                StudioSubTab(
                    id: "triage.filmstrip",
                    title: "Filmstrip",
                    subtitle: "Speed review: Keep [K], Reject [X], Open [U], or step with arrow keys.",
                    icon: .photo,
                    layoutHint: .triageFilmstrip
                ),
                StudioSubTab(
                    id: "triage.grid",
                    title: "Grid",
                    subtitle: "Batch overview for selecting series and assigning characters or tags together.",
                    icon: .grid,
                    layoutHint: .triageGrid
                )
            ]
        case .vault:
            return [
                StudioSubTab(
                    id: "vault.overview",
                    title: "Overview",
                    subtitle: "Library health, character reserve, visual duplicates, tag hygiene, and AI pipeline telemetry.",
                    icon: .storyboard,
                    layoutHint: .vaultOverview
                ),
                StudioSubTab(
                    id: "vault.assets",
                    title: "Assets",
                    subtitle: "Browse all Vault images with 1-click tag/character filters, batch tools, and drag-and-drop to Affinity.",
                    icon: .grid,
                    layoutHint: .vaultAssets
                ),
                StudioSubTab(
                    id: "vault.tags",
                    title: "Tags",
                    subtitle: "Browse, search, and organize 600+ canonical tags across \(TagTaxonomy.categories.count) categories.",
                    icon: .tag,
                    layoutHint: .vaultTags
                )
            ]
        case .characters:
            return [
                StudioSubTab(
                    id: "characters.overview",
                    title: "Overview",
                    subtitle: "Character tag quotas, fulfillment tracking, and missing render shot lists.",
                    icon: .storyboard,
                    layoutHint: .characterQuotas
                ),
                StudioSubTab(
                    id: "characters.roster",
                    title: "Roster",
                    subtitle: "Manage characters, portraits, and inspect every linked image in your Vault.",
                    icon: .characters,
                    layoutHint: .characterRoster
                )
            ]
        case .story:
            return [
                StudioSubTab(
                    id: "story.overview",
                    title: "Overview",
                    subtitle: "Chapter × Character presence matrix and Lead vs. Co-Star screen time across your story.",
                    icon: .storyboard,
                    layoutHint: .storyOverview
                ),
                StudioSubTab(
                    id: "story.chapters",
                    title: "Chapters",
                    subtitle: "Arrange Chapters & Beats and place Vault assets with duplicate detection.",
                    icon: .tree,
                    layoutHint: .storyChapters
                ),
                StudioSubTab(
                    id: "story.templates",
                    title: "Templates",
                    subtitle: "Pick a built-in or custom JSON Story Template to instantiate your chapter outline.",
                    icon: .storyTemplate,
                    layoutHint: .storyTemplates
                )
            ]
        case .finish:
            return [
                StudioSubTab(
                    id: "finish.workbench",
                    title: "Workbench",
                    subtitle: "Overview of all Story pages — rework in Affinity and mark pages Finished ✓.",
                    icon: .checklist,
                    layoutHint: .finishWorkbench
                ),
                StudioSubTab(
                    id: "finish.affinity",
                    title: "Affinity Sync",
                    subtitle: "1-click numbered chapter folder sync for Affinity using fast APFS hardlinks.",
                    icon: .folder,
                    layoutHint: .finishAffinity
                )
            ]
        case .publish:
            return [
                StudioSubTab(
                    id: "publish.overview",
                    title: "Overview",
                    subtitle: "Publication Planner, 5-stage deadline forecast, chapter milestones, and launch readiness.",
                    icon: .storyboard,
                    layoutHint: .publishOverview
                ),
                StudioSubTab(
                    id: "publish.cover",
                    title: "Cover & Print Specs",
                    subtitle: "Trim & bleed presets, live spine & full-wrap cover calculator, cover DPI checks, and ISBN metadata.",
                    icon: .cover,
                    layoutHint: .publishCover
                ),
                StudioSubTab(
                    id: "publish.preflight",
                    title: "Pre-Flight & Merge",
                    subtitle: "Link chapter Affinity files & PDFs, verify 100% completeness, and merge into final PDF/X-1a.",
                    icon: .externalLink,
                    layoutHint: .publishPreflight
                ),
                StudioSubTab(
                    id: "publish.manifest",
                    title: "Manifest",
                    subtitle: "Production telemetry, chapter readiness breakdown, and final PDF/X-1a export history.",
                    icon: .file,
                    layoutHint: .publishManifest
                )
            ]
        case .settings:
            return [
                StudioSubTab(
                    id: "settings.vault",
                    title: "Vault & Triage",
                    subtitle: "Managed Vault folder, Triage keep/reject rules, metadata integrity, and Vault audit thresholds.",
                    icon: .folder,
                    layoutHint: .settingsVault
                ),
                StudioSubTab(
                    id: "settings.story",
                    title: "Story",
                    subtitle: "Story Template v1.1 JSON format, custom library, Story Doctor thresholds, zoom & quota defaults.",
                    icon: .storyTemplate,
                    layoutHint: .settingsStory
                ),
                StudioSubTab(
                    id: "settings.apps",
                    title: "Apps & Publish",
                    subtitle: "Affinity / external editor path, Affinity export folder, and default Publish CMYK ICC & PDF settings.",
                    icon: .externalLink,
                    layoutHint: .settingsAppsPublish
                ),
                StudioSubTab(
                    id: "settings.planner",
                    title: "Planner",
                    subtitle: "Publication Planner stage velocities, working weekdays, buffers, risk thresholds, and print units.",
                    icon: .timelineStudio,
                    layoutHint: .settingsPlanner
                ),
                StudioSubTab(
                    id: "settings.database",
                    title: "Database",
                    subtitle: "Automatic rolling backups, SQLite optimization (VACUUM), and disk Thumbnail Cache management.",
                    icon: .shield,
                    layoutHint: .settingsDatabase
                ),
                StudioSubTab(
                    id: "settings.shortcuts",
                    title: "Shortcuts",
                    subtitle: "Keyboard shortcuts for speed Triage, Vault navigation, Quick Look, and Affinity refresh.",
                    icon: .terminal,
                    layoutHint: .settingsShortcuts
                ),
                StudioSubTab(
                    id: "settings.about",
                    title: "About",
                    subtitle: "Version 0.1, copyright, and application details for OmniVaultX.",
                    icon: .sparkle,
                    layoutHint: .settingsAbout
                )
            ]
        }
    }
}

public struct QuickJumpItem: Identifiable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let category: String
    public let icon: OmniIcon.IconType
    public let shortcut: String?
    public let action: @MainActor () -> Void
}

@MainActor
public final class NavigationState: ObservableObject {
    @Published public var activeMode: StudioMode = .triage
    @Published public var selectedSubTabs: [StudioMode: StudioSubTab]
    @Published public var isInspectorVisible: Bool = true
    @Published public var isStandbyActive: Bool = false
    @Published public var isQuickJumpOpen: Bool = false
    @Published public var isProjectSwitcherOpen: Bool = false

    public init() {
        var initialTabs: [StudioMode: StudioSubTab] = [:]
        for mode in StudioMode.allCases {
            if mode == .story,
               let chaptersTab = mode.subTabs.first(where: { $0.id == "story.chapters" }) {
                initialTabs[mode] = chaptersTab
            } else if mode == .vault,
                      let assetsTab = mode.subTabs.first(where: { $0.id == "vault.assets" }) {
                initialTabs[mode] = assetsTab
            } else if mode == .characters,
                      let rosterTab = mode.subTabs.first(where: { $0.id == "characters.roster" }) {
                initialTabs[mode] = rosterTab
            } else if let first = mode.subTabs.first {
                initialTabs[mode] = first
            }
        }
        self.selectedSubTabs = initialTabs
    }

    public var activeSubTab: StudioSubTab {
        selectedSubTabs[activeMode] ?? activeMode.subTabs[0]
    }

    public var shouldShowInspector: Bool {
        !isStandbyActive && activeMode.supportsInspector && isInspectorVisible
    }

    public func selectMode(_ mode: StudioMode, hasStoryChapters: Bool? = nil) {
        activeMode = mode
        if mode == .story, let hasChapters = hasStoryChapters {
            let targetTabId = hasChapters ? "story.chapters" : "story.templates"
            if let match = StudioMode.story.subTabs.first(where: { $0.id == targetTabId }) {
                selectedSubTabs[.story] = match
            }
        } else if mode == .vault {
            if let assetsTab = StudioMode.vault.subTabs.first(where: { $0.id == "vault.assets" }) {
                selectedSubTabs[.vault] = assetsTab
            }
        } else if mode == .characters {
            if let rosterTab = StudioMode.characters.subTabs.first(where: { $0.id == "characters.roster" }) {
                selectedSubTabs[.characters] = rosterTab
            }
        }
        isStandbyActive = false
        isProjectSwitcherOpen = false
        isQuickJumpOpen = false
    }

    public func selectSubTab(_ tab: StudioSubTab) {
        selectedSubTabs[activeMode] = tab
        isProjectSwitcherOpen = false
    }

    public func openSubTab(_ tabId: String, in mode: StudioMode) {
        activeMode = mode
        if let match = mode.subTabs.first(where: { $0.id == tabId }) {
            selectedSubTabs[mode] = match
        }
        isStandbyActive = false
        isProjectSwitcherOpen = false
        isQuickJumpOpen = false
    }

    public func toggleInspector() {
        if isStandbyActive {
            isStandbyActive = false
        }
        guard activeMode.supportsInspector else { return }
        isInspectorVisible.toggle()
        isProjectSwitcherOpen = false
    }

    public func toggleStandby() {
        isStandbyActive.toggle()
        isProjectSwitcherOpen = false
        isQuickJumpOpen = false
    }

    public func toggleQuickJump() {
        isQuickJumpOpen.toggle()
        isProjectSwitcherOpen = false
    }

    public func toggleProjectSwitcher() {
        isProjectSwitcherOpen.toggle()
        isQuickJumpOpen = false
    }

    public func handleEscape() {
        if isQuickJumpOpen {
            isQuickJumpOpen = false
        } else if isProjectSwitcherOpen {
            isProjectSwitcherOpen = false
        } else if isStandbyActive {
            isStandbyActive = false
        }
    }

    public func quickJumpItems(
        query: String,
        projects: [ComicProject],
        characters: [VaultCharacter],
        tags: [VaultTag],
        hasStoryChapters: Bool = true,
        onSelectProject: @escaping @MainActor (ComicProject) -> Void,
        onSelectCharacter: @escaping @MainActor (VaultCharacter) -> Void,
        onFilterTag: @escaping @MainActor (String) -> Void
    ) -> [QuickJumpItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var items: [QuickJumpItem] = []

        for mode in StudioMode.allCases {
            items.append(
                QuickJumpItem(
                    id: "mode.\(mode.rawValue)",
                    title: mode.title,
                    subtitle: "Open Studio workspace",
                    category: "MODE",
                    icon: mode.icon,
                    shortcut: mode.shortcutLabel
                ) { [weak self] in
                    self?.selectMode(mode, hasStoryChapters: hasStoryChapters)
                }
            )
            for tab in mode.subTabs {
                items.append(
                    QuickJumpItem(
                        id: "tab.\(tab.id)",
                        title: "\(mode.title) → \(tab.title)",
                        subtitle: tab.subtitle,
                        category: "VIEW",
                        icon: tab.icon,
                        shortcut: nil
                    ) { [weak self] in
                        self?.openSubTab(tab.id, in: mode)
                    }
                )
            }
        }

        for project in projects {
            items.append(
                QuickJumpItem(
                    id: "project.\(project.id)",
                    title: project.name,
                    subtitle: "\(project.volume) · \(project.status)",
                    category: "PROJECT",
                    icon: .projects,
                    shortcut: nil
                ) { [weak self] in
                    onSelectProject(project)
                    self?.isStandbyActive = false
                }
            )
        }

        for character in characters {
            items.append(
                QuickJumpItem(
                    id: "char.\(character.id)",
                    title: character.name,
                    subtitle: [character.species, character.role].filter { !$0.isEmpty }.joined(separator: " · "),
                    category: "CHARACTER",
                    icon: .characters,
                    shortcut: nil
                ) { [weak self] in
                    onSelectCharacter(character)
                    self?.openSubTab("vault.assets", in: .vault)
                }
            )
        }

        if !trimmed.isEmpty {
            let matchingTags = tags.filter { tag in
                let catDisplay = TagTaxonomy.category(forCategoryId: tag.category)?.displayName.lowercased() ?? ""
                return tag.name.lowercased().contains(trimmed) || catDisplay.contains(trimmed)
            }.prefix(30)

            for tag in matchingTags {
                let catDisplay = TagTaxonomy.category(forCategoryId: tag.category)?.displayName ?? "Custom & Production"
                items.append(
                    QuickJumpItem(
                        id: "tag.\(tag.name)",
                        title: "#\(tag.name)",
                        subtitle: "\(catDisplay) · Filter Vault",
                        category: "TAG",
                        icon: .tag,
                        shortcut: nil
                    ) { [weak self] in
                        onFilterTag(tag.name)
                        self?.openSubTab("vault.assets", in: .vault)
                    }
                )
            }
        }

        items.append(
            QuickJumpItem(
                id: "action.inspector",
                title: isInspectorVisible ? "Hide Inspector" : "Show Inspector",
                subtitle: "Toggle right context inspector",
                category: "ACTION",
                icon: .slicer,
                shortcut: "⌘\\"
            ) { [weak self] in
                self?.toggleInspector()
            }
        )

        items.append(
            QuickJumpItem(
                id: "action.standby",
                title: isStandbyActive ? "Exit Mascot Standby" : "Mascot Standby",
                subtitle: "Show atmospheric mascot overlay",
                category: "ACTION",
                icon: .photo,
                shortcut: "⌘0"
            ) { [weak self] in
                self?.toggleStandby()
            }
        )

        guard !trimmed.isEmpty else {
            return items
        }

        return items.filter { item in
            item.title.lowercased().contains(trimmed) ||
            item.subtitle.lowercased().contains(trimmed) ||
            item.category.lowercased().contains(trimmed)
        }
    }
}
