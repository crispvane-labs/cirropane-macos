import Foundation

enum WeatherMapper {
    static let highWindThresholdKmh: Double = 40.0

    static func mapToPresetId(weatherCode: Int, windSpeedKmh: Double, isDay: Bool) -> String {
        let suffix = isDay ? "day" : "night"
        let wind = windSpeedKmh.isFinite && windSpeedKmh > 0 ? windSpeedKmh : 0

        if weatherCode == 95 || weatherCode == 96 || weatherCode == 99 {
            return "thunderstorm-\(suffix)"
        }
        if weatherCode == 75 || weatherCode == 86 {
            return "blizzard-\(suffix)"
        }
        if weatherCode == 71 || weatherCode == 73 || weatherCode == 77 || weatherCode == 85 {
            return wind >= highWindThresholdKmh ? "blizzard-\(suffix)" : "snow-\(suffix)"
        }
        if (51...67).contains(weatherCode) || (80...82).contains(weatherCode) {
            return "rain-\(suffix)"
        }
        if wind >= highWindThresholdKmh {
            return "windy-\(suffix)"
        }
        if weatherCode == 45 || weatherCode == 48 {
            return "fog-\(suffix)"
        }
        if weatherCode == 3 {
            return "overcast-\(suffix)"
        }
        if weatherCode == 2 {
            return "partly-cloudy-\(suffix)"
        }
        return "clear-\(suffix)"
    }
}
