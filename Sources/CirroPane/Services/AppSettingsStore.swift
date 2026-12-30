import AppKit
import Foundation
import Observation
import ServiceManagement

enum LocationMode: String, CaseIterable, Identifiable, Sendable {
    case manual
    case gps

    var id: String { rawValue }
}

@MainActor
@Observable
final class AppSettingsStore {
    private enum Keys {
        static let enabled = "cirropane.enabled"
        static let activePresetId = "cirropane.activePresetId"
        static let lockedPresetId = "cirropane.lockedPresetId"
        static let appearanceMode = "cirropane.appearanceMode"
        static let launchAtLogin = "cirropane.launchAtLogin"
        static let customShortcuts = "cirropane.customShortcuts"
        static let previousWallpapers = "cirropane.previousWallpapers"
        static let windowFramePrefix = "cirropane.windowFrame."
        static let savedLocation = "cirropane.savedLocation"
        static let manualLocationBackup = "cirropane.manualLocationBackup"
        static let locationMode = "cirropane.locationMode"
        static let gpsConsentGranted = "cirropane.gpsConsentGranted"
        static let lastWeatherSummary = "cirropane.lastWeatherSummary"
        static let refreshIntervalMinutes = "cirropane.refreshIntervalMinutes"
        static let firefoxBridgeEnabled = "cirropane.firefoxBridgeEnabled"
    }

    static let allowedIntervals = [15, 30, 60]
    static let defaultMainWindowSize = NSSize(width: 760, height: 640)

    private let defaults = UserDefaults.standard
    private var pollingTimer: Timer?
    private var scheduledIntervalMinutes: Int?
    private var liveMainWindowSize: NSSize = defaultMainWindowSize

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

    var launchAtLogin: Bool = false
    var launchAtLoginMessage: String?

    var customShortcuts: [String: ShortcutBinding] {
        didSet {
            if let data = try? JSONEncoder().encode(customShortcuts) {
                defaults.set(data, forKey: Keys.customShortcuts)
            }
        }
    }

    var listeningShortcutAction: ShortcutAction?
    var shortcutStatusMessage: String?
    var isSettingsWindowVisible = false
    var selectedHelpTopic: HelpTopicID = .all
    var focusHelpSearchToken: Int = 0
    var firefoxBridgeEnabled = false
    var firefoxBridgeStatus: String?

    var savedLocation: SavedLocation? {
        didSet {
            if let loc = savedLocation, let data = try? JSONEncoder().encode(loc) {
                defaults.set(data, forKey: Keys.savedLocation)
            } else {
                defaults.removeObject(forKey: Keys.savedLocation)
            }
        }
    }

    var manualLocationBackup: SavedLocation? {
        didSet {
            if let loc = manualLocationBackup, let data = try? JSONEncoder().encode(loc) {
                defaults.set(data, forKey: Keys.manualLocationBackup)
            } else {
                defaults.removeObject(forKey: Keys.manualLocationBackup)
            }
        }
    }

    var locationMode: LocationMode {
        didSet { defaults.set(locationMode.rawValue, forKey: Keys.locationMode) }
    }

    var gpsConsentGranted: Bool {
        didSet { defaults.set(gpsConsentGranted, forKey: Keys.gpsConsentGranted) }
    }

    var lastWeatherSummary: WeatherSummary? {
        didSet {
            if let sum = lastWeatherSummary, let data = try? JSONEncoder().encode(sum) {
                defaults.set(data, forKey: Keys.lastWeatherSummary)
            } else {
                defaults.removeObject(forKey: Keys.lastWeatherSummary)
            }
        }
    }

    var refreshIntervalMinutes: Int {
        didSet {
            defaults.set(refreshIntervalMinutes, forKey: Keys.refreshIntervalMinutes)
            reconcilePollingTimer()
        }
    }

    var statusMessage: String?
    var lastSyncError: String?
    var isSyncingWeather = false
    var isLocatingGPS = false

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

        if let shortcutData = defaults.data(forKey: Keys.customShortcuts),
           let decoded = try? JSONDecoder().decode([String: ShortcutBinding].self, from: shortcutData) {
            self.customShortcuts = decoded
        } else {
            self.customShortcuts = [:]
        }

        if let locData = defaults.data(forKey: Keys.savedLocation),
           let decoded = try? JSONDecoder().decode(SavedLocation.self, from: locData) {
            self.savedLocation = decoded
        }

        if let backupData = defaults.data(forKey: Keys.manualLocationBackup),
           let decoded = try? JSONDecoder().decode(SavedLocation.self, from: backupData) {
            self.manualLocationBackup = decoded
        }

        let rawLocMode = defaults.string(forKey: Keys.locationMode) ?? LocationMode.manual.rawValue
        self.locationMode = LocationMode(rawValue: rawLocMode) ?? .manual
        self.gpsConsentGranted = defaults.bool(forKey: Keys.gpsConsentGranted)

        if let sumData = defaults.data(forKey: Keys.lastWeatherSummary),
           let decoded = try? JSONDecoder().decode(WeatherSummary.self, from: sumData) {
            self.lastWeatherSummary = decoded
        }

        let storedInterval = defaults.integer(forKey: Keys.refreshIntervalMinutes)
        self.refreshIntervalMinutes = Self.allowedIntervals.contains(storedInterval) ? storedInterval : 30

        // Sync Launch App at Login from SMAppService + persisted fallback
        let smEnabled = SMAppService.mainApp.status == .enabled
        self.launchAtLogin = smEnabled || defaults.bool(forKey: Keys.launchAtLogin)

        self.firefoxBridgeEnabled = FirefoxBridgeManager.isHostManifestInstalled && defaults.bool(forKey: Keys.firefoxBridgeEnabled)

        if let savedMain = loadSavedWindowFrame(for: "main") {
            self.liveMainWindowSize = savedMain.size
        }
    }

    var activePreset: WeatherPreset {
        WeatherPreset.preset(for: lockedPresetId ?? activePresetId)
    }

    var wantsScheduledSync: Bool {
        enabled && lockedPresetId == nil && savedLocation != nil
    }

    func toggleLaunchAtLogin() {
        setLaunchAtLogin(!launchAtLogin)
    }

    func setLaunchAtLogin(_ newValue: Bool) {
        launchAtLoginMessage = nil
        do {
            if newValue {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLogin = newValue
            defaults.set(newValue, forKey: Keys.launchAtLogin)
        } catch {
            // Keep persisted state synced cleanly even when running ad-hoc outside /Applications
            launchAtLogin = newValue
            defaults.set(newValue, forKey: Keys.launchAtLogin)
            launchAtLoginMessage = "Saved preference (\(newValue ? "On" : "Off")). Note: macOS Login Items registration requires CirroPane.app in /Applications."
        }
    }

    func binding(for action: ShortcutAction) -> ShortcutBinding? {
        customShortcuts[action.rawValue]
    }

    func setBinding(_ binding: ShortcutBinding?, for action: ShortcutAction) {
        var next = customShortcuts
        if let binding {
            next[action.rawValue] = binding
        } else {
            next.removeValue(forKey: action.rawValue)
        }
        customShortcuts = next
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

    func reconcilePollingTimer() {
        guard wantsScheduledSync else {
            pollingTimer?.invalidate()
            pollingTimer = nil
            scheduledIntervalMinutes = nil
            return
        }
        if pollingTimer != nil && scheduledIntervalMinutes == refreshIntervalMinutes {
            return
        }
        pollingTimer?.invalidate()
        scheduledIntervalMinutes = refreshIntervalMinutes
        let seconds = TimeInterval(refreshIntervalMinutes * 60)
        pollingTimer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.wantsScheduledSync else { return }
                await self.syncWeatherNow(forceWallpaperUpdate: false)
            }
        }
    }

    func selectCity(_ location: SavedLocation) async {
        locationMode = .manual
        savedLocation = location
        manualLocationBackup = location
        lastWeatherSummary = nil
        lastSyncError = nil
        lockedPresetId = nil
        enabled = true
        reconcilePollingTimer()
        await syncWeatherNow(forceWallpaperUpdate: true)
    }

    func enableAndSyncGPS(locationService: LocationService) async {
        isLocatingGPS = true
        lastSyncError = nil
        defer { isLocatingGPS = false }

        do {
            let coords = try await locationService.requestCoarseCoordinates()
            if locationMode == .manual, let currentManual = savedLocation {
                manualLocationBackup = currentManual
            }
            let gpsLoc = SavedLocation(
                name: "Device Location",
                admin1: "",
                country: "",
                latitude: coords.latitude,
                longitude: coords.longitude
            )
            gpsConsentGranted = true
            locationMode = .gps
            savedLocation = gpsLoc
            lastWeatherSummary = nil
            lockedPresetId = nil
            enabled = true
            reconcilePollingTimer()
            await syncWeatherNow(forceWallpaperUpdate: true)
        } catch {
            lastSyncError = error.localizedDescription
        }
    }

    func switchToManualCity() async {
        let wasGPS = locationMode == .gps
        locationMode = .manual
        lastSyncError = nil
        if wasGPS {
            savedLocation = manualLocationBackup
            lastWeatherSummary = nil
            reconcilePollingTimer()
            if wantsScheduledSync {
                await syncWeatherNow(forceWallpaperUpdate: true)
            }
        }
    }

    func disableGPSAndClearCoordinates() async {
        gpsConsentGranted = false
        await switchToManualCity()
    }

    func unlockOrResume() async {
        lockedPresetId = nil
        enabled = true
        lastSyncError = nil
        reconcilePollingTimer()
        if savedLocation != nil {
            await syncWeatherNow(forceWallpaperUpdate: true)
            if lastSyncError != nil {
                WallpaperManager.apply(preset: activePreset, store: self, lockManual: false)
            }
        } else {
            WallpaperManager.apply(preset: activePreset, store: self, lockManual: false)
        }
    }

    func syncWeatherNow(forceWallpaperUpdate: Bool) async {
        guard let targetLocation = savedLocation else {
            lastSyncError = "No city selected yet. Search and select a city to enable live weather sync."
            return
        }

        isSyncingWeather = true
        defer { isSyncingWeather = false }

        do {
            let summary = try await OpenMeteoClient.fetchCurrentWeather(
                latitude: targetLocation.latitude,
                longitude: targetLocation.longitude
            )
            guard savedLocation?.latitude == targetLocation.latitude,
                  savedLocation?.longitude == targetLocation.longitude else {
                return
            }
            lastWeatherSummary = summary
            lastSyncError = nil

            if enabled && lockedPresetId == nil {
                let resolved = WeatherPreset.preset(for: summary.resolvedPresetId)
                if forceWallpaperUpdate || activePresetId != resolved.id {
                    WallpaperManager.apply(preset: resolved, store: self, lockManual: false)
                }
            }
        } catch {
            guard savedLocation?.latitude == targetLocation.latitude,
                  savedLocation?.longitude == targetLocation.longitude else {
                return
            }
            lastSyncError = error.localizedDescription
        }
    }

    func enableFirefoxBridge() {
        switch FirefoxBridgeManager.installHostManifest(store: self) {
        case .success(let msg):
            firefoxBridgeEnabled = true
            defaults.set(true, forKey: Keys.firefoxBridgeEnabled)
            firefoxBridgeStatus = msg
        case .failure(let err):
            firefoxBridgeEnabled = false
            defaults.set(false, forKey: Keys.firefoxBridgeEnabled)
            firefoxBridgeStatus = "Could not enable Firefox Sync Bridge: \(err.localizedDescription)"
        }
    }

    func disableFirefoxBridge() {
        switch FirefoxBridgeManager.removeHostManifest() {
        case .success(let msg):
            firefoxBridgeEnabled = false
            defaults.set(false, forKey: Keys.firefoxBridgeEnabled)
            firefoxBridgeStatus = msg
        case .failure(let err):
            firefoxBridgeStatus = "Could not remove Firefox Sync Bridge: \(err.localizedDescription)"
        }
    }

    func syncFirefoxBridgeStateIfEnabled() {
        guard firefoxBridgeEnabled else { return }
        try? FirefoxBridgeManager.writeBridgeState(enabled: enabled, presetId: activePreset.id)
    }

    func resetAllSettings() {
        WallpaperManager.restorePreviousWallpaper(store: self)
        if firefoxBridgeEnabled {
            disableFirefoxBridge()
        }
        appearanceMode = .auto
        setLaunchAtLogin(false)
        customShortcuts = [:]
        listeningShortcutAction = nil
        shortcutStatusMessage = "All settings and shortcuts were reset to defaults."
        locationMode = .manual
        gpsConsentGranted = false
        savedLocation = nil
        manualLocationBackup = nil
        lastWeatherSummary = nil
        lastSyncError = nil
        lockedPresetId = nil
        activePresetId = "clear-day"
        refreshIntervalMinutes = 30
        reconcilePollingTimer()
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

    func recordLiveMainWindowSize(_ size: NSSize) {
        if size.width >= 480, size.height >= 400 {
            liveMainWindowSize = size
        }
    }

    func currentMainWindowSize() -> NSSize {
        if let mainWindow = NSApp?.windows.first(where: { $0.title == "CirroPane" }) {
            return mainWindow.frame.size
        }
        return liveMainWindowSize
    }

    func saveWindowFrame(_ frame: NSRect, for key: String) {
        defaults.set(NSStringFromRect(frame), forKey: Keys.windowFramePrefix + key)
    }

    func loadSavedWindowFrame(for key: String) -> NSRect? {
        guard let raw = defaults.string(forKey: Keys.windowFramePrefix + key) else { return nil }
        let rect = NSRectFromString(raw)
        guard rect.width >= 480, rect.height >= 400 else { return nil }
        return rect
    }
}
