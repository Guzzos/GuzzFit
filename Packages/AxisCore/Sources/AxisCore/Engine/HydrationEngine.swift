import Foundation

/// Hydration & Thermoregulation Engine:
/// - 35 ml/kg baseline
/// - Rothfusz/Steadman Heat Index modifier with 6h stale-cache & indoor fallback (20°C / 50% RH)
/// - 2-decimal coordinate truncation (~1.1 km) before any Open-Meteo call
/// - Pre/post run Sweat Rate calibration & >60 min sodium guidance (500–700 mg/L)
/// - Scoped 14–28 day creatine saturation bonus (expires after day 28)
public enum HydrationEngine: Sendable {
    public static func truncateCoordinates(lat: Double, lon: Double) -> (Double, Double) {
        let tLat = (lat * 100.0 + (lat >= 0 ? 1e-9 : -1e-9)).rounded(.towardZero) / 100.0
        let tLon = (lon * 100.0 + (lon >= 0 ? 1e-9 : -1e-9)).rounded(.towardZero) / 100.0
        return (tLat, tLon)
    }

    public static func heatIndexCelsius(tempC: Double, humidityPct: Double) -> Double {
        let rh = min(100.0, max(0.0, humidityPct))
        let tempF = tempC * 9.0 / 5.0 + 32.0
        if tempF < 80.0 {
            let simpleF = 0.5 * (tempF + 61.0 + ((tempF - 68.0) * 1.2) + (rh * 0.094))
            return (simpleF - 32.0) * 5.0 / 9.0
        }

        let t2 = tempF * tempF
        let r2 = rh * rh
        var hiF = -42.379
            + 2.04901523 * tempF
            + 10.14333127 * rh
            - 0.22475541 * tempF * rh
            - 0.00683783 * t2
            - 0.05481717 * r2
            + 0.00122874 * t2 * rh
            + 0.00085282 * tempF * r2
            - 0.00000199 * t2 * r2

        if rh < 13.0 && tempF >= 80.0 && tempF <= 112.0 {
            hiF -= ((13.0 - rh) / 4.0) * sqrt((17.0 - abs(tempF - 95.0)) / 17.0)
        } else if rh > 85.0 && tempF >= 80.0 && tempF <= 87.0 {
            hiF += ((rh - 85.0) / 10.0) * ((87.0 - tempF) / 5.0)
        }

        return (hiF - 32.0) * 5.0 / 9.0
    }

    public static func dailyTargetMl(
        massKg: Double,
        tempC: Double,
        humidityPct: Double,
        isIndoor: Bool,
        creatineSaturationDay: Int?,
        weatherCacheAgeHours: Double
    ) -> HydrationTarget {
        let baseMl = max(0.0, massKg) * 35.0
        let useFallback = isIndoor || weatherCacheAgeHours > 6.0
        let effTemp = useFallback ? 20.0 : tempC
        let effHumidity = useFallback ? 50.0 : humidityPct

        let hiC = heatIndexCelsius(tempC: effTemp, humidityPct: effHumidity)
        let heatModifierMl = hiC > 26.0 ? min(1200.0, (hiC - 26.0) * 70.0) : 0.0

        let creatineBonusMl: Double
        if let day = creatineSaturationDay, (1...28).contains(day) {
            creatineBonusMl = 375.0
        } else {
            creatineBonusMl = 0.0
        }

        return HydrationTarget(
            baseMl: baseMl,
            heatModifierMl: heatModifierMl,
            creatineBonusMl: creatineBonusMl,
            totalMl: baseMl + heatModifierMl + creatineBonusMl,
            usedFallbackWeather: useFallback
        )
    }

    public static func sweatRateLPerHour(
        preKg: Double,
        postKg: Double,
        ingestedL: Double,
        durationHours: Double
    ) -> Double {
        guard durationHours > 0 else { return 0.0 }
        return max(0.0, (preKg - postKg + max(0.0, ingestedL)) / durationHours)
    }

    public static func sodiumGuidanceMgPerL(durationMinutes: Int) -> Double? {
        durationMinutes > 60 ? 600.0 : nil
    }
}
