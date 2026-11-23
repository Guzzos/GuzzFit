import Foundation

/// Natural Hypertrophy Pillar Engine: Kouri normalized FFMI with US Navy uncertainty band,
/// Casey Butt genetic ceiling, WHtR, decoupled 1.0/0.5/0.0 hypertrophy sets (RIR <= 4),
/// running-discounted lower-body MRV, and 14-day waist EMA.
public enum HypertrophyEngine: Sendable {
    public static func normalizedFFMI(
        weightKg: Double,
        heightM: Double,
        bodyFatPct: Double,
        method: BodyFatMethod
    ) -> FFMIResult {
        let clampedBF = min(65.0, max(3.0, bodyFatPct))
        let safeHeightM = max(0.5, heightM)
        let lbmKg = max(0.0, weightKg) * (1.0 - clampedBF / 100.0)
        let ffmi = lbmKg / (safeHeightM * safeHeightM)
        let ffmiNormalized = ffmi + 6.3 * (1.80 - safeHeightM)

        let band: Double
        switch method {
        case .usNavy: band = 0.9
        case .isakSkinfolds: band = 0.45
        case .dexa: band = 0.25
        }

        return FFMIResult(
            lbmKg: lbmKg,
            ffmi: ffmi,
            ffmiNormalized: ffmiNormalized,
            uncertaintyBand: band,
            method: method
        )
    }

    public static func caseyButtCeiling(
        heightCm: Double,
        wristCm: Double,
        ankleCm: Double,
        bodyFatPct: Double
    ) -> CaseyButtCeiling {
        let hIn = max(40.0, heightCm / 2.54)
        let wIn = max(4.0, wristCm / 2.54)
        let aIn = max(5.0, ankleCm / 2.54)
        let bf = min(40.0, max(4.0, bodyFatPct))

        let maxLbmLbs = pow(hIn, 1.5)
            * (sqrt(wIn) / 22.667 + sqrt(aIn) / 17.0104)
            * (bf / 224.0 + 1.0)
        let maxLbmKg = maxLbmLbs * 0.45359237
        let maxBwKg = maxLbmKg / max(0.01, 1.0 - bf / 100.0)

        let chestCm = (1.6817 * wIn + 1.3759 * aIn + 0.3314 * hIn) * 2.54
        let armCm = (1.1709 * wIn + 0.1350 * hIn) * 2.54
        let forearmCm = (0.9500 * wIn + 0.1041 * hIn) * 2.54
        let neckCm = (1.1875 * wIn + 0.1301 * hIn) * 2.54
        let thighCm = (1.4737 * aIn + 0.1918 * hIn) * 2.54
        let calfCm = (0.9812 * aIn + 0.1250 * hIn) * 2.54

        return CaseyButtCeiling(
            maxLbmKg: maxLbmKg,
            maxBodyweightKg: maxBwKg,
            chestCm: chestCm,
            armCm: armCm,
            forearmCm: forearmCm,
            neckCm: neckCm,
            thighCm: thighCm,
            calfCm: calfCm
        )
    }

    public static func whtr(waistCm: Double, heightCm: Double) -> Double {
        guard heightCm > 0, waistCm >= 0 else { return 0.0 }
        return waistCm / heightCm
    }

    public static func effectiveHypertrophySets(sets: [WorkingSetContribution]) -> Double {
        sets.reduce(0.0) { acc, item in
            guard (0...4).contains(item.rir) else { return acc }
            switch item.role {
            case .primary: return acc + 1.0
            case .synergist: return acc + 0.5
            case .stabilizer: return acc
            }
        }
    }

    public static func fatigueSetLoad(sets: [WorkingSetContribution]) -> Double {
        sets.reduce(0.0) { acc, item in
            switch item.role {
            case .primary: return acc + 1.0
            case .synergist: return acc + 0.45
            case .stabilizer: return acc + 0.20
            }
        }
    }

    public static func adjustedLowerBodyMRV(baseMRV: Double, weeklyRunningKm: Double) -> Double {
        let discount = max(0.55, 1.0 - 0.015 * max(0.0, weeklyRunningKm))
        return max(0.0, baseMRV) * discount
    }

    public static func waistEMA14d(measurementsCm: [Double]) -> Double {
        guard let first = measurementsCm.first else { return 0.0 }
        let alpha = 2.0 / 15.0
        var ema = first
        for value in measurementsCm.dropFirst() {
            ema = alpha * value + (1.0 - alpha) * ema
        }
        return ema
    }
}
