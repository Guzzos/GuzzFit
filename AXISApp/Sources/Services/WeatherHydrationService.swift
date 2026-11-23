import Foundation
import CoreLocation
import AxisCore

public struct WeatherCacheEntry: Codable, Sendable, Equatable {
    public let tempC: Double
    public let humidityPct: Double
    public let fetchedAtEpochSec: TimeInterval
    public let truncatedLat: Double
    public let truncatedLon: Double
}

public struct WeatherHydrationReading: Sendable, Equatable {
    public let tempC: Double
    public let humidityPct: Double
    public let cacheAgeHours: Double
    public let hydrationTarget: HydrationTarget
}

/// Weather-aware hydration adapter powered by Open-Meteo (`https://api.open-meteo.com`).
/// Always truncates GPS coordinates to 2 decimal places (`* 100` rounding toward zero via `HydrationEngine`),
/// caches responses for 6 hours, and falls back deterministically to `20 °C / 50% RH` offline or indoors.
public actor WeatherHydrationService {
    public static let fallbackTempC: Double = 20.0
    public static let fallbackHumidityPct: Double = 50.0
    public static let cacheLifetimeHours: Double = 6.0

    private static let cacheKey = "axis.weather_hydration_cache.v1"

    private let session: URLSession
    private var cachedEntry: WeatherCacheEntry?

    public init(session: URLSession = .shared) {
        self.session = session
        if let data = UserDefaults.standard.data(forKey: Self.cacheKey),
           let decoded = try? JSONDecoder().decode(WeatherCacheEntry.self, from: data) {
            self.cachedEntry = decoded
        }
    }

    public func computeDailyHydrationTarget(
        massKg: Double,
        rawLatitude: Double?,
        rawLongitude: Double?,
        isIndoor: Bool,
        creatineSaturationDay: Int?,
        now: Date = Date()
    ) async -> WeatherHydrationReading {
        if isIndoor {
            let target = HydrationEngine.dailyTargetMl(
                massKg: massKg,
                tempC: Self.fallbackTempC,
                humidityPct: Self.fallbackHumidityPct,
                isIndoor: true,
                creatineSaturationDay: creatineSaturationDay,
                weatherCacheAgeHours: 0.0
            )
            return WeatherHydrationReading(
                tempC: Self.fallbackTempC,
                humidityPct: Self.fallbackHumidityPct,
                cacheAgeHours: 0.0,
                hydrationTarget: target
            )
        }

        let nowEpoch = now.timeIntervalSince1970

        if let lat = rawLatitude, let lon = rawLongitude {
            // 2-decimal truncation (~1.1 km grid) before any Open-Meteo network call.
            let (tLat, tLon) = HydrationEngine.truncateCoordinates(lat: lat, lon: lon)
            if let existing = cachedEntry,
               abs(existing.truncatedLat - tLat) < 0.001,
               abs(existing.truncatedLon - tLon) < 0.001 {
                let ageHours = max(0.0, (nowEpoch - existing.fetchedAtEpochSec) / 3600.0)
                if ageHours <= Self.cacheLifetimeHours {
                    let target = HydrationEngine.dailyTargetMl(
                        massKg: massKg,
                        tempC: existing.tempC,
                        humidityPct: existing.humidityPct,
                        isIndoor: false,
                        creatineSaturationDay: creatineSaturationDay,
                        weatherCacheAgeHours: ageHours
                    )
                    return WeatherHydrationReading(
                        tempC: existing.tempC,
                        humidityPct: existing.humidityPct,
                        cacheAgeHours: ageHours,
                        hydrationTarget: target
                    )
                }
            }

            if let fetched = await fetchOpenMeteo(truncatedLat: tLat, truncatedLon: tLon, nowEpoch: nowEpoch) {
                cachedEntry = fetched
                if let encoded = try? JSONEncoder().encode(fetched) {
                    UserDefaults.standard.set(encoded, forKey: Self.cacheKey)
                }
                let target = HydrationEngine.dailyTargetMl(
                    massKg: massKg,
                    tempC: fetched.tempC,
                    humidityPct: fetched.humidityPct,
                    isIndoor: false,
                    creatineSaturationDay: creatineSaturationDay,
                    weatherCacheAgeHours: 0.0
                )
                return WeatherHydrationReading(
                    tempC: fetched.tempC,
                    humidityPct: fetched.humidityPct,
                    cacheAgeHours: 0.0,
                    hydrationTarget: target
                )
            }
        }

        // Offline or location unavailable: reuse fresh cache if <= 6h, else 20 °C / 50% RH fallback.
        if let existing = cachedEntry {
            let ageHours = max(0.0, (nowEpoch - existing.fetchedAtEpochSec) / 3600.0)
            let target = HydrationEngine.dailyTargetMl(
                massKg: massKg,
                tempC: existing.tempC,
                humidityPct: existing.humidityPct,
                isIndoor: false,
                creatineSaturationDay: creatineSaturationDay,
                weatherCacheAgeHours: ageHours
            )
            return WeatherHydrationReading(
                tempC: target.usedFallbackWeather ? Self.fallbackTempC : existing.tempC,
                humidityPct: target.usedFallbackWeather ? Self.fallbackHumidityPct : existing.humidityPct,
                cacheAgeHours: ageHours,
                hydrationTarget: target
            )
        }

        let fallbackTarget = HydrationEngine.dailyTargetMl(
            massKg: massKg,
            tempC: Self.fallbackTempC,
            humidityPct: Self.fallbackHumidityPct,
            isIndoor: false,
            creatineSaturationDay: creatineSaturationDay,
            weatherCacheAgeHours: 999.0
        )
        return WeatherHydrationReading(
            tempC: Self.fallbackTempC,
            humidityPct: Self.fallbackHumidityPct,
            cacheAgeHours: 999.0,
            hydrationTarget: fallbackTarget
        )
    }

    private func fetchOpenMeteo(
        truncatedLat: Double,
        truncatedLon: Double,
        nowEpoch: TimeInterval
    ) async -> WeatherCacheEntry? {
        let latStr = String(format: "%.2f", truncatedLat)
        let lonStr = String(format: "%.2f", truncatedLon)
        guard let url = URL(
            string: "https://api.open-meteo.com/v1/forecast?latitude=\(latStr)&longitude=\(lonStr)&current=temperature_2m,relative_humidity_2m"
        ) else {
            return nil
        }

        var request = URLRequest(url: url, timeoutInterval: 5.0)
        request.setValue("AXISFitness-iOS/1.0", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let decoded = try? JSONDecoder().decode(OpenMeteoResponse.self, from: data),
                  let current = decoded.current else {
                return nil
            }
            return WeatherCacheEntry(
                tempC: current.temperature2m,
                humidityPct: current.relativeHumidity2m,
                fetchedAtEpochSec: nowEpoch,
                truncatedLat: truncatedLat,
                truncatedLon: truncatedLon
            )
        } catch {
            return nil
        }
    }
}

private struct OpenMeteoResponse: Decodable {
    let current: OpenMeteoCurrent?
}

private struct OpenMeteoCurrent: Decodable {
    let temperature2m: Double
    let relativeHumidity2m: Double

    enum CodingKeys: String, CodingKey {
        case temperature2m = "temperature_2m"
        case relativeHumidity2m = "relative_humidity_2m"
    }
}
