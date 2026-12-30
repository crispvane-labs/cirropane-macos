import AppKit
import SwiftUI

struct ContentView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable var store: AppSettingsStore

    @State private var selectedFilter: PresetFilter = .all
    @State private var showQuickAppearance = false
    @State private var showGPSConsent = false
    @State private var locationService = LocationService()
    @State private var cityQuery = ""
    @State private var cityResults: [SavedLocation] = []
    @State private var isSearchingCities = false
    @State private var localSearchError: String?

    private var palette: MonochromePalette { MonochromePalette(colorScheme: colorScheme) }

    private var filteredPresets: [WeatherPreset] {
        switch selectedFilter {
        case .all:
            return WeatherPreset.all
        case .day:
            return WeatherPreset.all.filter(\.isDay)
        case .night:
            return WeatherPreset.all.filter { !$0.isDay }
        }
    }

    private let columns = [
        GridItem(.flexible(minimum: 220), spacing: 10),
        GridItem(.flexible(minimum: 220), spacing: 10),
    ]

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 16) {
                headerBar

                if showQuickAppearance {
                    quickAppearanceCard
                }

                statusCard
                weatherSyncCard
                filterSection
                presetGrid
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.background)
        .foregroundStyle(palette.foreground)
        .background(WindowFramePersistenceBridge(store: store))
    }

    private var headerBar: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("CirroPane")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(palette.foreground)
                Text("Static-image weather wallpapers for macOS (zero animations)")
                    .font(.system(size: 16))
                    .foregroundStyle(palette.foreground)
            }
            Spacer(minLength: 8)
            Button {
                showQuickAppearance.toggle()
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .accessibilityLabel("Toggle Settings")
            }
            .buttonStyle(MonochromeButtonStyle(isSelected: showQuickAppearance))
            .help("Toggle Switch Light/Dark modes")
        }
        .padding(.bottom, 12)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(palette.border)
                .frame(height: 2)
        }
    }

    private var quickAppearanceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Switch Light/Dark modes")
                .font(.system(size: 18, weight: .bold))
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

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Active Desktop Wallpaper")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(palette.foreground)
            Text(store.enabled ? store.activePreset.label : "macOS Default / Previous Wallpaper")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(palette.foreground)
            Text(modeSubtitle)
                .font(.system(size: 16))
                .foregroundStyle(palette.foreground)

            if let msg = store.statusMessage, !msg.isEmpty {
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

            HStack(spacing: 10) {
                let isRestored = !store.enabled
                Button(tickPrefixed("Restore Previous Wallpaper", isSelected: isRestored)) {
                    WallpaperManager.restorePreviousWallpaper(store: store)
                }
                .buttonStyle(MonochromeButtonStyle(isSelected: isRestored))

                if !store.enabled {
                    Button(store.savedLocation != nil ? "Resume Live Weather Sync" : "Resume CirroPane") {
                        Task { await store.unlockOrResume() }
                    }
                    .buttonStyle(MonochromeButtonStyle(isSelected: false))
                } else if store.lockedPresetId != nil {
                    Button("Unlock & Sync Live Weather") {
                        Task { await store.unlockOrResume() }
                    }
                    .buttonStyle(MonochromeButtonStyle(isSelected: false))
                }
            }
            .padding(.top, 4)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(palette.border, lineWidth: 2)
        )
    }

    private var modeSubtitle: String {
        if !store.enabled {
            return "Mode: Paused (scheduled polling stopped)"
        }
        if store.lockedPresetId != nil {
            return "Mode: Manual Lock (static wallpaper, polling paused)"
        }
        if store.savedLocation != nil {
            let source = store.locationMode == .gps ? "Device GPS" : "Manual City"
            return "Mode: Live Auto-Sync via \(source) (every \(store.refreshIntervalMinutes) min)"
        }
        return "Mode: Active (static wallpaper)"
    }

    private var weatherSyncCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Live Weather Sync (Open-Meteo)")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(palette.foreground)

            Text(weatherSummaryLine)
                .font(.system(size: 16))
                .foregroundStyle(palette.foreground)

            if let err = localSearchError ?? store.lastSyncError, !err.isEmpty {
                Text(err)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(palette.foreground)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(palette.border, lineWidth: 2)
                    )
            }

            HStack(spacing: 10) {
                let isManual = store.locationMode == .manual
                Button(tickPrefixed("Manual City", isSelected: isManual)) {
                    showGPSConsent = false
                    localSearchError = nil
                    Task { await store.switchToManualCity() }
                }
                .buttonStyle(MonochromeButtonStyle(isSelected: isManual))

                let isGPS = store.locationMode == .gps
                Button(tickPrefixed("Device Location (GPS)", isSelected: isGPS)) {
                    localSearchError = nil
                    if store.gpsConsentGranted {
                        Task { await store.enableAndSyncGPS(locationService: locationService) }
                    } else {
                        showGPSConsent = true
                    }
                }
                .buttonStyle(MonochromeButtonStyle(isSelected: isGPS))
                .disabled(store.isLocatingGPS)
            }

            if showGPSConsent {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Device Location Consent")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(palette.foreground)
                    Text("CirroPane asks macOS CoreLocation for your coarse device location, rounds coordinates to 0.01° (~1.1 km), and sends only those coarse coordinates to Open-Meteo for live weather. CirroPane has no servers of its own; Open-Meteo receives standard HTTPS metadata including IP address under its terms.")
                        .font(.system(size: 16))
                        .foregroundStyle(palette.foreground)
                    HStack(spacing: 10) {
                        Button(store.isLocatingGPS ? "Locating…" : "Allow Device Location") {
                            showGPSConsent = false
                            Task { await store.enableAndSyncGPS(locationService: locationService) }
                        }
                        .buttonStyle(MonochromeButtonStyle(isSelected: false))
                        .disabled(store.isLocatingGPS)

                        Button("Cancel") {
                            showGPSConsent = false
                        }
                        .buttonStyle(MonochromeButtonStyle(isSelected: false))
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(palette.border, lineWidth: 2)
                )
            }

            if store.locationMode == .gps {
                HStack(spacing: 10) {
                    Button(store.isLocatingGPS ? "Locating…" : "Update Device Location Now") {
                        localSearchError = nil
                        Task { await store.enableAndSyncGPS(locationService: locationService) }
                    }
                    .buttonStyle(MonochromeButtonStyle(isSelected: false))
                    .disabled(store.isLocatingGPS)

                    Button("Disable GPS & Clear Coordinates") {
                        showGPSConsent = false
                        localSearchError = nil
                        Task { await store.disableGPSAndClearCoordinates() }
                    }
                    .buttonStyle(MonochromeButtonStyle(isSelected: false))
                }
            } else {
                HStack(spacing: 10) {
                    ZStack(alignment: .leading) {
                        if cityQuery.isEmpty {
                            Text("Enter city (e.g. Melbourne)")
                                .font(.system(size: 16))
                                .foregroundStyle(palette.foreground)
                                .padding(.horizontal, 12)
                                .allowsHitTesting(false)
                        }
                        TextField("", text: $cityQuery)
                            .textFieldStyle(.plain)
                            .font(.system(size: 16))
                            .foregroundStyle(palette.foreground)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .onSubmit {
                                Task { await performCitySearch() }
                            }
                    }
                    .background(palette.background)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(palette.border, lineWidth: 2)
                    )

                    Button(isSearchingCities ? "Searching…" : "Search") {
                        Task { await performCitySearch() }
                    }
                    .buttonStyle(MonochromeButtonStyle(isSelected: false))
                    .disabled(isSearchingCities)
                }

                if !cityResults.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(cityResults) { loc in
                            Button(String(format: "%@ (%.2f, %.2f)", loc.displayLabel, loc.latitude, loc.longitude)) {
                                cityResults = []
                                cityQuery = ""
                                localSearchError = nil
                                Task { await store.selectCity(loc) }
                            }
                            .buttonStyle(MonochromeButtonStyle(isSelected: false, fillWidth: true))
                        }
                    }
                }
            }

            HStack(spacing: 10) {
                Button(store.isSyncingWeather ? "Refreshing…" : "Refresh Weather Now") {
                    localSearchError = nil
                    Task { await store.syncWeatherNow(forceWallpaperUpdate: true) }
                }
                .buttonStyle(MonochromeButtonStyle(isSelected: false))
                .disabled(store.isSyncingWeather)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Auto-Refresh Interval")
                    .font(.system(size: 16, weight: .bold))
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

            Text("Weather data by Open-Meteo.com (CC BY 4.0). Coordinates are rounded to 0.01° (~1.1 km); Open-Meteo receives standard HTTPS metadata including IP address under its terms.")
                .font(.system(size: 16))
                .foregroundStyle(palette.foreground)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(palette.border, lineWidth: 2)
        )
    }

    private var weatherSummaryLine: String {
        guard let loc = store.savedLocation else {
            return "No city selected yet. Search a city below to enable live weather sync."
        }
        if let summary = store.lastWeatherSummary {
            let preset = WeatherPreset.preset(for: summary.resolvedPresetId)
            let time = summary.fetchedAt.formatted(date: .omitted, time: .shortened)
            return "\(loc.displayLabel): \(summary.temperatureC)°C, wind \(summary.windSpeedKmh) km/h (\(preset.label)) · Updated \(time)"
        }
        return "City: \(loc.displayLabel) (waiting for first sync)"
    }

    private func performCitySearch() async {
        localSearchError = nil
        cityResults = []
        isSearchingCities = true
        defer { isSearchingCities = false }

        do {
            let results = try await OpenMeteoClient.searchCities(rawQuery: cityQuery)
            if results.isEmpty {
                localSearchError = "No matching cities found for \"\(cityQuery.trimmingCharacters(in: .whitespacesAndNewlines))\"."
            } else {
                cityResults = results
            }
        } catch {
            localSearchError = error.localizedDescription
        }
    }

    private var filterSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Preview & Lock Static Weather Wallpaper")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(palette.foreground)
            HStack(spacing: 10) {
                ForEach(PresetFilter.allCases) { filter in
                    let isSelected = selectedFilter == filter
                    Button(tickPrefixed(filter.displayTitle, isSelected: isSelected)) {
                        selectedFilter = filter
                    }
                    .buttonStyle(MonochromeButtonStyle(isSelected: isSelected))
                }
            }
        }
    }

    private var presetGrid: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
            ForEach(filteredPresets) { preset in
                let isSelected = store.enabled && store.activePreset.id == preset.id
                Button(tickPrefixed(preset.label, isSelected: isSelected)) {
                    WallpaperManager.apply(preset: preset, store: store, lockManual: true)
                }
                .buttonStyle(MonochromeButtonStyle(isSelected: isSelected, fillWidth: true))
            }
        }
    }
}

/// Persists and restores exact window size and multi-monitor position across restarts and reboots.
private struct WindowFramePersistenceBridge: NSViewRepresentable {
    let store: AppSettingsStore

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            context.coordinator.attach(to: window, store: store)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator() }

    @MainActor
    final class Coordinator: NSObject {
        nonisolated(unsafe) private var observers: [NSObjectProtocol] = []
        private var didRestore = false

        func attach(to window: NSWindow, store: AppSettingsStore) {
            guard !didRestore else { return }
            didRestore = true

            if let saved = store.loadSavedWindowFrame() {
                let onVisibleScreen = NSScreen.screens.contains { $0.visibleFrame.intersects(saved) }
                if onVisibleScreen {
                    window.setFrame(saved, display: true)
                } else if let mainVisible = NSScreen.main?.visibleFrame {
                    let clampedWidth = min(saved.width, mainVisible.width)
                    let clampedHeight = min(saved.height, mainVisible.height)
                    let originX = mainVisible.midX - clampedWidth / 2
                    let originY = mainVisible.midY - clampedHeight / 2
                    window.setFrame(NSRect(x: originX, y: originY, width: clampedWidth, height: clampedHeight), display: true)
                }
            }

            let center = NotificationCenter.default
            for name in [NSWindow.didResizeNotification, NSWindow.didMoveNotification] {
                let token = center.addObserver(forName: name, object: window, queue: .main) { [weak window] _ in
                    MainActor.assumeIsolated {
                        guard let frame = window?.frame else { return }
                        store.saveWindowFrame(frame)
                    }
                }
                observers.append(token)
            }
        }

        deinit {
            for token in observers {
                NotificationCenter.default.removeObserver(token)
            }
        }
    }
}
