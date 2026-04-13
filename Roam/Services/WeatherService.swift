import Foundation
import CoreLocation
import Observation

/// Fetches current weather from Open-Meteo (free, no API key).
/// Cached for 30 minutes. Used to enrich Echo's context.
@Observable
@MainActor
final class WeatherService {
    static let shared = WeatherService()

    private(set) var current: WeatherSnapshot?
    private var lastFetchAt: Date?

    private let cacheLifetime: TimeInterval = 30 * 60  // 30 minutes

    private init() {}

    /// Fetch or return cached weather for the given location.
    func fetchIfNeeded(at coordinate: CLLocationCoordinate2D) async {
        if let last = lastFetchAt, Date().timeIntervalSince(last) < cacheLifetime {
            return
        }

        do {
            let url = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=\(coordinate.latitude)&longitude=\(coordinate.longitude)&current=temperature_2m,weather_code,precipitation,wind_speed_10m&temperature_unit=fahrenheit&wind_speed_unit=mph")!
            let (data, _) = try await URLSession.shared.data(from: url)
            let decoded = try JSONDecoder().decode(OpenMeteoResponse.self, from: data)

            current = WeatherSnapshot(
                temperatureF: decoded.current.temperature_2m,
                weatherCode: decoded.current.weather_code,
                precipitation: decoded.current.precipitation,
                windMph: decoded.current.wind_speed_10m,
                fetchedAt: Date()
            )
            lastFetchAt = Date()
        } catch {
            print("[WeatherService] Fetch failed: \(error)")
        }
    }
}

struct WeatherSnapshot {
    let temperatureF: Double
    let weatherCode: Int
    let precipitation: Double
    let windMph: Double
    let fetchedAt: Date

    /// Human-readable summary for Echo's context.
    var summary: String {
        let condition = Self.conditionFromCode(weatherCode)
        let tempStr = "\(Int(temperatureF.rounded()))°F"
        if precipitation > 0.01 {
            return "\(condition), \(tempStr), raining"
        }
        if windMph > 15 {
            return "\(condition), \(tempStr), windy"
        }
        return "\(condition), \(tempStr)"
    }

    /// Map WMO weather codes to simple descriptions.
    /// https://open-meteo.com/en/docs
    private static func conditionFromCode(_ code: Int) -> String {
        switch code {
        case 0: "clear"
        case 1, 2, 3: "partly cloudy"
        case 45, 48: "foggy"
        case 51, 53, 55: "drizzling"
        case 61, 63, 65: "raining"
        case 71, 73, 75, 77: "snowing"
        case 80, 81, 82: "rain showers"
        case 85, 86: "snow showers"
        case 95, 96, 99: "thunderstorm"
        default: "cloudy"
        }
    }
}

private struct OpenMeteoResponse: Decodable {
    let current: Current
    struct Current: Decodable {
        let temperature_2m: Double
        let weather_code: Int
        let precipitation: Double
        let wind_speed_10m: Double
    }
}
