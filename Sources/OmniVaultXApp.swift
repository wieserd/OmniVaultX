import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var keyMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 {
                NotificationCenter.default.post(name: .omniVaultXEscapePressed, object: nil)
                return event
            }

            let responder = NSApp.keyWindow?.firstResponder
            let isEditingText = (responder is NSTextView) || (responder is NSTextField)
            let modifiers = event.modifierFlags.intersection([.command, .option, .control])

            if !isEditingText && modifiers.isEmpty {
                if event.keyCode == 49 {
                    NotificationCenter.default.post(name: .omniVaultXSpacePressed, object: nil)
                    return nil
                }
                if event.keyCode == 123 {
                    NotificationCenter.default.post(name: .omniVaultXTriageHotkey, object: nil, userInfo: ["key": "left"])
                    return event
                }
                if event.keyCode == 124 {
                    NotificationCenter.default.post(name: .omniVaultXTriageHotkey, object: nil, userInfo: ["key": "right"])
                    return event
                }
                if let ch = event.charactersIgnoringModifiers?.lowercased(), ["k", "x", "u"].contains(ch) {
                    NotificationCenter.default.post(name: .omniVaultXTriageHotkey, object: nil, userInfo: ["key": ch])
                    return event
                }
            }
            return event
        }

        DispatchQueue.main.async {
            guard let window = NSApp.windows.first else { return }
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.styleMask.insert(.fullSizeContentView)
            window.isMovableByWindowBackground = true
            window.backgroundColor = NSColor(
                red: 0x10 / 255.0,
                green: 0x0D / 255.0,
                blue: 0x10 / 255.0,
                alpha: 1.0
            )
            window.center()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct OmniVaultXApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var navState: NavigationState
    @StateObject private var vaultStore: VaultStore
    @StateObject private var w2Store: Workspace2Store
    @StateObject private var w3Store: Workspace3Store
    @StateObject private var slStore: SceneLabStore

    init() {
        if CommandLine.arguments.contains("--verify") {
            fflush(stdout)
            Task.detached {
                do {
                    try await CoreVerifier.run()
                    fflush(stdout)
                    exit(0)
                } catch {
                    print("Verification failed: \(error)")
                    fflush(stdout)
                    exit(1)
                }
            }
            while true {
                RunLoop.current.run(mode: .default, before: Date(timeIntervalSinceNow: 0.1))
            }
        }
        let nav = NavigationState()
        let store = VaultStore()
        let w2 = Workspace2Store(vaultStore: store)
        let w3 = Workspace3Store(vaultStore: store, w2Store: w2)
        let sl = SceneLabStore(vaultStore: store)
        _navState = StateObject(wrappedValue: nav)
        _vaultStore = StateObject(wrappedValue: store)
        _w2Store = StateObject(wrappedValue: w2)
        _w3Store = StateObject(wrappedValue: w3)
        _slStore = StateObject(wrappedValue: sl)
    }

    var body: some Scene {
        WindowGroup {
            ContentView(navState: navState, vaultStore: vaultStore, w2Store: w2Store, w3Store: w3Store, slStore: slStore)
                .preferredColorScheme(.dark)
                .frame(minWidth: 1120, minHeight: 680)
                .background(OmniTheme.bgDeep)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1440, height: 900)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About OmniVaultX") {
                    withAnimation(.smooth(duration: 0.22)) {
                        navState.openSubTab("settings.about", in: .settings)
                    }
                }
            }

            CommandGroup(replacing: .appSettings) {
                Button("Settings...") {
                    withAnimation(.smooth(duration: 0.22)) {
                        if navState.isBlankWorkspace {
                            navState.toggleBlankWorkspaceSettings()
                        } else if navState.activeWorkspace == .workspace2 {
                            navState.selectW2Tab(.settings)
                        } else if navState.activeWorkspace == .workspace4 {
                            navState.selectSLTab(.appSettings)
                        } else {
                            navState.selectMode(.settings)
                        }
                    }
                }
                .keyboardShortcut(",", modifiers: .command)
            }

            CommandMenu("Navigate") {
                Button("Triage / Dashboard") {
                    withAnimation(.smooth(duration: 0.22)) {
                        if navState.activeWorkspace == .workspace2 {
                            navState.selectW2Tab(.dashboard)
                        } else if navState.activeWorkspace == .workspace4 {
                            navState.selectSLTab(.projects)
                        } else {
                            navState.selectMode(.triage)
                        }
                    }
                }
                .keyboardShortcut("1", modifiers: .command)
                .disabled(navState.isBlankWorkspace)

                Button("Vault / Characters") {
                    withAnimation(.smooth(duration: 0.22)) {
                        if navState.activeWorkspace == .workspace2 {
                            navState.selectW2Tab(.characters)
                        } else if navState.activeWorkspace == .workspace4 {
                            navState.selectSLTab(.roulette)
                        } else {
                            navState.selectMode(.vault)
                        }
                    }
                }
                .keyboardShortcut("2", modifiers: .command)
                .disabled(navState.isBlankWorkspace)

                Button("Characters / Planner") {
                    withAnimation(.smooth(duration: 0.22)) {
                        if navState.activeWorkspace == .workspace2 {
                            navState.selectW2Tab(.planner)
                        } else if navState.activeWorkspace == .workspace4 {
                            navState.selectSLTab(.brainstorm)
                        } else {
                            navState.selectMode(.characters)
                        }
                    }
                }
                .keyboardShortcut("3", modifiers: .command)
                .disabled(navState.isBlankWorkspace)

                Button("Story / Candidates") {
                    withAnimation(.smooth(duration: 0.22)) {
                        if navState.activeWorkspace == .workspace2 {
                            navState.selectW2Tab(.candidates)
                        } else if navState.activeWorkspace == .workspace4 {
                            navState.selectSLTab(.outline)
                        } else {
                            navState.selectMode(.story, hasStoryChapters: !vaultStore.storyChapters.isEmpty)
                        }
                    }
                }
                .keyboardShortcut("4", modifiers: .command)
                .disabled(navState.isBlankWorkspace)

                Button("Pages / QC & Export") {
                    withAnimation(.smooth(duration: 0.22)) {
                        if navState.activeWorkspace == .workspace2 {
                            navState.selectW2Tab(.qc)
                        } else if navState.activeWorkspace == .workspace4 {
                            navState.selectSLTab(.pools)
                        } else {
                            navState.selectMode(.finish)
                        }
                    }
                }
                .keyboardShortcut("5", modifiers: .command)
                .disabled(navState.isBlankWorkspace)

                Button("Publish / World Motifs") {
                    withAnimation(.smooth(duration: 0.22)) {
                        if navState.activeWorkspace == .workspace4 {
                            navState.selectSLTab(.characters)
                        } else {
                            navState.selectMode(.publish)
                        }
                    }
                }
                .keyboardShortcut("6", modifiers: .command)
                .disabled(!navState.isStudioWorkspace && !navState.isSceneLabWorkspace)

                Button("Story Logic / World") {
                    withAnimation(.smooth(duration: 0.22)) {
                        if navState.activeWorkspace == .workspace4 {
                            navState.selectSLTab(.settings)
                        }
                    }
                }
                .keyboardShortcut("7", modifiers: .command)
                .disabled(!navState.isSceneLabWorkspace)

                Button("Motifs") {
                    withAnimation(.smooth(duration: 0.22)) {
                        if navState.activeWorkspace == .workspace4 {
                            navState.selectSLTab(.motifs)
                        }
                    }
                }
                .keyboardShortcut("8", modifiers: .command)
                .disabled(!navState.isSceneLabWorkspace)

                Button("Story Logic") {
                    withAnimation(.smooth(duration: 0.22)) {
                        if navState.activeWorkspace == .workspace4 {
                            navState.selectSLTab(.logic)
                        }
                    }
                }
                .keyboardShortcut("9", modifiers: .command)
                .disabled(!navState.isSceneLabWorkspace)

                Divider()

                Button("Quick Jump...") {
                    withAnimation(.smooth(duration: 0.18)) {
                        navState.toggleQuickJump()
                    }
                }
                .keyboardShortcut("k", modifiers: .command)
                .disabled(!navState.isStudioWorkspace)

                Button("Toggle Inspector") {
                    withAnimation(.smooth(duration: 0.25)) {
                        navState.toggleInspector()
                    }
                }
                .keyboardShortcut("\\", modifiers: .command)
                .disabled(navState.isBlankWorkspace)

                Button("Mascot Standby") {
                    withAnimation(.smooth(duration: 0.25)) {
                        navState.toggleStandby()
                    }
                }
                .keyboardShortcut("0", modifiers: .command)
                .disabled(!navState.isStudioWorkspace)

                Divider()

                Button("Refresh External Edits") {
                    vaultStore.syncExternalFileChanges(silentIfNone: false, force: true)
                }
                .keyboardShortcut("r", modifiers: .command)
            }

            Group {
                CommandGroup(replacing: .newItem) {}
                CommandGroup(replacing: .pasteboard) {}
                CommandGroup(replacing: .undoRedo) {}
                CommandGroup(replacing: .textEditing) {}
                CommandGroup(replacing: .toolbar) {}
                CommandGroup(replacing: .sidebar) {}
                CommandGroup(replacing: .windowArrangement) {}
                CommandGroup(replacing: .help) {}
            }
        }
    }
}
