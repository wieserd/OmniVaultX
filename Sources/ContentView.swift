import SwiftUI
import AppKit

public struct ContentView: View {
    @ObservedObject var navState: NavigationState
    @ObservedObject var vaultStore: VaultStore
    @ObservedObject var w2Store: Workspace2Store
    @ObservedObject var w3Store: Workspace3Store
    @ObservedObject var slStore: SceneLabStore

    @State private var mascotImage: NSImage? = nil
    @State private var brandIcon: NSImage? = nil
    @State private var didSetInitialMode: Bool = false

    public init(
        navState: NavigationState,
        vaultStore: VaultStore,
        w2Store: Workspace2Store,
        w3Store: Workspace3Store,
        slStore: SceneLabStore
    ) {
        self.navState = navState
        self.vaultStore = vaultStore
        self.w2Store = w2Store
        self.w3Store = w3Store
        self.slStore = slStore
    }

    public var body: some View {
        GeometryReader { geo in
            ZStack {
                backdropLayer(size: geo.size)

                HStack(spacing: 12) {
                    if navState.activeWorkspace == .workspace2 {
                        Workspace2ShellView(
                            navState: navState,
                            vaultStore: vaultStore,
                            w2Store: w2Store,
                            brandIcon: brandIcon
                        )
                        .transition(.opacity)
                    } else if navState.activeWorkspace == .workspace4 {
                        SceneLabShellView(
                            navState: navState,
                            vaultStore: vaultStore,
                            slStore: slStore,
                            brandIcon: brandIcon
                        )
                        .transition(.opacity)
                    } else {
                        LeftIconRailView(navState: navState, vaultStore: vaultStore, brandIcon: brandIcon)

                        if navState.isBlankWorkspace {
                            if navState.isWorkspaceSettingsOpen {
                                VStack(spacing: 12) {
                                    TopHeaderStripView(navState: navState, vaultStore: vaultStore, w3Store: w3Store)
                                    SettingsView(vaultStore: vaultStore, navState: navState)
                                }
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .transition(.opacity)
                            } else {
                                Color.clear
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    .obsidianGlassPanel(cornerRadius: 18, fillOpacity: 0.48)
                                    .transition(.opacity)
                            }
                        } else if navState.isStandbyActive {
                            StandbyOverlayView(vaultStore: vaultStore)
                                .transition(.opacity)
                        } else {
                            VStack(spacing: 12) {
                                TopHeaderStripView(navState: navState, vaultStore: vaultStore, w3Store: w3Store)
                                mainCanvasView
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .transition(.opacity)

                            if navState.shouldShowInspector {
                                RightInspectorView(navState: navState, vaultStore: vaultStore, w3Store: w3Store)
                                    .transition(.move(edge: .trailing).combined(with: .opacity))
                            }
                        }
                    }
                }
                .padding(EdgeInsets(top: 38, leading: 14, bottom: 14, trailing: 14))
                .overlay(alignment: .top) {
                    if navState.isStudioWorkspace && !navState.isStandbyActive && vaultStore.selectedProject != nil {
                        TitlebarStatusPillView(navState: navState, vaultStore: vaultStore, w3Store: w3Store)
                            .padding(.top, 6)
                            .padding(.horizontal, 92)
                            .transition(.opacity)
                    }
                }

                if navState.isProjectSwitcherOpen && (navState.isStudioWorkspace || navState.activeWorkspace == .workspace2 || navState.isWorkspaceSettingsOpen) && !navState.isStandbyActive {
                    ProjectSwitcherDropdownView(navState: navState, vaultStore: vaultStore)
                        .transition(.opacity)
                        .zIndex(50)
                }

                if navState.isStudioWorkspace && navState.isQuickJumpOpen {
                    QuickJumpOverlayView(navState: navState, vaultStore: vaultStore)
                        .transition(.opacity)
                        .zIndex(100)
                }

                if let qlAsset = vaultStore.quickLookAsset {
                    AssetQuickLookOverlayView(vaultStore: vaultStore, asset: qlAsset)
                        .transition(.opacity)
                        .zIndex(150)
                }

                if let renameAsset = vaultStore.renamingAsset {
                    RenameAssetModalView(vaultStore: vaultStore, asset: renameAsset)
                        .transition(.opacity)
                        .zIndex(160)
                }

                if let renameBatch = vaultStore.batchRenameAssetsTarget {
                    BatchRenameModalView(vaultStore: vaultStore, assets: renameBatch)
                        .transition(.opacity)
                        .zIndex(162)
                }

                if let proposals = vaultStore.autoTagProposals {
                    AutoTagPreviewModalView(vaultStore: vaultStore, proposals: proposals)
                        .transition(.opacity)
                        .zIndex(165)
                }

                if vaultStore.isVaultHealthModalOpen {
                    VaultHealthModalView(vaultStore: vaultStore, navState: navState)
                        .transition(.opacity)
                        .zIndex(168)
                }

                if let conflict = vaultStore.storyConflictQueue.first {
                    StoryConflictModalView(vaultStore: vaultStore, conflict: conflict)
                        .transition(.opacity)
                        .zIndex(170)
                }

                if let progressState = vaultStore.batchProgress, progressState.isOverlayVisible {
                    BatchProgressOverlayView(vaultStore: vaultStore, state: progressState)
                        .transition(.opacity)
                        .zIndex(180)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .overlay(alignment: .bottom) {
                if let toast = vaultStore.toastMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(OmniTheme.statusSuccess)
                            .font(.system(size: 12, weight: .bold))
                        Text(toast)
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(
                        Capsule()
                            .fill(Color.black.opacity(0.88))
                            .overlay(Capsule().stroke(OmniTheme.highlight.opacity(0.45), lineWidth: 1.0))
                            .shadow(color: Color.black.opacity(0.55), radius: 10, y: 5)
                    )
                    .padding(.bottom, 26)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(200)
                }
            }
        }
        .ignoresSafeArea()
        .animation(.smooth(duration: 0.25), value: navState.shouldShowInspector)
        .animation(.smooth(duration: 0.25), value: navState.isStandbyActive)
        .animation(.smooth(duration: 0.22), value: navState.activeWorkspace)
        .animation(.smooth(duration: 0.2), value: navState.isWorkspaceSettingsOpen)
        .animation(.smooth(duration: 0.2), value: navState.w2ActiveTab)
        .animation(.smooth(duration: 0.2), value: navState.isW2InspectorVisible)
        .animation(.smooth(duration: 0.2), value: navState.activeMode)
        .animation(.smooth(duration: 0.2), value: navState.activeSubTab.id)
        .animation(.smooth(duration: 0.16), value: navState.isProjectSwitcherOpen)
        .animation(.smooth(duration: 0.18), value: navState.isQuickJumpOpen)
        .animation(.smooth(duration: 0.18), value: vaultStore.quickLookAsset?.id)
        .animation(.smooth(duration: 0.16), value: vaultStore.renamingAsset?.id)
        .animation(.smooth(duration: 0.16), value: vaultStore.batchRenameAssetsTarget != nil)
        .animation(.smooth(duration: 0.16), value: vaultStore.autoTagProposals != nil)
        .animation(.smooth(duration: 0.16), value: vaultStore.isVaultHealthModalOpen)
        .animation(.smooth(duration: 0.16), value: vaultStore.storyConflictQueue.first?.id)
        .animation(.smooth(duration: 0.16), value: vaultStore.batchProgress?.isOverlayVisible ?? false)
        .animation(.spring(response: 0.3, dampingFraction: 0.78), value: vaultStore.toastMessage)
        .onAppear {
            loadThemeImages()
            if !didSetInitialMode {
                didSetInitialMode = true
                if !vaultStore.assets.isEmpty && vaultStore.triageItems.isEmpty {
                    navState.activeMode = .vault
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            vaultStore.syncExternalFileChanges(silentIfNone: true)
        }
        .onReceive(NotificationCenter.default.publisher(for: .omniVaultXEscapePressed)) { _ in
            withAnimation(.smooth(duration: 0.18)) {
                if vaultStore.isVaultHealthModalOpen {
                    vaultStore.isVaultHealthModalOpen = false
                } else if vaultStore.autoTagProposals != nil {
                    vaultStore.autoTagProposals = nil
                } else if vaultStore.batchRenameAssetsTarget != nil {
                    vaultStore.batchRenameAssetsTarget = nil
                } else if !vaultStore.storyConflictQueue.isEmpty {
                    vaultStore.resolveCurrentConflict(.cancel)
                } else if vaultStore.renamingAsset != nil {
                    vaultStore.renamingAsset = nil
                } else if vaultStore.quickLookAsset != nil {
                    vaultStore.quickLookAsset = nil
                } else {
                    navState.handleEscape()
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .omniVaultXSpacePressed)) { _ in
            guard navState.isStudioWorkspace,
                  !navState.isQuickJumpOpen,
                  vaultStore.batchProgress?.isOverlayVisible != true,
                  !vaultStore.isVaultHealthModalOpen,
                  vaultStore.autoTagProposals == nil,
                  vaultStore.batchRenameAssetsTarget == nil,
                  vaultStore.storyConflictQueue.isEmpty,
                  vaultStore.renamingAsset == nil,
                  !navState.isStandbyActive else { return }

            withAnimation(.smooth(duration: 0.16)) {
                if vaultStore.quickLookAsset != nil {
                    vaultStore.quickLookAsset = nil
                } else if navState.activeMode == .vault, let asset = vaultStore.focusedVaultAsset {
                    vaultStore.quickLookAsset = asset
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .omniVaultXTriageHotkey)) { notification in
            guard navState.isStudioWorkspace,
                  navState.activeMode == .triage,
                  vaultStore.batchProgress?.isOverlayVisible != true,
                  !navState.isQuickJumpOpen,
                  !vaultStore.isVaultHealthModalOpen,
                  vaultStore.autoTagProposals == nil,
                  vaultStore.batchRenameAssetsTarget == nil,
                  vaultStore.storyConflictQueue.isEmpty,
                  vaultStore.renamingAsset == nil,
                  vaultStore.quickLookAsset == nil,
                  !navState.isStandbyActive,
                  let key = notification.userInfo?["key"] as? String else { return }

            switch key {
            case "k": vaultStore.markFocusedTriageAndAdvance(.keep)
            case "x": vaultStore.markFocusedTriageAndAdvance(.reject)
            case "u": vaultStore.markFocusedTriageAndAdvance(.undecided)
            case "left": vaultStore.stepFocusedTriage(delta: -1)
            case "right": vaultStore.stepFocusedTriage(delta: 1)
            default: break
            }
        }
        .alert(
            "Move Image to Trash?",
            isPresented: Binding(
                get: { vaultStore.trashConfirmAsset != nil },
                set: { if !$0 { vaultStore.trashConfirmAsset = nil } }
            ),
            presenting: vaultStore.trashConfirmAsset
        ) { asset in
            Button("Move to Trash", role: .destructive) {
                vaultStore.moveAssetToTrash(asset)
            }
            Button("Cancel", role: .cancel) {
                vaultStore.trashConfirmAsset = nil
            }
        } message: { asset in
            Text("'\(asset.filename)' will be moved to the macOS Trash and removed from the Vault.")
        }
        .alert(
            "Move Selected Images to Trash?",
            isPresented: Binding(
                get: { vaultStore.batchTrashConfirmAssets != nil },
                set: { if !$0 { vaultStore.batchTrashConfirmAssets = nil } }
            ),
            presenting: vaultStore.batchTrashConfirmAssets
        ) { batch in
            Button("Move \(batch.count) to Trash", role: .destructive) {
                vaultStore.moveAssetsToTrash(batch)
            }
            Button("Cancel", role: .cancel) {
                vaultStore.batchTrashConfirmAssets = nil
            }
        } message: { batch in
            Text("\(batch.count) selected image(s) will be moved to the macOS Trash and removed from the Vault.")
        }
    }

    @ViewBuilder
    private var mainCanvasView: some View {
        switch navState.activeMode {
        case .triage:
            TriageView(vaultStore: vaultStore, navState: navState)
        case .vault:
            VaultBrowserView(vaultStore: vaultStore, navState: navState)
        case .characters:
            CharactersStudioView(vaultStore: vaultStore, navState: navState, w3Store: w3Store)
        case .settings:
            SettingsView(vaultStore: vaultStore, navState: navState)
        case .story:
            StoryStudioView(vaultStore: vaultStore, navState: navState, w3Store: w3Store)
        case .finish:
            FinishStudioView(vaultStore: vaultStore, navState: navState)
        case .publish:
            PublishAffinityView(vaultStore: vaultStore, navState: navState, w3Store: w3Store)
        }
    }

    // MARK: - Full-Bleed Atmospheric Backdrop

    @ViewBuilder
    private func backdropLayer(size: CGSize) -> some View {
        let topVeil = navState.isStandbyActive ? 0.36 : 0.62
        let midVeil = navState.isStandbyActive ? 0.15 : 0.44
        let bottomVeil = navState.isStandbyActive ? 0.62 : 0.76

        ZStack {
            OmniTheme.bgDeep

            if let image = mascotImage {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height)
                    .clipped()
            }

            LinearGradient(
                stops: [
                    .init(color: Color.black.opacity(topVeil), location: 0.0),
                    .init(color: OmniTheme.bgDeep.opacity(midVeil), location: 0.45),
                    .init(color: OmniTheme.bgDeep.opacity(bottomVeil), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            RadialGradient(
                colors: [
                    OmniTheme.burgundy.opacity(navState.isStandbyActive ? 0.24 : 0.32),
                    OmniTheme.crimson.opacity(navState.isStandbyActive ? 0.10 : 0.14),
                    Color.clear
                ],
                center: .center,
                startRadius: 90,
                endRadius: max(size.width, size.height) * 0.65
            )
        }
        .frame(width: size.width, height: size.height)
    }

    // MARK: - Bundled Theme Asset Loading

    private func loadThemeImages() {
        if mascotImage == nil {
            mascotImage = loadBundledImage(name: "mascot", ext: "jpg", fallbackFile: "Resources/mascot.jpg")
        }
        if brandIcon == nil {
            brandIcon = loadBundledImage(name: "AppIcon_1024", ext: "png", fallbackFile: "Resources/AppIcon_1024.png")
                ?? loadBundledImage(name: "AppIcon", ext: "icns", fallbackFile: "AppIcon.icns")
        }
    }

    private func loadBundledImage(name: String, ext: String, fallbackFile: String) -> NSImage? {
        if let bundleURL = Bundle.main.url(forResource: name, withExtension: ext),
           let image = NSImage(contentsOf: bundleURL) {
            return image
        }
        if let resourceURL = Bundle.main.resourceURL?.appendingPathComponent("\(name).\(ext)"),
           let image = NSImage(contentsOf: resourceURL) {
            return image
        }
        if let localImage = NSImage(contentsOfFile: fallbackFile) {
            return localImage
        }
        return nil
    }
}
