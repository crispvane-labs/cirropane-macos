import AppKit
import SwiftUI

struct SettingsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismissWindow) private var dismissWindow
    @Bindable var store: AppSettingsStore

    @State private var showResetConfirm = false

    private var palette: MonochromePalette { MonochromePalette(colorScheme: colorScheme) }

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 18) {
                headerBar
                appearanceCard
                loginCard
                shortcutMappingCard
                refreshCard
                firefoxBridgeCard
                resetCard
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.background)
        .foregroundStyle(palette.foreground)
        .background(WindowFramePersistenceBridge(store: store, windowKey: "settings", matchMainOnFirstOpen: true))
    }

    private var headerBar: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("CirroPane Settings")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(palette.foreground)
                Text("Accessible monochrome preferences, Launch App at Login, and unassigned-by-default Shortcut Mapping.")
                    .font(.system(size: 16))
                    .foregroundStyle(palette.foreground)
            }
            Spacer(minLength: 8)
            Button {
                store.isSettingsWindowVisible = false
                dismissWindow(id: "settings")
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .accessibilityLabel("Hide Settings window")
            }
            .buttonStyle(MonochromeButtonStyle(isSelected: true))
            .help("Hide Settings window")
        }
        .padding(.bottom, 12)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(palette.border)
                .frame(height: 2)
        }
    }

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Switch Light/Dark modes")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(palette.foreground)
            Text("Synchronized with Settings → Switch Light/Dark modes in the menu bar. Auto mode follows macOS Light/Dark appearance.")
                .font(.system(size: 16))
                .foregroundStyle(palette.foreground)
            HStack(spacing: 10) {
                ForEach(AppearanceMode.allCases) { mode in
                    let isActive = store.appearanceMode == mode
                    Button(tickPrefixed(mode.displayTitle, isSelected: isActive)) {
                        store.appearanceMode = mode
                    }
                    .buttonStyle(MonochromeButtonStyle(isSelected: isActive))
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(palette.border, lineWidth: 2)
        )
    }

    private var loginCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Launch App at Login")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(palette.foreground)
            Text("Synchronized with Settings → Launch App at Login in the menu bar.")
                .font(.system(size: 16))
                .foregroundStyle(palette.foreground)
            Button(tickPrefixed("Launch App at Login", isSelected: store.launchAtLogin)) {
                store.toggleLaunchAtLogin()
            }
            .buttonStyle(MonochromeButtonStyle(isSelected: store.launchAtLogin))

            if let msg = store.launchAtLoginMessage, !msg.isEmpty {
                Text(msg)
                    .font(.system(size: 16))
                    .foregroundStyle(palette.foreground)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(palette.border, lineWidth: 2)
        )
    }

    private var shortcutMappingCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Shortcut Mapping")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(palette.foreground)
            Text("All shortcut keys are unassigned by default. Click Shortcut Mapping next to any action, then press a modifier (⌘, ⌥, or ⌃) plus a letter or number. Press Escape to cancel.")
                .font(.system(size: 16))
                .foregroundStyle(palette.foreground)

            if let status = store.shortcutStatusMessage, !status.isEmpty {
                Text(status)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(palette.foreground)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(palette.border, lineWidth: 2)
                    )
            }

            ForEach(ShortcutAction.allCases) { action in
                let isListening = store.listeningShortcutAction == action
                let binding = store.binding(for: action)

                VStack(alignment: .leading, spacing: 8) {
                    Text(action.title)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(palette.foreground)
                    Text(binding != nil ? "Assigned shortcut: \(binding!.displayString)" : "Assigned shortcut: Unassigned")
                        .font(.system(size: 16))
                        .foregroundStyle(palette.foreground)
                    HStack(spacing: 10) {
                        Button(tickPrefixed(isListening ? "Listening — Press shortcut keys…" : "Shortcut Mapping", isSelected: isListening)) {
                            if isListening {
                                store.listeningShortcutAction = nil
                                store.shortcutStatusMessage = "Shortcut capture cancelled."
                            } else {
                                store.listeningShortcutAction = action
                                store.shortcutStatusMessage = "Listening for \"\(action.title)\". Press your desired keys or Escape to cancel."
                            }
                        }
                        .buttonStyle(MonochromeButtonStyle(isSelected: isListening))

                        Button("Clear Shortcut") {
                            store.listeningShortcutAction = nil
                            store.setBinding(nil, for: action)
                            store.shortcutStatusMessage = "Cleared shortcut for \"\(action.title)\"."
                        }
                        .buttonStyle(MonochromeButtonStyle(isSelected: false))
                        .disabled(binding == nil)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(palette.border, lineWidth: 2)
                )
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(palette.border, lineWidth: 2)
        )
    }

    private var refreshCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Auto-Refresh Interval")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(palette.foreground)
            HStack(spacing: 10) {
                ForEach(AppSettingsStore.allowedIntervals, id: \.self) { minutes in
                    let isActive = store.refreshIntervalMinutes == minutes
                    Button(tickPrefixed("\(minutes) min", isSelected: isActive)) {
                        store.refreshIntervalMinutes = minutes
                    }
                    .buttonStyle(MonochromeButtonStyle(isSelected: isActive))
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(palette.border, lineWidth: 2)
        )
    }

    private var firefoxBridgeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Optional Firefox Sync Bridge")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(palette.foreground)
            Text("Optionally registers a local Firefox Native Messaging host so Firefox can mirror this Mac app's active static weather state. Standalone macOS Desktop wallpapers work with or without this bridge.")
                .font(.system(size: 16))
                .foregroundStyle(palette.foreground)

            HStack(spacing: 10) {
                Button(tickPrefixed(store.firefoxBridgeEnabled ? "Firefox Sync Bridge Enabled" : "Enable Firefox Sync Bridge", isSelected: store.firefoxBridgeEnabled)) {
                    store.enableFirefoxBridge()
                }
                .buttonStyle(MonochromeButtonStyle(isSelected: store.firefoxBridgeEnabled))

                if store.firefoxBridgeEnabled {
                    Button("Disable & Remove Firefox Bridge") {
                        store.disableFirefoxBridge()
                    }
                    .buttonStyle(MonochromeButtonStyle(isSelected: false))
                }
            }

            if let msg = store.firefoxBridgeStatus, !msg.isEmpty {
                Text(msg)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(palette.foreground)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(palette.border, lineWidth: 2)
                    )
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(palette.border, lineWidth: 2)
        )
    }

    private var resetCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Persistent Settings & Reset")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(palette.foreground)
            Text("All settings and window positions are remembered across restarts and reboots.")
                .font(.system(size: 16))
                .foregroundStyle(palette.foreground)

            Button("Reset All Settings to Defaults") {
                showResetConfirm = true
            }
            .buttonStyle(MonochromeButtonStyle(isSelected: false))

            if showResetConfirm {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Confirm reset: restores your previous wallpaper and clears saved city, GPS consent, Launch at Login, and custom shortcuts.")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(palette.foreground)
                    HStack(spacing: 10) {
                        Button("Confirm Reset All Settings") {
                            showResetConfirm = false
                            store.resetAllSettings()
                        }
                        .buttonStyle(MonochromeButtonStyle(isSelected: false))

                        Button("Cancel") {
                            showResetConfirm = false
                        }
                        .buttonStyle(MonochromeButtonStyle(isSelected: false))
                    }
                }
                .padding(12)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(palette.border, lineWidth: 2)
                )
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(palette.border, lineWidth: 2)
        )
    }
}
