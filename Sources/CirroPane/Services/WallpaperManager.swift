import AppKit
import Foundation

@MainActor
enum WallpaperManager {
    private static func screenKey(for screen: NSScreen, index: Int) -> String {
        if let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber {
            return "display-\(number.uint32Value)"
        }
        return "index-\(index)"
    }

    static func wallpaperURL(for preset: WeatherPreset) -> URL? {
        if let bundled = Bundle.main.url(
            forResource: preset.id,
            withExtension: "png",
            subdirectory: "Wallpapers"
        ) {
            return bundled
        }
        let devPath = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("Resources/Wallpapers/\(preset.wallpaperFilename)")
        return FileManager.default.fileExists(atPath: devPath.path) ? devPath : nil
    }

    static func apply(preset: WeatherPreset, store: AppSettingsStore, lockManual: Bool) {
        guard let imageURL = wallpaperURL(for: preset) else {
            store.statusMessage = "Static wallpaper asset not found for \(preset.label)."
            return
        }

        let workspace = NSWorkspace.shared
        var capturedPrevious: [String: String] = [:]
        for (idx, screen) in NSScreen.screens.enumerated() {
            if let currentURL = workspace.desktopImageURL(for: screen) {
                capturedPrevious[screenKey(for: screen, index: idx)] = currentURL.path
            }
        }
        store.savePreviousWallpapersIfNeeded(capturedPrevious)

        var appliedCount = 0
        for screen in NSScreen.screens {
            do {
                try workspace.setDesktopImageURL(imageURL, for: screen, options: [:])
                appliedCount += 1
            } catch {
                store.statusMessage = "Could not update Desktop wallpaper: \(error.localizedDescription)"
                return
            }
        }

        store.enabled = true
        store.activePresetId = preset.id
        if lockManual {
            store.lockedPresetId = preset.id
        }
        store.statusMessage = "Applied static wallpaper \"\(preset.label)\" across \(appliedCount) display\(appliedCount == 1 ? "" : "s")."
        store.reconcilePollingTimer()
        store.syncFirefoxBridgeStateIfEnabled()
    }

    static func restorePreviousWallpaper(store: AppSettingsStore) {
        let previous = store.loadPreviousWallpapers()
        let workspace = NSWorkspace.shared
        var restoredCount = 0

        for (idx, screen) in NSScreen.screens.enumerated() {
            let key = screenKey(for: screen, index: idx)
            if let path = previous[key], FileManager.default.fileExists(atPath: path) {
                let url = URL(fileURLWithPath: path)
                do {
                    try workspace.setDesktopImageURL(url, for: screen, options: [:])
                    restoredCount += 1
                } catch {
                    store.statusMessage = "Could not restore previous wallpaper: \(error.localizedDescription)"
                    return
                }
            }
        }

        store.enabled = false
        store.reconcilePollingTimer()
        store.syncFirefoxBridgeStateIfEnabled()
        if restoredCount > 0 {
            store.statusMessage = "Restored your previous macOS Desktop wallpaper across \(restoredCount) display\(restoredCount == 1 ? "" : "s")."
        } else {
            store.statusMessage = "CirroPane paused (no prior wallpaper backup was recorded yet)."
        }
    }
}
