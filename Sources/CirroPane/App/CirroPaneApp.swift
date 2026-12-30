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
    @State private var store = AppSettingsStore()

    var body: some Scene {
        Window("CirroPane", id: "main") {
            ContentView(store: store)
                .frame(minWidth: 560, minHeight: 520)
                .onAppear {
                    store.applySystemAppearance()
                    store.reconcilePollingTimer()
                    if store.wantsScheduledSync {
                        Task { await store.syncWeatherNow(forceWallpaperUpdate: false) }
                    }
                }
        }
        .defaultSize(width: 760, height: 640)
        .commands {
            // Alphabetized menu bar headers after CirroPane: File, Help, Settings, Window
            CommandGroup(replacing: .appInfo) {
                Button("About CirroPane") {
                    NSApp.orderFrontStandardAboutPanel(options: [
                        .applicationName: "CirroPane",
                        .applicationVersion: "0.1.0",
                        .credits: NSAttributedString(
                            string: "Static-image weather wallpapers for macOS (zero animations).\nhttps://www.crispvanelabs.com/cirropane"
                        ),
                    ])
                }
            }

            CommandMenu("Settings") {
                Menu("Switch Light/Dark modes") {
                    ForEach(AppearanceMode.allCases) { mode in
                        Button(tickPrefixed(mode.displayTitle, isSelected: store.appearanceMode == mode)) {
                            store.appearanceMode = mode
                        }
                    }
                }
            }
        }
    }
}
