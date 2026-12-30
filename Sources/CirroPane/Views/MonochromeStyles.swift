import AppKit
import SwiftUI

struct MonochromePalette {
    let colorScheme: ColorScheme

    var background: Color { colorScheme == .dark ? .black : .white }
    var foreground: Color { colorScheme == .dark ? .white : .black }
    var border: Color { colorScheme == .dark ? .white : .black }

    var buttonDefaultBackground: Color { colorScheme == .dark ? .white : .black }
    var buttonDefaultForeground: Color { colorScheme == .dark ? .black : .white }
    var buttonSelectedBackground: Color { colorScheme == .dark ? .black : .white }
    var buttonSelectedForeground: Color { colorScheme == .dark ? .white : .black }
}

func tickPrefixed(_ title: String, isSelected: Bool) -> String {
    let clean = title.hasPrefix("✓ ") ? String(title.dropFirst(2)) : title
    return isSelected ? "✓ \(clean)" : clean
}

struct MonochromeButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    let isSelected: Bool
    let fillWidth: Bool

    init(isSelected: Bool = false, fillWidth: Bool = false) {
        self.isSelected = isSelected
        self.fillWidth = fillWidth
    }

    func makeBody(configuration: Configuration) -> some View {
        let palette = MonochromePalette(colorScheme: colorScheme)
        let activeVisual = isSelected || configuration.isPressed

        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(activeVisual ? palette.buttonSelectedForeground : palette.buttonDefaultForeground)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: fillWidth ? .infinity : nil, minHeight: 44, alignment: fillWidth ? .leading : .center)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(activeVisual ? palette.buttonSelectedBackground : palette.buttonDefaultBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(palette.border, lineWidth: 2)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

/// Persists and restores exact window size and multi-monitor position across restarts and reboots.
/// When `matchMainOnFirstOpen` is true (Settings window), first open after installation uses the
/// exact width and height of the main homepage window.
struct WindowFramePersistenceBridge: NSViewRepresentable {
    let store: AppSettingsStore
    let windowKey: String
    let matchMainOnFirstOpen: Bool

    init(store: AppSettingsStore, windowKey: String, matchMainOnFirstOpen: Bool = false) {
        self.store = store
        self.windowKey = windowKey
        self.matchMainOnFirstOpen = matchMainOnFirstOpen
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            context.coordinator.attach(
                to: window,
                store: store,
                windowKey: windowKey,
                matchMainOnFirstOpen: matchMainOnFirstOpen
            )
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator() }

    @MainActor
    final class Coordinator: NSObject {
        nonisolated(unsafe) private var observers: [NSObjectProtocol] = []
        private var didRestore = false

        func attach(to window: NSWindow, store: AppSettingsStore, windowKey: String, matchMainOnFirstOpen: Bool) {
            guard !didRestore else { return }
            didRestore = true

            if let saved = store.loadSavedWindowFrame(for: windowKey) {
                let onVisibleScreen = NSScreen.screens.contains { $0.visibleFrame.intersects(saved) }
                if onVisibleScreen {
                    window.setFrame(saved, display: true)
                } else if let mainVisible = NSScreen.main?.visibleFrame {
                    let w = min(saved.width, mainVisible.width)
                    let h = min(saved.height, mainVisible.height)
                    window.setFrame(NSRect(x: mainVisible.midX - w / 2, y: mainVisible.midY - h / 2, width: w, height: h), display: true)
                }
            } else if matchMainOnFirstOpen {
                let mainSize = store.currentMainWindowSize()
                let origin = window.frame.origin
                window.setFrame(NSRect(x: origin.x, y: origin.y, width: mainSize.width, height: mainSize.height), display: true)
            }

            if windowKey == "main" {
                store.recordLiveMainWindowSize(window.frame.size)
            } else if windowKey == "settings" {
                store.isSettingsWindowVisible = true
            }

            let center = NotificationCenter.default
            for name in [NSWindow.didResizeNotification, NSWindow.didMoveNotification] {
                let token = center.addObserver(forName: name, object: window, queue: .main) { [weak window] _ in
                    MainActor.assumeIsolated {
                        guard let frame = window?.frame else { return }
                        store.saveWindowFrame(frame, for: windowKey)
                        if windowKey == "main" {
                            store.recordLiveMainWindowSize(frame.size)
                        }
                    }
                }
                observers.append(token)
            }

            if windowKey == "settings" {
                let closeToken = center.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { _ in
                    MainActor.assumeIsolated {
                        store.isSettingsWindowVisible = false
                    }
                }
                observers.append(closeToken)
            }
        }

        deinit {
            for token in observers {
                NotificationCenter.default.removeObserver(token)
            }
        }
    }
}
