import AppKit
import Foundation
import Observation

@MainActor
@Observable
final class AppSettingsStore {
    private enum Keys {
        static let enabled = "cirropane.enabled"
        static let activePresetId = "cirropane.activePresetId"
        static let lockedPresetId = "cirropane.lockedPresetId"
        static let appearanceMode = "cirropane.appearanceMode"
        static let previousWallpapers = "cirropane.previousWallpapers"
        static let mainWindowFrame = "cirropane.windowFrame.main"
    }

    private let defaults = UserDefaults.standard

    var enabled: Bool {
        didSet { defaults.set(enabled, forKey: Keys.enabled) }
    }

    var activePresetId: String {
        didSet { defaults.set(activePresetId, forKey: Keys.activePresetId) }
    }

    var lockedPresetId: String? {
        didSet { defaults.set(lockedPresetId, forKey: Keys.lockedPresetId) }
    }

    var appearanceMode: AppearanceMode {
        didSet {
            defaults.set(appearanceMode.rawValue, forKey: Keys.appearanceMode)
            applySystemAppearance()
        }
    }

    var statusMessage: String?

    init() {
        if defaults.object(forKey: Keys.enabled) == nil {
            self.enabled = false
        } else {
            self.enabled = defaults.bool(forKey: Keys.enabled)
        }
        let savedActive = defaults.string(forKey: Keys.activePresetId) ?? "clear-day"
        self.activePresetId = WeatherPreset.preset(for: savedActive).id
        if let savedLocked = defaults.string(forKey: Keys.lockedPresetId),
           WeatherPreset.all.contains(where: { $0.id == savedLocked }) {
            self.lockedPresetId = savedLocked
        } else {
            self.lockedPresetId = nil
        }
        let savedMode = defaults.string(forKey: Keys.appearanceMode) ?? AppearanceMode.auto.rawValue
        self.appearanceMode = AppearanceMode(rawValue: savedMode) ?? .auto
    }

    var activePreset: WeatherPreset {
        WeatherPreset.preset(for: lockedPresetId ?? activePresetId)
    }

    func applySystemAppearance() {
        switch appearanceMode {
        case .light:
            NSApp?.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApp?.appearance = NSAppearance(named: .darkAqua)
        case .auto:
            NSApp?.appearance = nil
        }
    }

    func savePreviousWallpapersIfNeeded(_ mapping: [String: String]) {
        guard defaults.dictionary(forKey: Keys.previousWallpapers) == nil, !mapping.isEmpty else {
            return
        }
        defaults.set(mapping, forKey: Keys.previousWallpapers)
    }

    func loadPreviousWallpapers() -> [String: String] {
        (defaults.dictionary(forKey: Keys.previousWallpapers) as? [String: String]) ?? [:]
    }

    func saveWindowFrame(_ frame: NSRect) {
        defaults.set(NSStringFromRect(frame), forKey: Keys.mainWindowFrame)
    }

    func loadSavedWindowFrame() -> NSRect? {
        guard let raw = defaults.string(forKey: Keys.mainWindowFrame) else { return nil }
        let rect = NSRectFromString(raw)
        guard rect.width >= 480, rect.height >= 400 else { return nil }
        return rect
    }
}
