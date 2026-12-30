import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            for window in sender.windows where window.canBecomeMain {
                window.makeKeyAndOrderFront(nil)
                return true
            }
        }
        return true
    }
}

@main
struct CirroPaneApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @State private var store = AppSettingsStore()
    @State private var keyMonitorInstalled = false

    var body: some Scene {
        Window("CirroPane", id: "main") {
            ContentView(store: store)
                .frame(minWidth: 560, minHeight: 520)
                .onAppear {
                    store.applySystemAppearance()
                    store.reconcilePollingTimer()
                    installLocalShortcutMonitorIfNeeded()
                    if store.wantsScheduledSync {
                        Task { await store.syncWeatherNow(forceWallpaperUpdate: false) }
                    }
                }
        }
        .defaultSize(width: 760, height: 640)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About CirroPane") {
                    NSApp.orderFrontStandardAboutPanel(options: [
                        .applicationName: "CirroPane",
                        .applicationVersion: "0.4.0",
                        .credits: NSAttributedString(
                            string: "Static-image weather wallpapers for macOS (zero animations).\nhttps://www.crispvanelabs.com/cirropane"
                        ),
                    ])
                }
            }

            CommandMenu("Settings") {
                Button(tickPrefixed("Open Settings Window", isSelected: store.isSettingsWindowVisible)) {
                    toggleSettingsWindow()
                }
                Divider()
                Menu("Switch Light/Dark modes") {
                    ForEach(AppearanceMode.allCases) { mode in
                        Button(tickPrefixed(mode.displayTitle, isSelected: store.appearanceMode == mode)) {
                            store.appearanceMode = mode
                        }
                    }
                }
                Button(tickPrefixed("Launch App at Login", isSelected: store.launchAtLogin)) {
                    store.toggleLaunchAtLogin()
                }
            }

            CommandGroup(replacing: .help) {
                Button("Search Help") {
                    store.selectedHelpTopic = .all
                    store.focusHelpSearchToken += 1
                    openWindow(id: "help")
                }
                Divider()
                ForEach(HelpTopicID.alphabeticalSections) { topic in
                    Button(topic.title) {
                        store.selectedHelpTopic = topic
                        openWindow(id: "help")
                    }
                }
            }
        }

        Window("Settings", id: "settings") {
            SettingsView(store: store)
                .frame(minWidth: 560, minHeight: 520)
        }
        .defaultSize(width: 760, height: 640)

        Window("Help", id: "help") {
            HelpView(store: store)
                .frame(minWidth: 560, minHeight: 520)
        }
        .defaultSize(width: 760, height: 640)
    }

    private func toggleSettingsWindow() {
        if store.isSettingsWindowVisible {
            store.isSettingsWindowVisible = false
            dismissWindow(id: "settings")
        } else {
            store.isSettingsWindowVisible = true
            openWindow(id: "settings")
        }
    }

    private func installLocalShortcutMonitorIfNeeded() {
        guard !keyMonitorInstalled else { return }
        keyMonitorInstalled = true

        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // 1. Capture mode for Shortcut Mapping
            if let targetAction = store.listeningShortcutAction {
                guard let parsed = ShortcutBinding.parse(event: event) else {
                    return nil
                }
                switch parsed {
                case .success(let binding):
                    store.setBinding(binding, for: targetAction)
                    store.listeningShortcutAction = nil
                    store.shortcutStatusMessage = "Assigned shortcut \(binding.displayString) to \"\(targetAction.title)\"."
                case .failure(let err):
                    if case .cancelled = err {
                        store.listeningShortcutAction = nil
                    }
                    store.shortcutStatusMessage = err.localizedDescription
                }
                return nil
            }

            // 2. Execute user-assigned shortcuts
            for action in ShortcutAction.allCases {
                if let binding = store.binding(for: action), binding.matches(event: event) {
                    switch action {
                    case .refreshWeather:
                        Task { await store.syncWeatherNow(forceWallpaperUpdate: true) }
                    case .restoreWallpaper:
                        WallpaperManager.restorePreviousWallpaper(store: store)
                    case .toggleSettings:
                        toggleSettingsWindow()
                    }
                    return nil
                }
            }

            return event
        }
    }
}
