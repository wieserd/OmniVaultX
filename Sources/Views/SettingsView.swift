import SwiftUI
import AppKit

public struct SettingsView: View {
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var navState: NavigationState

    @State private var searchQuery: String = ""
    @State private var showSampleJSONPreview: Bool = false

    public init(vaultStore: VaultStore, navState: NavigationState) {
        self.vaultStore = vaultStore
        self.navState = navState
    }

    public var body: some View {
        let trimmedQuery = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)

        VStack(spacing: 0) {
            settingsSearchBar
            Rectangle().fill(OmniTheme.borderSubtle).frame(height: 1)

            Group {
                if !trimmedQuery.isEmpty {
                    searchResultsView(query: trimmedQuery)
                } else {
                    switch navState.activeSubTab.id {
                    case "settings.story":
                        storySettingsTab
                    case "settings.apps":
                        appsAndPublishTab
                    case "settings.planner":
                        plannerSettingsTab
                    case "settings.database":
                        databaseTab
                    case "settings.shortcuts":
                        shortcutsTab
                    case "settings.about":
                        aboutTab
                    default:
                        vaultAndTriageTab
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
        .alert(
            "Restore Database from Backup?",
            isPresented: Binding(
                get: { vaultStore.pendingRestoreBackupURL != nil },
                set: { if !$0 { vaultStore.pendingRestoreBackupURL = nil } }
            ),
            presenting: vaultStore.pendingRestoreBackupURL
        ) { backupURL in
            Button("Create Safety Copy & Restore", role: .destructive) {
                vaultStore.confirmRestoreDatabaseBackup()
            }
            Button("Cancel", role: .cancel) {
                vaultStore.pendingRestoreBackupURL = nil
            }
        } message: { backupURL in
            Text("Restoring '\(backupURL.lastPathComponent)' will replace all projects, chapters, tags, and Story placements with that snapshot. A pre-restore safety backup of your current database is saved automatically beforehand.")
        }
    }

    // MARK: - Cross-Tab Settings Search Bar

    private var settingsSearchBar: some View {
        HStack(spacing: 12) {
            OmniIcon(.settings, size: 13.5, color: OmniTheme.highlight)

            Text("SETTINGS")
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .tracking(1.4)
                .foregroundColor(OmniTheme.textPrimary)

            Rectangle()
                .fill(OmniTheme.borderSubtle)
                .frame(width: 1, height: 18)

            HStack(spacing: 8) {
                Text("CHANGE WORKSPACE")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .tracking(1.0)
                    .foregroundColor(OmniTheme.textMuted)
                    .fixedSize(horizontal: true, vertical: false)

                OmniSegmentedPicker(
                    selection: Binding(
                        get: { navState.activeWorkspace },
                        set: { next in
                            withAnimation(.smooth(duration: 0.22)) {
                                navState.setWorkspace(next)
                            }
                        }
                    ),
                    options: AppWorkspace.allCases.map { ($0, $0.displayName) },
                    fontSize: 10.5,
                    compact: true
                )
                .frame(width: 392)
            }

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                OmniIcon(.search, size: 11.5, color: OmniTheme.textMuted)
                TextField("Search settings across all 7 tabs (e.g. workspace, planner, bubbles, affinity, icc)…", text: $searchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .foregroundColor(OmniTheme.textPrimary)
                if !searchQuery.isEmpty {
                    Button {
                        searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11.5))
                            .foregroundColor(OmniTheme.textMuted)
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: 320)
            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.68)))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(OmniTheme.bgDeep.opacity(0.35))
    }

    private func searchResultsView(query: String) -> some View {
        let matches = SettingsSearchEntry.allEntries.filter { $0.matches(query: query) }

        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("MATCHING SETTINGS (\(matches.count))")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.3)
                        .foregroundColor(OmniTheme.textSecondary)
                    Spacer()
                    Button("Clear Search") {
                        searchQuery = ""
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(OmniTheme.highlight)
                    .pointingHandCursor()
                }

                if matches.isEmpty {
                    VStack(spacing: 10) {
                        OmniIcon(.search, size: 26, color: OmniTheme.textMuted)
                        Text("No Settings Match '\(query)'")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(OmniTheme.textPrimary)
                        Text("Try keywords like vault, triage, template, quota, planner, bubbles, spine, affinity, icc, backup, vacuum, or shortcut.")
                            .font(.system(size: 11.5))
                            .foregroundColor(OmniTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 48)
                } else {
                    ForEach(matches) { entry in
                        Button {
                            searchQuery = ""
                            navState.openSubTab(entry.tabId, in: .settings)
                        } label: {
                            HStack(spacing: 12) {
                                OmniIcon(entry.icon, size: 15, color: OmniTheme.highlight)
                                    .frame(width: 28, height: 28)
                                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.burgundy.opacity(0.45)))

                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 8) {
                                        Text(entry.title)
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundColor(OmniTheme.textPrimary)
                                        Text(entry.tabTitle.uppercased())
                                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                                            .foregroundColor(OmniTheme.highlight)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill(OmniTheme.burgundy.opacity(0.5)))
                                    }
                                    Text(entry.summary)
                                        .font(.system(size: 11.5))
                                        .foregroundColor(OmniTheme.textSecondary)
                                }

                                Spacer()

                                Text("Open in \(entry.tabTitle) →")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(OmniTheme.textSecondary)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 12).fill(OmniTheme.bgDeep.opacity(0.55)))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }
            }
            .padding(22)
        }
    }

    // MARK: - 1. Vault & Triage Tab (`settings.vault`)

    private var vaultAndTriageTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                OmniSettingsCard(title: "MANAGED VAULT LOCATION", icon: .folder) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("All kept Triage images and Beat drops are stored cleanly organized inside this folder.")
                            .font(.system(size: 12))
                            .foregroundColor(OmniTheme.textSecondary)

                        HStack(spacing: 10) {
                            Text(vaultStore.managedVaultPath)
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundColor(OmniTheme.textPrimary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.65)))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))

                            Button("Choose Folder…") {
                                vaultStore.chooseManagedVaultFolder()
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                            .pointingHandCursor()

                            Button("Reveal in Finder") {
                                let url = URL(fileURLWithPath: vaultStore.managedVaultPath, isDirectory: true)
                                try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                                vaultStore.revealInFinder(url)
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(OmniTheme.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                            .pointingHandCursor()
                        }

                        Divider().overlay(OmniTheme.borderSubtle)

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Active Project Folder (\(vaultStore.selectedProject?.name ?? "Default")) — each project stores new images in its own isolated subfolder:")
                                .font(.system(size: 11))
                                .foregroundColor(OmniTheme.textMuted)

                            HStack(spacing: 10) {
                                Text(vaultStore.activeProjectVaultPath)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(OmniTheme.textSecondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.5)))
                                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                                Button("Reveal Project Folder") {
                                    let url = URL(fileURLWithPath: vaultStore.activeProjectVaultPath, isDirectory: true)
                                    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                                    vaultStore.revealInFinder(url)
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(OmniTheme.textPrimary)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                                .pointingHandCursor()
                            }
                        }
                    }
                }

                OmniSettingsCard(title: "TRIAGE BEHAVIOR", icon: .inbox) {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("On 'Keep' (Commit to Vault)")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)

                            OmniSegmentedPicker(
                                selection: $vaultStore.importAction,
                                options: TriageImportAction.allCases.map { ($0, $0.label) }
                            )
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("On 'Reject' (Cleanup)")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)

                            OmniSegmentedPicker(
                                selection: $vaultStore.rejectAction,
                                options: TriageRejectAction.allCases.map { ($0, $0.label) }
                            )
                        }

                        Divider().overlay(OmniTheme.borderSubtle)

                        Toggle(isOn: $vaultStore.includeSubfoldersOnImport) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Include Subfolders on Folder Import")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                Text("When enabled, choosing or dropping a folder recursively imports PNG/JPG/WebP images from all nested subfolders (skipping hidden files).")
                                    .font(.system(size: 11))
                                    .foregroundColor(OmniTheme.textSecondary)
                            }
                        }
                        .toggleStyle(.switch)
                        .tint(OmniTheme.highlight)

                        Divider().overlay(OmniTheme.borderSubtle)

                        Toggle(isOn: $vaultStore.autoRouteOmniVaultImagesToVault) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Auto-Route OmniVaultX Images to Vault")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                Text("Images containing embedded OmniVaultX metadata (PNG iTXt / JPEG IPTC) are imported straight into the Vault with their tags, character, and original filename preserved; new images remain in Triage.")
                                    .font(.system(size: 11))
                                    .foregroundColor(OmniTheme.textSecondary)
                            }
                        }
                        .toggleStyle(.switch)
                        .tint(OmniTheme.highlight)
                    }
                }

                OmniSettingsCard(title: "DATA INTEGRITY & RENAMING", icon: .shield) {
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle(isOn: $vaultStore.autoRenameOnCommit) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Auto-Rename on Commit")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                Text("Example: lilith_burger_kaserne_a7f3.png")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(OmniTheme.highlight)
                            }
                        }
                        .toggleStyle(.switch)
                        .tint(OmniTheme.highlight)

                        Divider().overlay(OmniTheme.borderSubtle)

                        Toggle(isOn: $vaultStore.autoEmbedMetadataOnCommit) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Lossless Metadata Embedding (PNG iTXt / JPEG IPTC)")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                Text("Writes Character, Tags & OmniVault ID directly inside image files while preserving existing AI prompts.")
                                    .font(.system(size: 11))
                                    .foregroundColor(OmniTheme.textSecondary)
                            }
                        }
                        .toggleStyle(.switch)
                        .tint(OmniTheme.highlight)

                        Divider().overlay(OmniTheme.borderSubtle)

                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Vault Health & Metadata Integrity Audit")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                Text("Check for missing disk files, stripped embedded metadata, untagged images, or missing prompts.")
                                    .font(.system(size: 11))
                                    .foregroundColor(OmniTheme.textSecondary)
                            }
                            Spacer()
                            Button("Open Vault Overview & Audit →") {
                                vaultStore.vaultOverviewMode = .statusHealth
                                navState.openSubTab("vault.overview", in: .vault)
                                vaultStore.runVaultHealthScan()
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                            .pointingHandCursor()
                        }
                    }
                }

                VaultAuditThresholdsCard(vaultStore: vaultStore)
            }
            .padding(22)
        }
    }

    // MARK: - 2. Story Settings Tab (`settings.story`)

    private var storySettingsTab: some View {
        let customDir = StoryTemplateCatalog.customTemplatesDirectory()

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                OmniSettingsCard(title: "STORY TEMPLATE", icon: .storyTemplate) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Story Templates use schema v1.1.0 (`omnivault.story-template`) to define chapters, fixed page counts, beats, required cast (`requiredCharacters`), auto-created `customTags`, and placed-only `storyQuotas` / per-chapter `quotas` across all \(TagTaxonomy.categories.count) tag categories (including Objects & Props).")
                            .font(.system(size: 12))
                            .foregroundColor(OmniTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        HStack(spacing: 10) {
                            Button {
                                vaultStore.downloadSampleStoryTemplateJSON()
                            } label: {
                                HStack(spacing: 6) {
                                    OmniIcon(.externalLink, size: 11.5, color: .white)
                                    Text("Download Sample JSON…")
                                        .font(.system(size: 11.5, weight: .bold))
                                        .foregroundColor(.white)
                                }
                                .padding(.horizontal, 13)
                                .padding(.vertical, 8)
                                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()

                            Button {
                                vaultStore.copySampleStoryTemplateJSON()
                            } label: {
                                HStack(spacing: 5) {
                                    OmniIcon(.copy, size: 11, color: OmniTheme.textPrimary)
                                    Text("Copy Sample JSON")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundColor(OmniTheme.textPrimary)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.65)))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()

                            Button {
                                vaultStore.exportCurrentStoryAsTemplateJSON()
                            } label: {
                                Text("Export Current Story…")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(OmniTheme.textPrimary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.65)))
                                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()

                            Spacer()

                            Button {
                                withAnimation(.smooth(duration: 0.16)) {
                                    showSampleJSONPreview.toggle()
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: showSampleJSONPreview ? "chevron.up" : "chevron.down")
                                        .font(.system(size: 10, weight: .bold))
                                    Text(showSampleJSONPreview ? "Hide JSON Preview" : "Show JSON Preview")
                                        .font(.system(size: 11, weight: .semibold))
                                }
                                .foregroundColor(OmniTheme.textSecondary)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 8)
                                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()

                            Button {
                                navState.openSubTab("story.templates", in: .story)
                            } label: {
                                Text("Open Story Templates →")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(OmniTheme.highlight)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.burgundy.opacity(0.45)))
                                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.9))
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                        }

                        if showSampleJSONPreview {
                            let sampleJSON = StoryTemplateCatalog.sampleQuotaTemplateJSONString()
                            VStack(alignment: .leading, spacing: 6) {
                                Text("SAMPLE V1.1.0 TEMPLATE JSON PREVIEW (200 PAGES · CAST · OBJECTS & PROPS · CUSTOM TAGS)")
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .tracking(1.1)
                                    .foregroundColor(OmniTheme.textMuted)

                                ScrollView {
                                    Text(sampleJSON)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(OmniTheme.textPrimary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .textSelection(.enabled)
                                        .padding(10)
                                }
                                .frame(height: 240)
                                .background(RoundedRectangle(cornerRadius: 9).fill(OmniTheme.bgDeep.opacity(0.78)))
                                .overlay(RoundedRectangle(cornerRadius: 9).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                            }
                        }
                    }
                }

                OmniSettingsCard(title: "CUSTOM TEMPLATE LIBRARY", icon: .folder) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Imported JSON templates stay persisted here across app restarts (\(vaultStore.customTemplates.count) custom template(s) loaded).")
                            .font(.system(size: 12))
                            .foregroundColor(OmniTheme.textSecondary)

                        HStack(spacing: 10) {
                            Text(customDir.path)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(OmniTheme.textSecondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))

                            Button("Reveal in Finder") {
                                try? FileManager.default.createDirectory(at: customDir, withIntermediateDirectories: true)
                                vaultStore.revealInFinder(customDir)
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(OmniTheme.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                            .pointingHandCursor()
                        }

                        if !vaultStore.customTemplates.isEmpty {
                            VStack(spacing: 6) {
                                ForEach(vaultStore.customTemplates) { doc in
                                    HStack(spacing: 10) {
                                        OmniIcon(.storyTemplate, size: 11, color: OmniTheme.highlight)
                                        Text(doc.template.name)
                                            .font(.system(size: 11.5, weight: .semibold))
                                            .foregroundColor(OmniTheme.textPrimary)
                                            .lineLimit(1)
                                        Text("\(doc.sections.count) ch · \(doc.totalQuotaRuleCount) quota(s)")
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundColor(OmniTheme.textMuted)
                                        Spacer()
                                        Button {
                                            vaultStore.deleteCustomTemplate(doc)
                                        } label: {
                                            OmniIcon(.trash, size: 11, color: OmniTheme.textMuted)
                                        }
                                        .buttonStyle(.plain)
                                        .pointingHandCursor()
                                        .help("Delete custom template '\(doc.template.name)'")
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(RoundedRectangle(cornerRadius: 7).fill(OmniTheme.bgCard.opacity(0.45)))
                                }
                            }
                        }
                    }
                }

                StoryDoctorThresholdsCard(vaultStore: vaultStore)
                StoryBoardQuotaDefaultsCard(vaultStore: vaultStore)
            }
            .padding(22)
        }
    }

    // MARK: - 3. Apps & Publish Tab (`settings.apps`)

    private var appsAndPublishTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                graphicEditorSettingsCard

                OmniSettingsCard(title: "AFFINITY EXPORT FOLDER", icon: .cover) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Numbered chapter folders for Affinity are synced here via fast APFS hardlinks (with automatic edit pull-back).")
                            .font(.system(size: 12))
                            .foregroundColor(OmniTheme.textSecondary)

                        HStack(spacing: 10) {
                            Text(vaultStore.affinityExportPath)
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundColor(OmniTheme.textPrimary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.65)))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))

                            Button("Choose Folder…") {
                                vaultStore.chooseAffinityExportFolder()
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                            .pointingHandCursor()

                            Button("Reveal in Finder") {
                                let url = URL(fileURLWithPath: vaultStore.affinityExportPath, isDirectory: true)
                                try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                                vaultStore.revealInFinder(url)
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(OmniTheme.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                            .pointingHandCursor()
                        }
                    }
                }

                PublishDefaultsSettingsCard(vaultStore: vaultStore)
            }
            .padding(22)
        }
    }

    // MARK: - 4. Publication Planner Settings Tab (`settings.planner`)

    private var plannerSettingsTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                PlannerVelocitiesSettingsCard(vaultStore: vaultStore)
                PlannerScheduleBufferSettingsCard(vaultStore: vaultStore)
                PlannerRiskAndPrintUnitSettingsCard(vaultStore: vaultStore)

                HStack {
                    Text("Project-specific target dates, lettering progress, and cover/spine measurements are managed in Publish.")
                        .font(.system(size: 11.5))
                        .foregroundColor(OmniTheme.textSecondary)
                    Spacer()
                    Button("Open Publish → Overview") {
                        navState.openSubTab("publish.overview", in: .publish)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(OmniTheme.highlight)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.burgundy.opacity(0.45)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.9))
                    .pointingHandCursor()
                }
                .padding(.top, 2)
            }
            .padding(22)
        }
    }

    // MARK: - 5. Database & Maintenance Tab (`settings.database`)

    private var databaseTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                databaseBackupsSettingsCard
                DatabaseMaintenanceSettingsCard(vaultStore: vaultStore)
                ThumbnailCacheSettingsCard(vaultStore: vaultStore)
            }
            .padding(22)
        }
        .onAppear {
            vaultStore.refreshStorageMaintenanceStats()
        }
    }

    // MARK: - Database Backups & Restore Card

    private var databaseBackupsSettingsCard: some View {
        let hasFolder = vaultStore.hasDatabaseBackupFolder
        let inventory = vaultStore.backupInventory

        return OmniSettingsCard(title: "DATABASE BACKUPS", icon: .shield) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text("Automatic WAL-safe SQLite backups run on app launch + every 1 hour (1 retained) and every 10 minutes (2 retained), only when enabled with a chosen folder.")
                        .font(.system(size: 12))
                        .foregroundColor(OmniTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer()

                    if vaultStore.autoBackupEnabled && hasFolder {
                        Text("Active")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.statusSuccess)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(Capsule().fill(OmniTheme.statusSuccess.opacity(0.15)))
                    } else {
                        Text("Off")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.textMuted)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(Capsule().fill(OmniTheme.bgCard.opacity(0.65)))
                    }
                }

                HStack(spacing: 10) {
                    Text(hasFolder ? vaultStore.databaseBackupFolderPath : "No backup folder selected")
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundColor(hasFolder ? OmniTheme.textPrimary : OmniTheme.textMuted)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.65)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))

                    Button("Choose Folder…") {
                        vaultStore.chooseDatabaseBackupFolder()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                    .pointingHandCursor()

                    if hasFolder {
                        Button("Clear") {
                            vaultStore.clearDatabaseBackupFolder()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(OmniTheme.textSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                        .pointingHandCursor()
                    }

                    Button("Reveal in Finder") {
                        guard hasFolder else { return }
                        let url = URL(fileURLWithPath: vaultStore.databaseBackupFolderPath, isDirectory: true)
                        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                        vaultStore.revealInFinder(url)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(OmniTheme.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                    .disabled(!hasFolder)
                    .opacity(hasFolder ? 1.0 : 0.45)
                    .pointingHandCursor()
                }

                Divider().overlay(OmniTheme.borderSubtle)

                VStack(alignment: .leading, spacing: 4) {
                    Toggle(isOn: $vaultStore.autoBackupEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Enable Automatic Backups")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(OmniTheme.textPrimary)
                            Text("Hourly (keeps 1) + Every 10 Minutes (keeps 2) rolling snapshots")
                                .font(.system(size: 11))
                                .foregroundColor(OmniTheme.textSecondary)
                        }
                    }
                    .toggleStyle(.switch)
                    .tint(OmniTheme.highlight)
                    .disabled(!hasFolder)

                    if !hasFolder {
                        Text("Select a backup folder first to enable automatic backups.")
                            .font(.system(size: 10.5))
                            .foregroundColor(OmniTheme.statusWarning)
                    }
                }

                if hasFolder {
                    HStack(spacing: 14) {
                        OmniSettingsStatBadge(
                            label: "LAST HOURLY (KEEP 1)",
                            value: formattedBackupDate(vaultStore.lastHourlyBackupDate)
                        )
                        OmniSettingsStatBadge(
                            label: "LAST 10-MIN (KEEP 2)",
                            value: formattedBackupDate(vaultStore.lastTenMinuteBackupDate)
                        )
                        OmniSettingsStatBadge(
                            label: "SNAPSHOTS IN FOLDER",
                            value: "\(inventory.totalCount)"
                        )
                    }
                }

                if let errMsg = vaultStore.lastBackupErrorMessage {
                    Text("Backup error: \(errMsg)")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(OmniTheme.statusWarning)
                }

                HStack(spacing: 10) {
                    Button {
                        vaultStore.performManualBackupNow()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.down.doc.fill")
                                .font(.system(size: 11))
                            Text("Backup Now")
                        }
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.burgundy.opacity(0.9)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.highlight.opacity(0.5), lineWidth: 0.9))
                    }
                    .buttonStyle(.plain)
                    .disabled(!hasFolder || vaultStore.isPerformingBackupOrRestore)
                    .opacity((!hasFolder || vaultStore.isPerformingBackupOrRestore) ? 0.45 : 1.0)
                    .pointingHandCursor()

                    Button {
                        vaultStore.chooseRestoreBackupFile()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "clock.arrow.circlepath")
                                .font(.system(size: 11))
                            Text("Restore from Backup…")
                        }
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                    }
                    .buttonStyle(.plain)
                    .disabled(vaultStore.isPerformingBackupOrRestore)
                    .opacity(vaultStore.isPerformingBackupOrRestore ? 0.45 : 1.0)
                    .pointingHandCursor()
                }
            }
        }
    }

    private func formattedBackupDate(_ date: Date?) -> String {
        guard let date else { return "Never" }
        return OmniFormatters.mediumDateTime(date)
    }

    // MARK: - Graphic Design Software Card

    private var graphicEditorSettingsCard: some View {
        let resolved = vaultStore.resolvedExternalEditorApp
        let hasCustom = !vaultStore.externalEditorAppPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return OmniSettingsCard(title: "GRAPHIC DESIGN SOFTWARE (AFFINITY / EXTERNAL EDITOR)", icon: .externalLink) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text("Choose the path to Affinity or any other graphic design software used to edit pages and open linked chapter projects.")
                        .font(.system(size: 12))
                        .foregroundColor(OmniTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer()

                    if let resolved {
                        Text(resolved.isCustom ? "Custom: \(resolved.name)" : "Auto: \(resolved.name)")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.statusSuccess)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(Capsule().fill(OmniTheme.statusSuccess.opacity(0.15)))
                    } else {
                        Text("System Default")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(OmniTheme.statusWarning)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(Capsule().fill(OmniTheme.statusWarning.opacity(0.15)))
                    }
                }

                HStack(spacing: 10) {
                    Text(vaultStore.externalEditorPathDisplay)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundColor(OmniTheme.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.65)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))

                    Button("Choose Path of Affinity…") {
                        vaultStore.chooseExternalEditorApp()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.redGradient))
                    .pointingHandCursor()

                    if hasCustom {
                        Button("Reset Auto") {
                            vaultStore.resetExternalEditorApp()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(OmniTheme.highlight)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.burgundy.opacity(0.45)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 0.9))
                        .pointingHandCursor()
                    }

                    if let resolved {
                        Button("Reveal") {
                            vaultStore.revealInFinder(resolved.url)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(OmniTheme.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgDeep.opacity(0.6)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.9))
                        .pointingHandCursor()
                    }
                }
            }
        }
    }

    // MARK: - 5. Keyboard Shortcuts Tab (`settings.shortcuts`)

    private var shortcutsTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                OmniSettingsCard(title: "NAVIGATION & WINDOWS", icon: .terminal) {
                    VStack(spacing: 8) {
                        shortcutRow("Triage (Import & Sort)", key: "⌘1")
                        shortcutRow("Vault (Overview, Assets & 14 Tag Categories)", key: "⌘2")
                        shortcutRow("Characters (Quotas Overview & Roster)", key: "⌘3")
                        shortcutRow("Story (Overview, Templates & Chapters)", key: "⌘4")
                        shortcutRow("Finish (Rework Workbench & Affinity Sync)", key: "⌘5")
                        shortcutRow("Publish (Overview Planner, Cover Specs, Pre-Flight & Manifest)", key: "⌘6")
                        shortcutRow("Settings", key: "⌘,")
                        shortcutRow("Quick Jump Command Palette (↑ / ↓ / Return)", key: "⌘K")
                        shortcutRow("Toggle Right Inspector", key: "⌘\\")
                        shortcutRow("Toggle Mascot Standby", key: "⌘0")
                    }
                }

                OmniSettingsCard(title: "SPEED TRIAGE (FILMSTRIP)", icon: .inbox) {
                    VStack(spacing: 8) {
                        shortcutRow("Keep image & advance", key: "K")
                        shortcutRow("Reject image & advance", key: "X")
                        shortcutRow("Mark undecided/open & advance", key: "U")
                        shortcutRow("Previous / Next image", key: "← / →")
                    }
                }

                OmniSettingsCard(title: "QUICK LOOK & EXTERNAL SYNC", icon: .sparkle) {
                    VStack(spacing: 8) {
                        shortcutRow("Quick Look full-size preview", key: "Space")
                        shortcutRow("Refresh external edits from Affinity", key: "⌘R")
                        shortcutRow("Close overlays / Quick Look", key: "Esc")
                    }
                }
            }
            .padding(22)
        }
    }

    // MARK: - 6. About OmniVaultX Tab (`settings.about`)

    private var appVersionString: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "0.1"
    }

    private var aboutAppIcon: NSImage? {
        if let url = Bundle.main.url(forResource: "AppIcon_1024", withExtension: "png"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        if let resURL = Bundle.main.resourceURL?.appendingPathComponent("AppIcon_1024.png"),
           let img = NSImage(contentsOf: resURL) {
            return img
        }
        if let local = NSImage(contentsOfFile: "Resources/AppIcon_1024.png") {
            return local
        }
        return NSApplication.shared.applicationIconImage
    }

    private var aboutTab: some View {
        ScrollView {
            VStack(spacing: 18) {
                VStack(spacing: 14) {
                    Group {
                        if let icon = aboutAppIcon {
                            Image(nsImage: icon)
                                .resizable()
                                .scaledToFit()
                        } else {
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .fill(OmniTheme.redGradient)
                        }
                    }
                    .frame(width: 112, height: 112)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(OmniTheme.highlight.opacity(0.65), lineWidth: 1.4)
                    )
                    .cyberGlow(color: OmniTheme.highlight, radius: 16, opacity: 0.45)

                    VStack(spacing: 4) {
                        Text("OmniVaultX")
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundColor(OmniTheme.textPrimary)

                        Text("AI Comic Production Studio & Asset Vault")
                            .font(.system(size: 13))
                            .foregroundColor(OmniTheme.textSecondary)
                    }

                    Text("VERSION \(appVersionString)")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .tracking(1.3)
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(OmniTheme.burgundy.opacity(0.85)))
                        .overlay(Capsule().stroke(OmniTheme.highlight.opacity(0.6), lineWidth: 0.9))

                    VStack(spacing: 3) {
                        Text("© 2026 Daniel Wieser")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(OmniTheme.textPrimary)

                        Text("Copyright 2026 Daniel Wieser. All rights reserved.")
                            .font(.system(size: 11.5))
                            .foregroundColor(OmniTheme.textMuted)
                    }
                    .padding(.top, 4)
                }
                .padding(.vertical, 26)
                .padding(.horizontal, 24)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(OmniTheme.bgDeep.opacity(0.5)))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(OmniTheme.borderSubtle, lineWidth: 1.0))

                OmniSettingsCard(title: "APPLICATION DETAILS", icon: .cpu) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 10)], spacing: 10) {
                        aboutDetailTile(label: "VERSION", value: appVersionString)
                        aboutDetailTile(label: "COPYRIGHT", value: "© 2026 Daniel Wieser")
                        aboutDetailTile(label: "PLATFORM", value: "macOS 14+ Native SwiftUI")
                        aboutDetailTile(label: "PDF ENGINE", value: "PyPDF2 Lossless / PDF/X-1a")
                    }
                }
            }
            .padding(22)
        }
    }

    private func aboutDetailTile(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.textMuted)
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundColor(OmniTheme.textPrimary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 8).fill(OmniTheme.bgCard.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
    }

    private func shortcutRow(_ action: String, key: String) -> some View {
        HStack {
            Text(action)
                .font(.system(size: 12.5))
                .foregroundColor(OmniTheme.textPrimary)
            Spacer()
            Text(key)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(OmniTheme.highlight)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 6).fill(OmniTheme.bgCard.opacity(0.75)))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(OmniTheme.borderSubtle, lineWidth: 0.8))
        }
        .padding(.vertical, 2)
    }
}
