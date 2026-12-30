import Foundation

struct SavedLocation: Codable, Equatable, Identifiable, Sendable {
    let name: String
    let admin1: String
    let country: String
    let latitude: Double
    let longitude: Double

    var id: String { "\(name)-\(latitude)-\(longitude)" }

    var displayLabel: String {
        if name == "Device Location" {
            return String(format: "Device Location (%.2f, %.2f)", latitude, longitude)
        }
        var parts = [name]
        if !admin1.isEmpty && admin1 != name { parts.append(admin1) }
        if !country.isEmpty { parts.append(country) }
        return parts.joined(separator: ", ")
    }
}

struct WeatherSummary: Codable, Equatable, Sendable {
    let temperatureC: Double
    let windSpeedKmh: Int
    let weatherCode: Int
    let isDay: Bool
    let resolvedPresetId: String
    let fetchedAt: Date
}

enum OpenMeteoError: LocalizedError {
    case invalidQuery(String)
    case invalidCoordinates
    case httpStatus(Int)
    case invalidPayload
    case timedOut
    case networkUnavailable

    var errorDescription: String? {
        switch self {
        case .invalidQuery(let msg): return msg
        case .invalidCoordinates: return "Location coordinates are out of valid range."
        case .httpStatus(let code): return "Open-Meteo returned HTTP \(code). Try again later."
        case .invalidPayload: return "Received an unexpected weather data format from Open-Meteo."
        case .timedOut: return "Weather request timed out. Check your connection and try again."
        case .networkUnavailable: return "Could not reach Open-Meteo. Check your internet connection."
        }
    }
}

enum OpenMeteoClient {
    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 12
        config.httpCookieAcceptPolicy = .never
        config.httpShouldSetCookies = false
        config.urlCache = nil
        return URLSession(configuration: config)
    }()

    static func roundCoordinate(_ value: Double) throws -> Double {
        guard value.isFinite else { throw OpenMeteoError.invalidCoordinates }
        return (value * 100.0).rounded() / 100.0
    }

    static func validateLatLon(_ lat: Double, _ lon: Double) throws {
        guard lat.isFinite, lon.isFinite, (-90.0...90.0).contains(lat), (-180.0...180.0).contains(lon) else {
            throw OpenMeteoError.invalidCoordinates
        }
    }

    private static func fetchJSON(url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData

        do {
            let (data, response) = try await session.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw OpenMeteoError.httpStatus(http.statusCode)
            }
            return data
        } catch let err as OpenMeteoError {
            throw err
        } catch let urlErr as URLError where urlErr.code == .timedOut {
            throw OpenMeteoError.timedOut
        } catch {
            throw OpenMeteoError.networkUnavailable
        }
    }

    private struct GeocodingResponse: Decodable {
        struct Item: Decodable {
            let name: String?
            let admin1: String?
            let country_code: String?
            let country: String?
            let latitude: Double?
            let longitude: Double?
        }
        let results: [Item]?
    }

    private struct ForecastResponse: Decodable {
        struct Current: Decodable {
            let weather_code: Int?
            let is_day: Int?
            let wind_speed_10m: Double?
            let temperature_2m: Double?
        }
        let current: Current?
    }

    static func searchCities(rawQuery: String) async throws -> [SavedLocation] {
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.count < 2 {
            throw OpenMeteoError.invalidQuery("Enter at least 2 characters for a city name.")
        }
        if query.count > 80 {
            throw OpenMeteoError.invalidQuery("City name must be 80 characters or fewer.")
        }

        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        components.queryItems = [
            URLQueryItem(name: "name", value: query),
            URLQueryItem(name: "count", value: "5"),
            URLQueryItem(name: "language", value: "en"),
            URLQueryItem(name: "format", value: "json"),
        ]

        let data = try await fetchJSON(url: components.url!)
        let decoded: GeocodingResponse
        do {
            decoded = try JSONDecoder().decode(GeocodingResponse.self, from: data)
        } catch {
            throw OpenMeteoError.invalidPayload
        }

        var out: [SavedLocation] = []
        for item in decoded.results ?? [] {
            guard let rawName = item.name?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !rawName.isEmpty,
                  let rawLat = item.latitude,
                  let rawLon = item.longitude,
                  rawLat.isFinite, rawLon.isFinite,
                  (-90.0...90.0).contains(rawLat),
                  (-180.0...180.0).contains(rawLon) else {
                continue
            }
            let lat = try roundCoordinate(rawLat)
            let lon = try roundCoordinate(rawLon)
            let admin1 = (item.admin1 ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let country = (item.country_code ?? item.country ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            out.append(SavedLocation(
                name: String(rawName.prefix(80)),
                admin1: String(admin1.prefix(80)),
                country: String(country.prefix(40)),
                latitude: lat,
                longitude: lon
            ))
        }
        return out
    }

    static func fetchCurrentWeather(latitude: Double, longitude: Double) async throws -> WeatherSummary {
        let lat = try roundCoordinate(latitude)
        let lon = try roundCoordinate(longitude)
        try validateLatLon(lat, lon)

        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.2f", lat)),
            URLQueryItem(name: "longitude", value: String(format: "%.2f", lon)),
            URLQueryItem(name: "current", value: "weather_code,is_day,wind_speed_10m,temperature_2m"),
            URLQueryItem(name: "timezone", value: "auto"),
        ]

        let data = try await fetchJSON(url: components.url!)
        let decoded: ForecastResponse
        do {
            decoded = try JSONDecoder().decode(ForecastResponse.self, from: data)
        } catch {
            throw OpenMeteoError.invalidPayload
        }

        guard let current = decoded.current,
              let code = current.weather_code, (0...99).contains(code),
              let isDayInt = current.is_day, (isDayInt == 0 || isDayInt == 1),
              let temp = current.temperature_2m, temp.isFinite,
              let wind = current.wind_speed_10m, wind.isFinite, wind >= 0 else {
            throw OpenMeteoError.invalidPayload
        }

        let isDay = isDayInt == 1
        let roundedWind = Int(wind.rounded())
        let roundedTemp = (temp * 10.0).rounded() / 10.0
        let presetId = WeatherMapper.mapToPresetId(weatherCode: code, windSpeedKmh: wind, isDay: isDay)

        return WeatherSummary(
            temperatureC: roundedTemp,
            windSpeedKmh: roundedWind,
            weatherCode: code,
            isDay: isDay,
            resolvedPresetId: presetId,
            fetchedAt: Date()
        )
    }
}
