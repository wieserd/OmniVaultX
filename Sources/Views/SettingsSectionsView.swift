import SwiftUI

// MARK: - Shared Settings Card Container & Stat Badge

public struct OmniSettingsCard<Content: View>: View {
    let title: String
    let icon: OmniIcon.IconType
    @ViewBuilder let content: () -> Content

    public init(
        title: String,
        icon: OmniIcon.IconType,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.icon = icon
        self.content = content
    }

    public var body: some View {
        OmniCollapsibleCard(
            id: OmniCardCollapseStore.normalizedId(prefix: "settings", title: title),
            title: title,
            icon: icon,
            iconColor: OmniTheme.highlight,
            padding: 16,
            cornerRadius: 14,
            fillOpacity: 0.45,
            headerSpacing: 12
        ) {
            content()
        }
    }
}

public struct OmniSettingsStatBadge: View {
    let label: String
    let value: String

    public init(label: String, value: String) {
        self.label = label
        self.value = value
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
    }
}

// MARK: - Cross-Tab Search Index

public struct SettingsSearchEntry: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let tabId: String
    public let tabTitle: String
    public let icon: OmniIcon.IconType
    public let summary: String
    public let keywords: [String]

    public static let allEntries: [SettingsSearchEntry] = [
        SettingsSearchEntry(
            id: "change-workspace",
            title: "Change Workspace (Workspace 1 / Workspace 2 / Workspace 3 / Workspace 4)",
            tabId: "settings.vault",
            tabTitle: "Vault & Triage",
            icon: .storyboard,
            summary: "Switch between Workspace 1 (Classic Studio), Workspace 2 (Blueprint Phase 1), Workspace 3 (Enhanced Studio Lab), and Workspace 4 (SceneLab Text Brainstorming).",
            keywords: ["workspace", "change workspace", "workspace 1", "workspace 2", "workspace 3", "workspace 4", "switch", "scenelab", "brainstorm"]
        ),
        SettingsSearchEntry(
            id: "vault-location",
            title: "Managed Vault Location & Active Project Folder",
            tabId: "settings.vault",
            tabTitle: "Vault & Triage",
            icon: .folder,
            summary: "Base directory for kept Triage assets and active project storage path.",
            keywords: ["vault", "folder", "location", "path", "project", "directory", "finder"]
        ),
        SettingsSearchEntry(
            id: "triage-behavior",
            title: "Triage Behavior (Keep / Reject, Subfolders & Auto-Route)",
            tabId: "settings.vault",
            tabTitle: "Vault & Triage",
            icon: .inbox,
            summary: "Configure Copy vs. Move on Keep, Remove vs. Trash on Reject, recursive subfolder scanning, and auto-routing OmniVaultX-tagged images directly to Vault.",
            keywords: ["triage", "keep", "reject", "copy", "move", "trash", "cleanup", "subfolder", "recursive", "folder", "batch", "import", "auto-route", "omnivaultx metadata", "vault import", "already sorted"]
        ),
        SettingsSearchEntry(
            id: "data-integrity",
            title: "Data Integrity, Auto-Rename & Metadata Embedding",
            tabId: "settings.vault",
            tabTitle: "Vault & Triage",
            icon: .shield,
            summary: "Auto-rename files on commit, embed lossless PNG iTXt / JPEG IPTC chunks, open Vault audit.",
            keywords: ["rename", "metadata", "iptc", "itxt", "lossless", "audit", "integrity", "health"]
        ),
        SettingsSearchEntry(
            id: "vault-thresholds",
            title: "Vault Audit Thresholds",
            tabId: "settings.vault",
            tabTitle: "Vault & Triage",
            icon: .scan,
            summary: "Minimum resolution (px), target aspect ratio, aspect tolerance, min tags/asset, low reserve cutoff.",
            keywords: ["threshold", "resolution", "aspect", "ratio", "reserve", "under-tagged", "vault overview"]
        ),
        SettingsSearchEntry(
            id: "story-template",
            title: "Story Template v1.1 JSON & Sample Download",
            tabId: "settings.story",
            tabTitle: "Story",
            icon: .storyTemplate,
            summary: "Download or copy the 200-page v1.1.0 sample JSON with requiredCharacters, customTags & quotas.",
            keywords: ["template", "json", "sample", "download", "export", "v1.1", "quotas", "objects", "customtags"]
        ),
        SettingsSearchEntry(
            id: "custom-template-library",
            title: "Custom Template Library",
            tabId: "settings.story",
            tabTitle: "Story",
            icon: .folder,
            summary: "View, reveal in Finder, or remove persisted imported JSON templates.",
            keywords: ["custom", "library", "imported", "templates", "delete", "finder"]
        ),
        SettingsSearchEntry(
            id: "story-doctor-thresholds",
            title: "Story Doctor Thresholds",
            tabId: "settings.story",
            tabTitle: "Story",
            icon: .checklist,
            summary: "Tag monotony run, dHash similarity, words/page, dialogue streak, dormancy & overlength limits.",
            keywords: ["story doctor", "threshold", "monotony", "dhash", "dialogue", "words", "dormancy", "overlength"]
        ),
        SettingsSearchEntry(
            id: "board-quota-defaults",
            title: "Story Board Zoom & Character Quota Step Size",
            tabId: "settings.story",
            tabTitle: "Story",
            icon: .zoomIn,
            summary: "Default Story Beat & Vault Drawer zoom sliders + Character Quota modal increment (+1 / +5 / +10).",
            keywords: ["zoom", "slider", "board", "drawer", "quota", "step", "10", "5", "character"]
        ),
        SettingsSearchEntry(
            id: "graphic-editor",
            title: "Graphic Design Software (Affinity / External Editor)",
            tabId: "settings.apps",
            tabTitle: "Apps & Publish",
            icon: .externalLink,
            summary: "Select Affinity or external editor application bundle for direct page & chapter editing.",
            keywords: ["affinity", "editor", "photo", "designer", "publisher", "external", "app"]
        ),
        SettingsSearchEntry(
            id: "affinity-export",
            title: "Affinity Export Folder",
            tabId: "settings.apps",
            tabTitle: "Apps & Publish",
            icon: .cover,
            summary: "Destination directory for numbered chapter APFS hardlinks synced with Affinity.",
            keywords: ["affinity", "export", "hardlink", "sync", "chapter folder"]
        ),
        SettingsSearchEntry(
            id: "publish-defaults",
            title: "Publish Defaults (CMYK ICC Profile & PDF Copy)",
            tabId: "settings.apps",
            tabTitle: "Apps & Publish",
            icon: .file,
            summary: "Persisted default CMYK ICC color profile, custom .icc profiles, and chapter PDF copy behavior.",
            keywords: ["publish", "icc", "cmyk", "profile", "pdf", "pdf/x-1a", "ingramspark", "print"]
        ),
        SettingsSearchEntry(
            id: "planner-velocities",
            title: "Publication Planner Stage Velocities",
            tabId: "settings.planner",
            tabTitle: "Planner",
            icon: .timelineStudio,
            summary: "Daily pace for Missing Art, Unfinished Art rework, and Speech Bubbles & Affinity layout (pages/workday).",
            keywords: ["planner", "velocity", "pace", "speech bubbles", "lettering", "pages", "schedule", "deadline"]
        ),
        SettingsSearchEntry(
            id: "planner-weekdays-buffer",
            title: "Working Weekdays, Fixed Buffers & Contingency %",
            tabId: "settings.planner",
            tabTitle: "Planner",
            icon: .checklist,
            summary: "Mon–Sun working days, Cover & Proofreading days, Print Upload lead time, and Contingency margin %.",
            keywords: ["planner", "weekdays", "workdays", "buffer", "cover", "proofreading", "contingency", "weekend"]
        ),
        SettingsSearchEntry(
            id: "planner-risk-print-unit",
            title: "Planner Risk Thresholds & Default Print Units",
            tabId: "settings.planner",
            tabTitle: "Planner",
            icon: .cover,
            summary: "On-Track spare buffer threshold and default Cover/Spine unit (Millimeters mm or Inches in).",
            keywords: ["planner", "on track", "tight", "behind", "risk", "threshold", "mm", "inches", "spine", "cover"]
        ),
        SettingsSearchEntry(
            id: "database-backups",
            title: "Automatic & Manual SQLite Backups",
            tabId: "settings.database",
            tabTitle: "Database",
            icon: .shield,
            summary: "Configure rolling hourly + 10-minute WAL-safe database backups, manual Backup Now & Restore.",
            keywords: ["backup", "restore", "hourly", "snapshot", "sqlite", "recovery"]
        ),
        SettingsSearchEntry(
            id: "database-maintenance",
            title: "Database Status, File Size & Optimize / VACUUM",
            tabId: "settings.database",
            tabTitle: "Database",
            icon: .cpu,
            summary: "Live DB + WAL disk footprint, record counts, Reveal SQLite in Finder, and safe VACUUM optimization.",
            keywords: ["database", "sqlite", "vacuum", "optimize", "size", "wal", "maintenance"]
        ),
        SettingsSearchEntry(
            id: "thumbnail-cache",
            title: "Thumbnail Cache Footprint & Cleanup",
            tabId: "settings.database",
            tabTitle: "Database",
            icon: .photo,
            summary: "Inspect disk usage of cached JPEG thumbnails and reclaim space with Clear Thumbnail Cache.",
            keywords: ["thumbnail", "cache", "clear", "disk", "mb", "cleanup"]
        ),
        SettingsSearchEntry(
            id: "shortcuts",
            title: "Keyboard Shortcuts Reference",
            tabId: "settings.shortcuts",
            tabTitle: "Shortcuts",
            icon: .terminal,
            summary: "Navigation hotkeys (⌘1–⌘6), Speed Triage (K / X / U), Quick Look (Space) & Affinity sync (⌘R).",
            keywords: ["shortcut", "hotkey", "keyboard", "command", "triage", "quick look"]
        ),
        SettingsSearchEntry(
            id: "about",
            title: "About OmniVaultX",
            tabId: "settings.about",
            tabTitle: "About",
            icon: .sparkle,
            summary: "Application version, copyright, platform and PDF engine details.",
            keywords: ["about", "version", "copyright", "pdf"]
        )
    ]

    public func matches(query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return true }
        return title.lowercased().contains(q)
            || tabTitle.lowercased().contains(q)
            || summary.lowercased().contains(q)
            || keywords.contains { $0.contains(q) }
    }
}

// MARK: - Vault Audit Thresholds Card

public struct VaultAuditThresholdsCard: View {
    @ObservedObject var vaultStore: VaultStore

    public init(vaultStore: VaultStore) {
        self.vaultStore = vaultStore
    }

    private let aspectPresets: [(label: String, ratio: Double)] = [
        ("2:3 Comic (0.67)", 2.0 / 3.0),
        ("3:4 Portrait (0.75)", 3.0 / 4.0),
        ("1:1 Square (1.00)", 1.0),
        ("16:9 Wide (1.78)", 16.0 / 9.0)
    ]

    public var body: some View {
        OmniSettingsCard(title: "VAULT AUDIT THRESHOLDS", icon: .scan) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Live-synced with Vault → Overview health scoring, asset issue flags, and reserve warnings.")
                        .font(.system(size: 12))
                        .foregroundColor(OmniTheme.textSecondary)
                    Spacer()
                    Button("Reset Defaults") {
                        vaultStore.resetVaultAuditThresholds()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(OmniTheme.highlight)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.burgundy.opacity(0.4)))
                    .pointingHandCursor()
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 10) {
                    stepperCell(
                        label: "Minimum Print Side",
                        valueText: "\(vaultStore.vaultAuditThresholds.minResolutionPx) px",
                        value: $vaultStore.vaultAuditThresholds.minResolutionPx,
                        range: 400...4000,
                        step: 100
                    )

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Target Aspect Ratio")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)
                            Text(String(format: "%.2f : 1", vaultStore.vaultAuditThresholds.targetAspectRatio))
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(OmniTheme.highlight)
                        }
                        Spacer()
                        OmniDropdownMenu(
                            selection: Binding(
                                get: {
                                    let cur = vaultStore.vaultAuditThresholds.targetAspectRatio
                                    return aspectPresets.min(by: { abs($0.ratio - cur) < abs($1.ratio - cur) })?.ratio ?? (2.0 / 3.0)
                                },
                                set: { vaultStore.vaultAuditThresholds.targetAspectRatio = $0 }
                            ),
                            options: aspectPresets.map { ($0.ratio, $0.label) }
                        )
                        .frame(width: 168)
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.45)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                    doubleStepperCell(
                        label: "Aspect Ratio Tolerance",
                        valueText: String(format: "±%.0f%%", vaultStore.vaultAuditThresholds.aspectRatioTolerancePercent),
                        value: $vaultStore.vaultAuditThresholds.aspectRatioTolerancePercent,
                        range: 2...40,
                        step: 2
                    )

                    stepperCell(
                        label: "Under-Tagged Cutoff",
                        valueText: "< \(vaultStore.vaultAuditThresholds.minTagsPerAsset) tags",
                        value: $vaultStore.vaultAuditThresholds.minTagsPerAsset,
                        range: 1...8,
                        step: 1
                    )

                    stepperCell(
                        label: "Low Character Reserve",
                        valueText: "< \(vaultStore.vaultAuditThresholds.lowCharacterReserveCount) unused",
                        value: $vaultStore.vaultAuditThresholds.lowCharacterReserveCount,
                        range: 1...25,
                        step: 1
                    )
                }
            }
        }
    }
}

// MARK: - Story Doctor Thresholds & Board/Quota Defaults Cards

public struct StoryDoctorThresholdsCard: View {
    @ObservedObject var vaultStore: VaultStore

    public init(vaultStore: VaultStore) {
        self.vaultStore = vaultStore
    }

    public var body: some View {
        OmniSettingsCard(title: "STORY DOCTOR THRESHOLDS", icon: .checklist) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Live-synced with Story → Overview → Story Doctor pacing, repetition, and print warnings.")
                        .font(.system(size: 12))
                        .foregroundColor(OmniTheme.textSecondary)
                    Spacer()
                    Button("Reset Defaults") {
                        vaultStore.resetStoryAuditThresholds()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(OmniTheme.highlight)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.burgundy.opacity(0.4)))
                    .pointingHandCursor()
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 10) {
                    stepperCell(
                        label: "Max Identical Tag Run",
                        valueText: "\(vaultStore.storyAuditThresholds.maxConsecutiveSameTag) pages",
                        value: $vaultStore.storyAuditThresholds.maxConsecutiveSameTag,
                        range: 2...10,
                        step: 1
                    )
                    stepperCell(
                        label: "dHash Similarity Cutoff",
                        valueText: "≤ \(vaultStore.storyAuditThresholds.dhashSimilarityThreshold) bits",
                        value: $vaultStore.storyAuditThresholds.dhashSimilarityThreshold,
                        range: 2...20,
                        step: 1
                    )
                    stepperCell(
                        label: "Max Words / Page",
                        valueText: "\(vaultStore.storyAuditThresholds.maxWordsPerPage) words",
                        value: $vaultStore.storyAuditThresholds.maxWordsPerPage,
                        range: 15...150,
                        step: 5
                    )
                    stepperCell(
                        label: "Max Dialogue Streak",
                        valueText: "\(vaultStore.storyAuditThresholds.maxConsecutiveDialoguePages) pages",
                        value: $vaultStore.storyAuditThresholds.maxConsecutiveDialoguePages,
                        range: 3...20,
                        step: 1
                    )
                    stepperCell(
                        label: "Cast Dormancy Gap",
                        valueText: "\(vaultStore.storyAuditThresholds.maxDormancyChapters) chapters",
                        value: $vaultStore.storyAuditThresholds.maxDormancyChapters,
                        range: 1...10,
                        step: 1
                    )
                    stepperCell(
                        label: "Min Print Resolution",
                        valueText: "\(vaultStore.storyAuditThresholds.minResolutionPx) px",
                        value: $vaultStore.storyAuditThresholds.minResolutionPx,
                        range: 600...3000,
                        step: 100
                    )
                    doubleStepperCell(
                        label: "Max Chapter Dominance",
                        valueText: String(format: "%.0f%%", vaultStore.storyAuditThresholds.maxChapterDominancePercent),
                        value: $vaultStore.storyAuditThresholds.maxChapterDominancePercent,
                        range: 50...100,
                        step: 5
                    )
                    doubleStepperCell(
                        label: "Chapter Overlength Cutoff",
                        valueText: String(format: "%.0f%% of target", vaultStore.storyAuditThresholds.chapterOverlengthPercent),
                        value: $vaultStore.storyAuditThresholds.chapterOverlengthPercent,
                        range: 105...200,
                        step: 5
                    )
                }
            }
        }
    }
}

public struct StoryBoardQuotaDefaultsCard: View {
    @ObservedObject var vaultStore: VaultStore

    public init(vaultStore: VaultStore) {
        self.vaultStore = vaultStore
    }

    public var body: some View {
        OmniSettingsCard(title: "BOARD ZOOM & CHARACTER QUOTA STEP", icon: .zoomIn) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Story Beat Board Card Width")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)
                            Spacer()
                            Text("\(Int(vaultStore.storyBeatThumbnailSize)) pt")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.highlight)
                        }
                        Slider(value: $vaultStore.storyBeatThumbnailSize, in: 90...380, step: 10)
                            .tint(OmniTheme.highlight)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Story Vault Drawer Card Width")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)
                            Spacer()
                            Text("\(Int(vaultStore.storyDrawerThumbnailSize)) pt")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(OmniTheme.highlight)
                        }
                        Slider(value: $vaultStore.storyDrawerThumbnailSize, in: 72...140, step: 4)
                            .tint(OmniTheme.highlight)
                    }

                    Button("Reset Zoom Defaults") {
                        vaultStore.resetStoryZoomDefaults()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.65)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                    .pointingHandCursor()
                }

                Divider().overlay(OmniTheme.borderSubtle)

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Character Quota Step Increment")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                        Text("Controls + / - step size inside Characters → Overview → Define Quotas.")
                            .font(.system(size: 11))
                            .foregroundColor(OmniTheme.textSecondary)
                    }
                    Spacer()
                    OmniSegmentedPicker(
                        selection: $vaultStore.characterQuotaStepIncrement,
                        options: [(1, "+1"), (5, "+5"), (10, "+10")]
                    )
                    .frame(width: 184)
                }
            }
        }
    }
}

// MARK: - Publish Defaults Card

public struct PublishDefaultsSettingsCard: View {
    @ObservedObject var vaultStore: VaultStore

    public init(vaultStore: VaultStore) {
        self.vaultStore = vaultStore
    }

    public var body: some View {
        let profiles = vaultStore.availablePublishICCProfiles

        OmniSettingsCard(title: "PUBLISH DEFAULTS (PDF/X-1A & COLOR)", icon: .file) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Saved automatically across app restarts and shared directly with Publish → Pre-Flight & Merge.")
                    .font(.system(size: 12))
                    .foregroundColor(OmniTheme.textSecondary)

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Default CMYK ICC Profile")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                        Text(vaultStore.selectedPublishICCProfile.displayName)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(OmniTheme.highlight)
                            .lineLimit(1)
                    }

                    Spacer()

                    Menu {
                        ForEach(profiles) { option in
                            Button {
                                vaultStore.selectedPublishICCProfile = option
                            } label: {
                                HStack {
                                    Text(option.displayName)
                                    if vaultStore.selectedPublishICCProfile == option {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text("Choose Profile…")
                                .font(.system(size: 11.5, weight: .semibold))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9))
                        }
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.65)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .pointingHandCursor()

                    Button {
                        vaultStore.chooseCustomICCProfile()
                    } label: {
                        HStack(spacing: 5) {
                            OmniIcon(.plus, size: 10.5, color: .white)
                            Text("Import Custom .icc…")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }

                if !vaultStore.customPublishICCProfiles.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("IMPORTED CUSTOM ICC PROFILES (\(vaultStore.customPublishICCProfiles.count))")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)

                        ForEach(vaultStore.customPublishICCProfiles) { profile in
                            HStack(spacing: 8) {
                                Text(profile.displayName)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                if let path = profile.filePath {
                                    Text(path)
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundColor(OmniTheme.textMuted)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                }
                                Spacer()
                                Button {
                                    vaultStore.removeCustomPublishICCProfile(profile)
                                } label: {
                                    OmniIcon(.trash, size: 11, color: OmniTheme.textMuted)
                                }
                                .buttonStyle(.plain)
                                .pointingHandCursor()
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.45)))
                        }
                    }
                }

                Divider().overlay(OmniTheme.borderSubtle)

                Toggle(isOn: $vaultStore.copyImportedChapterPDFs) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Copy Imported Chapter PDFs into Project Folder")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                        Text("When enabled, attached chapter PDFs are copied into managed Publish storage instead of linked in place.")
                            .font(.system(size: 11))
                            .foregroundColor(OmniTheme.textSecondary)
                    }
                }
                .toggleStyle(.switch)
                .tint(OmniTheme.highlight)
            }
        }
    }
}

// MARK: - Database Maintenance & Thumbnail Cache Cards

public struct DatabaseMaintenanceSettingsCard: View {
    @ObservedObject var vaultStore: VaultStore

    public init(vaultStore: VaultStore) {
        self.vaultStore = vaultStore
    }

    public var body: some View {
        let stats = vaultStore.databaseStorageStats
        let totalFormatted = ByteCountFormatter.string(fromByteCount: stats.totalBytes, countStyle: .file)
        let walFormatted = ByteCountFormatter.string(fromByteCount: stats.walBytes, countStyle: .file)
        let dbURL = URL(fileURLWithPath: vaultStore.repository.databasePath)

        OmniSettingsCard(title: "DATABASE STATUS & MAINTENANCE", icon: .cpu) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    OmniSettingsStatBadge(label: "ASSETS", value: "\(vaultStore.assets.count)")
                    OmniSettingsStatBadge(label: "CHARACTERS", value: "\(vaultStore.characters.count)")
                    OmniSettingsStatBadge(label: "TAGS", value: "\(vaultStore.tags.count)")
                    OmniSettingsStatBadge(label: "PROJECTS", value: "\(vaultStore.projects.count)")
                    OmniSettingsStatBadge(label: "DB + WAL SIZE", value: stats.totalBytes > 0 ? totalFormatted : "—")
                }

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(vaultStore.repository.databasePath)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(OmniTheme.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                        Text("WAL journal size: \(walFormatted)")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                    Button("Reveal SQLite in Finder") {
                        vaultStore.revealInFinder(dbURL)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                    .pointingHandCursor()

                    Button {
                        vaultStore.optimizeDatabaseNow()
                    } label: {
                        HStack(spacing: 5) {
                            OmniIcon(.refresh, size: 11, color: .white)
                            Text(vaultStore.isOptimizingDatabase ? "Optimizing…" : "Optimize / VACUUM")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.burgundy.opacity(0.9)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.highlight.opacity(0.5), lineWidth: 0.9))
                    }
                    .buttonStyle(.plain)
                    .disabled(vaultStore.isOptimizingDatabase)
                    .opacity(vaultStore.isOptimizingDatabase ? 0.5 : 1.0)
                    .pointingHandCursor()
                }
            }
        }
    }
}

public struct ThumbnailCacheSettingsCard: View {
    @ObservedObject var vaultStore: VaultStore

    public init(vaultStore: VaultStore) {
        self.vaultStore = vaultStore
    }

    public var body: some View {
        let stats = vaultStore.thumbnailCacheStats
        let sizeStr = ByteCountFormatter.string(fromByteCount: stats.totalBytes, countStyle: .file)
        let cacheURL = ThumbnailCache.shared.cacheDirectoryURL

        OmniSettingsCard(title: "THUMBNAIL CACHE", icon: .photo) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Pre-decoded JPEG thumbnails speed up Vault & Story grids. Clearing the cache is non-destructive; thumbnails regenerate automatically as needed.")
                    .font(.system(size: 12))
                    .foregroundColor(OmniTheme.textSecondary)

                HStack(spacing: 12) {
                    OmniSettingsStatBadge(label: "CACHED THUMBNAILS", value: "\(stats.thumbnailCount)")
                    OmniSettingsStatBadge(label: "CACHE FILES", value: "\(stats.fileCount)")
                    OmniSettingsStatBadge(label: "DISK USAGE", value: sizeStr)
                    Spacer()

                    Button("Reveal Folder") {
                        try? FileManager.default.createDirectory(at: cacheURL, withIntermediateDirectories: true)
                        vaultStore.revealInFinder(cacheURL)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                    .pointingHandCursor()

                    Button {
                        vaultStore.clearThumbnailCache()
                    } label: {
                        HStack(spacing: 5) {
                            OmniIcon(.trash, size: 11, color: OmniTheme.statusWarning)
                            Text("Clear Thumbnail Cache")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(OmniTheme.statusWarning)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.statusWarning.opacity(0.14)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.statusWarning.opacity(0.45), lineWidth: 0.9))
                    }
                    .buttonStyle(.plain)
                    .disabled(stats.fileCount == 0)
                    .opacity(stats.fileCount == 0 ? 0.45 : 1.0)
                    .pointingHandCursor()
                }
            }
        }
    }
}

// MARK: - Publication Planner Settings Cards (`settings.planner`)

public struct PlannerVelocitiesSettingsCard: View {
    @ObservedObject var vaultStore: VaultStore

    public init(vaultStore: VaultStore) {
        self.vaultStore = vaultStore
    }

    public var body: some View {
        let missingRate = vaultStore.publishPlannerSettings.missingArtPagesPerDay
        let unfinishedRate = vaultStore.publishPlannerSettings.unfinishedArtPagesPerDay
        let bubblesRate = vaultStore.publishPlannerSettings.speechBubblesPagesPerDay

        OmniSettingsCard(title: "STAGE VELOCITIES (PAGES PER WORKDAY)", icon: .timelineStudio) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Default throughput used across projects unless overridden per book in Publish → Overview.")
                        .font(.system(size: 12))
                        .foregroundColor(OmniTheme.textSecondary)
                    Spacer()
                    Button("Reset Planner Defaults") {
                        vaultStore.resetPublishPlannerSettings()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(OmniTheme.highlight)
                    .pointingHandCursor()
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 10)], spacing: 10) {
                    doubleStepperCell(
                        label: "Missing Art (Gen & Select)",
                        valueText: PublishPlannerEngine.formatPagesPerDay(missingRate),
                        value: Binding(
                            get: { vaultStore.publishPlannerSettings.missingArtPagesPerDay },
                            set: { vaultStore.publishPlannerSettings.missingArtPagesPerDay = PublishPlannerSettings.clampRate($0) }
                        ),
                        range: 0.5...200.0,
                        step: 0.5
                    )

                    doubleStepperCell(
                        label: "Unfinished Art (Rework / Upscale)",
                        valueText: PublishPlannerEngine.formatPagesPerDay(unfinishedRate),
                        value: Binding(
                            get: { vaultStore.publishPlannerSettings.unfinishedArtPagesPerDay },
                            set: { vaultStore.publishPlannerSettings.unfinishedArtPagesPerDay = PublishPlannerSettings.clampRate($0) }
                        ),
                        range: 0.5...200.0,
                        step: 1.0
                    )

                    doubleStepperCell(
                        label: "Speech Bubbles & Affinity Layout",
                        valueText: PublishPlannerEngine.formatPagesPerDay(bubblesRate),
                        value: Binding(
                            get: { vaultStore.publishPlannerSettings.speechBubblesPagesPerDay },
                            set: { vaultStore.publishPlannerSettings.speechBubblesPagesPerDay = PublishPlannerSettings.clampRate($0) }
                        ),
                        range: 0.5...200.0,
                        step: 1.0
                    )
                }

                HStack(spacing: 8) {
                    Text("Speech bubbles preset shortcuts:")
                        .font(.system(size: 10.5))
                        .foregroundColor(OmniTheme.textMuted)
                    ForEach([15.0, 20.0, 25.0, 30.0], id: \.self) { rate in
                        let active = abs(bubblesRate - rate) < 0.05
                        Button("1d / \(Int(rate))p (\(Int(rate))/day)") {
                            vaultStore.publishPlannerSettings.speechBubblesPagesPerDay = rate
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(active ? .white : OmniTheme.highlight)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 6).fill(active ? OmniTheme.burgundy.opacity(0.9) : OmniTheme.bgCard.opacity(0.6)))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(active ? OmniTheme.highlight : OmniTheme.borderSubtle, lineWidth: 0.7))
                        .pointingHandCursor()
                    }
                }
            }
        }
    }
}

public struct PlannerScheduleBufferSettingsCard: View {
    @ObservedObject var vaultStore: VaultStore

    public init(vaultStore: VaultStore) {
        self.vaultStore = vaultStore
    }

    public var body: some View {
        let activeWeekdays = vaultStore.publishPlannerSettings.workingWeekdays
        let uploadLead = vaultStore.publishPlannerSettings.uploadLeadCalendarDays
        let finishLead = vaultStore.publishPlannerSettings.finishBeforeUploadCalendarDays

        OmniSettingsCard(title: "DATE-CHAIN BUFFERS, WORKING WEEKDAYS & CONTINGENCY", icon: .checklist) {
            VStack(alignment: .leading, spacing: 14) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 10)], spacing: 10) {
                    stepperCell(
                        label: "Upload Lead before Publishing",
                        valueText: "\(uploadLead) calendar day\(uploadLead == 1 ? "" : "s") before",
                        value: Binding(
                            get: { vaultStore.publishPlannerSettings.uploadLeadCalendarDays },
                            set: { vaultStore.publishPlannerSettings.uploadLeadCalendarDays = PublishPlannerSettings.clampCalendarLeadDays($0, maxDays: 60) }
                        ),
                        range: 0...60,
                        step: 1
                    )

                    stepperCell(
                        label: "Finish Date before Upload",
                        valueText: "\(finishLead) calendar day\(finishLead == 1 ? "" : "s") before",
                        value: Binding(
                            get: { vaultStore.publishPlannerSettings.finishBeforeUploadCalendarDays },
                            set: { vaultStore.publishPlannerSettings.finishBeforeUploadCalendarDays = PublishPlannerSettings.clampCalendarLeadDays($0, maxDays: 30) }
                        ),
                        range: 0...30,
                        step: 1
                    )

                    doubleStepperCell(
                        label: "Optional Cover & Proof Block",
                        valueText: "\(PublishPlannerEngine.formatNumber(vaultStore.publishPlannerSettings.coverAndProofreadingDays)) workdays",
                        value: Binding(
                            get: { vaultStore.publishPlannerSettings.coverAndProofreadingDays },
                            set: { vaultStore.publishPlannerSettings.coverAndProofreadingDays = PublishPlannerSettings.clampDays($0) }
                        ),
                        range: 0.0...60.0,
                        step: 0.5
                    )

                    doubleStepperCell(
                        label: "Safety Contingency Padding",
                        valueText: "+\(PublishPlannerEngine.formatNumber(vaultStore.publishPlannerSettings.contingencyPercent))%",
                        value: Binding(
                            get: { vaultStore.publishPlannerSettings.contingencyPercent },
                            set: { vaultStore.publishPlannerSettings.contingencyPercent = PublishPlannerSettings.clampContingency($0) }
                        ),
                        range: 0.0...50.0,
                        step: 5.0
                    )
                }

                Divider().overlay(OmniTheme.borderSubtle)

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Working Weekdays (\(activeWeekdays.count) day\(activeWeekdays.count == 1 ? "" : "s") / week)")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                        Spacer()
                        Button("Mon–Fri (5d)") {
                            vaultStore.publishPlannerSettings.workingWeekdays = [2, 3, 4, 5, 6]
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(OmniTheme.highlight)
                        .pointingHandCursor()

                        Button("Every Day (7d)") {
                            vaultStore.publishPlannerSettings.workingWeekdays = Set(1...7)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(OmniTheme.highlight)
                        .pointingHandCursor()
                    }

                    HStack(spacing: 8) {
                        ForEach(PublishPlannerSettings.orderedWeekdaysDisplay(), id: \.weekday) { entry in
                            let isOn = activeWeekdays.contains(entry.weekday)
                            Button {
                                var copy = activeWeekdays
                                if copy.contains(entry.weekday) {
                                    guard copy.count > 1 else { return }
                                    copy.remove(entry.weekday)
                                } else {
                                    copy.insert(entry.weekday)
                                }
                                vaultStore.publishPlannerSettings.workingWeekdays = copy
                            } label: {
                                Text(entry.shortName)
                                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(isOn ? .white : OmniTheme.textMuted)
                                    .frame(width: 48, height: 32)
                                    .background(RoundedRectangle(cornerRadius: 8).fill(isOn ? OmniTheme.burgundy.opacity(0.9) : OmniTheme.bgCard.opacity(0.45)))
                                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(isOn ? OmniTheme.highlight.opacity(0.75) : OmniTheme.borderSubtle, lineWidth: 0.9))
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                        }
                    }
                }
            }
        }
    }
}

public struct PlannerRiskAndPrintUnitSettingsCard: View {
    @ObservedObject var vaultStore: VaultStore

    public init(vaultStore: VaultStore) {
        self.vaultStore = vaultStore
    }

    public var body: some View {
        let onTrackDays = vaultStore.publishPlannerSettings.onTrackBufferDays

        OmniSettingsCard(title: "RISK THRESHOLDS & PRINT MEASUREMENT UNITS", icon: .cover) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("On-Track Spare Buffer Threshold")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)
                        Text("ON TRACK when buffer ≥ \(PublishPlannerEngine.formatNumber(onTrackDays))d · TIGHT when 0–\(PublishPlannerEngine.formatNumber(onTrackDays))d · BEHIND when < 0d")
                            .font(.system(size: 11))
                            .foregroundColor(OmniTheme.textSecondary)
                    }

                    Spacer()

                    OmniStepper(
                        value: Binding(
                            get: { vaultStore.publishPlannerSettings.onTrackBufferDays },
                            set: { vaultStore.publishPlannerSettings.onTrackBufferDays = PublishPlannerSettings.clampDays($0) }
                        ),
                        in: 0.0...60.0,
                        step: 1.0
                    )

                    Text("\(PublishPlannerEngine.formatNumber(onTrackDays))d")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(OmniTheme.statusSuccess)
                        .frame(width: 44, alignment: .trailing)
                }

                Divider().overlay(OmniTheme.borderSubtle)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Default Measurement Unit in Publish → Cover & Print Specs")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)

                    OmniSegmentedPicker(
                        selection: $vaultStore.publishPlannerSettings.defaultPrintUnit,
                        options: PrintMeasurementUnit.allCases.map { ($0, $0.displayName) }
                    )
                    .frame(maxWidth: 320)
                }
            }
        }
    }
}

// MARK: - Private Shared Stepper Helpers

private func stepperCell(
    label: String,
    valueText: String,
    value: Binding<Int>,
    range: ClosedRange<Int>,
    step: Int
) -> some View {
    HStack {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(OmniTheme.textPrimary)
            Text(valueText)
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(OmniTheme.highlight)
        }
        Spacer()
        OmniStepper(value: value, in: range, step: step)
    }
    .padding(10)
    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.45)))
    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
}

private func doubleStepperCell(
    label: String,
    valueText: String,
    value: Binding<Double>,
    range: ClosedRange<Double>,
    step: Double
) -> some View {
    HStack {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(OmniTheme.textPrimary)
            Text(valueText)
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(OmniTheme.highlight)
        }
        Spacer()
        OmniStepper(value: value, in: range, step: step)
    }
    .padding(10)
    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.45)))
    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
}
