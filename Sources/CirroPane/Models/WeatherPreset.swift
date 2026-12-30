import Foundation

enum AppearanceMode: String, CaseIterable, Identifiable, Sendable {
    case light
    case dark
    case auto

    var id: String { rawValue }

    var displayTitle: String {
        switch self {
        case .light: return "Light mode"
        case .dark: return "Dark mode"
        case .auto: return "Auto mode"
        }
    }
}

enum PresetFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case day
    case night

    var id: String { rawValue }

    var displayTitle: String {
        switch self {
        case .all: return "All (18)"
        case .day: return "Day (9)"
        case .night: return "Night (9)"
        }
    }
}

struct WeatherPreset: Identifiable, Hashable, Sendable {
    let id: String
    let label: String
    let badge: String
    let isDay: Bool

    var wallpaperFilename: String { "\(id).png" }

    static let all: [WeatherPreset] = [
        WeatherPreset(id: "clear-day", label: "Clear / Sunny (Day)", badge: "SUN", isDay: true),
        WeatherPreset(id: "clear-night", label: "Clear Sky (Night)", badge: "CLR", isDay: false),
        WeatherPreset(id: "partly-cloudy-day", label: "Partly Cloudy (Day)", badge: "PCL", isDay: true),
        WeatherPreset(id: "partly-cloudy-night", label: "Partly Cloudy (Night)", badge: "PCN", isDay: false),
        WeatherPreset(id: "overcast-day", label: "Overcast / Cloudy (Day)", badge: "CLD", isDay: true),
        WeatherPreset(id: "overcast-night", label: "Overcast / Cloudy (Night)", badge: "OVN", isDay: false),
        WeatherPreset(id: "fog-day", label: "Fog / Mist (Day)", badge: "FOG", isDay: true),
        WeatherPreset(id: "fog-night", label: "Fog / Mist (Night)", badge: "FGN", isDay: false),
        WeatherPreset(id: "rain-day", label: "Rain / Drizzle (Day)", badge: "RAN", isDay: true),
        WeatherPreset(id: "rain-night", label: "Rain / Drizzle (Night)", badge: "RNN", isDay: false),
        WeatherPreset(id: "thunderstorm-day", label: "Thunderstorm (Day)", badge: "STM", isDay: true),
        WeatherPreset(id: "thunderstorm-night", label: "Thunderstorm (Night)", badge: "STN", isDay: false),
        WeatherPreset(id: "snow-day", label: "Snow (Day)", badge: "SNW", isDay: true),
        WeatherPreset(id: "snow-night", label: "Snow (Night)", badge: "SNN", isDay: false),
        WeatherPreset(id: "blizzard-day", label: "Blizzard / Heavy Snow (Day)", badge: "BLZ", isDay: true),
        WeatherPreset(id: "blizzard-night", label: "Blizzard / Heavy Snow (Night)", badge: "BZN", isDay: false),
        WeatherPreset(id: "windy-day", label: "Windy / Gale (Day)", badge: "WND", isDay: true),
        WeatherPreset(id: "windy-night", label: "Windy / Gale (Night)", badge: "WNN", isDay: false),
    ]

    static func preset(for id: String) -> WeatherPreset {
        all.first(where: { $0.id == id }) ?? all[0]
    }
}
