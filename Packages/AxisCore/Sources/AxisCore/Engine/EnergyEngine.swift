import Foundation

/// Energy Expenditure & Armored Adaptive TDEE Engine:
/// - Age-aware BMR (Schofield/Henry < 19 yrs, Mifflin-St Jeor >= 19 yrs, optional Katch-McArdle)
/// - Minetti (2002) net running cost with ±0.45 slope clamp
/// - Pedometer deduplication against running intervals
/// - Conservative net strength EAT & non-circular TEF
/// - 21–28 day Adaptive TDEE with creatine/return hold-out, null!=0, and outlier trim
public enum EnergyEngine: Sendable {
    public static func bmr(
        massKg: Double,
        heightCm: Double,
        ageYears: Int,
        sex: BiologicalSex,
        bodyFatPct: Double? = nil,
        method: BMRMethod = .auto
    ) -> BMRResult {
        let resolvedMethod: BMRMethod
        switch method {
        case .auto:
            resolvedMethod = ageYears < 19 ? .schofieldHenry : .mifflinStJeor
        case .katchMcArdle:
            resolvedMethod = bodyFatPct != nil
                ? .katchMcArdle
                : (ageYears < 19 ? .schofieldHenry : .mifflinStJeor)
        case .schofieldHenry, .mifflinStJeor:
            resolvedMethod = method
        }

        switch resolvedMethod {
        case .schofieldHenry:
            let heightM = max(0.5, heightCm / 100.0)
            let kcal: Double
            if sex == .male {
                // Henry (2005) 10-18 yrs male: 15.6*m + 266*h_m + 299 (~1846 kcal at 70kg, 171cm)
                kcal = 15.6 * massKg + 266.0 * heightM + 299.0
            } else {
                // Henry (2005) 10-18 yrs female: 9.40*m + 249*h_m + 462
                kcal = 9.40 * massKg + 249.0 * heightM + 462.0
            }
            return BMRResult(kcalPerDay: max(0.0, kcal), equationUsed: .schofieldHenry, uncertaintyBandPct: nil)

        case .mifflinStJeor:
            let base = 10.0 * massKg + 6.25 * heightCm - 5.0 * Double(ageYears)
            let kcal = sex == .male ? (base + 5.0) : (base - 161.0)
            return BMRResult(kcalPerDay: max(0.0, kcal), equationUsed: .mifflinStJeor, uncertaintyBandPct: nil)

        case .katchMcArdle:
            let bf = min(65.0, max(3.0, bodyFatPct ?? 15.0))
            let lbmKg = max(0.0, massKg * (1.0 - bf / 100.0))
            let kcal = 370.0 + 21.6 * lbmKg
            return BMRResult(kcalPerDay: max(0.0, kcal), equationUsed: .katchMcArdle, uncertaintyBandPct: 3.5)

        case .auto:
            return BMRResult(kcalPerDay: 0.0, equationUsed: .schofieldHenry, uncertaintyBandPct: nil)
        }
    }

    public static func minettiNetRunningCost(
        massKg: Double,
        segments: [RunSlopeSegment]
    ) -> Double {
        guard massKg > 0 else { return 0.0 }
        var totalKcal = 0.0
        for seg in segments where seg.distanceKm > 0 {
            let dxMeters = seg.distanceKm * 1000.0
            let rawSlope = seg.elevationDeltaM / dxMeters
            let i = min(0.45, max(-0.45, rawSlope))
            let i2 = i * i
            let i3 = i2 * i
            let i4 = i3 * i
            let i5 = i4 * i
            let crJPerKgM = max(
                0.0,
                155.4 * i5 - 30.4 * i4 - 43.3 * i3 + 46.3 * i2 + 19.5 * i + 3.6
            )
            let crKcalPerKgKm = crJPerKgM * (1000.0 / 4184.0)
            totalKcal += massKg * seg.distanceKm * crKcalPerKgKm
        }
        return totalKcal
    }

    public static func deduplicatePedometerSteps(
        totalDailySteps: Int,
        runStepsDuringIntervals: Int
    ) -> Int {
        max(0, totalDailySteps - max(0, runStepsDuringIntervals))
    }

    public static func strengthEAT(
        durationMinutes: Double,
        workingSets: Int
    ) -> Double {
        guard durationMinutes > 0, workingSets > 0 else { return 0.0 }
        let effectiveMinutes = min(durationMinutes, Double(workingSets) * 3.5 + 10.0)
        let density = Double(workingSets) / max(1.0, durationMinutes)
        let rateKcalPerMin = min(5.0, max(3.0, 3.0 + density * 4.0))
        return max(0.0, effectiveMinutes * rateKcalPerMin)
    }

    public static func plannedTargetWithTEF(
        bmrKcal: Double,
        activityFactor: Double,
        plannedTefRatio: Double = 0.11
    ) -> Double {
        let base = max(0.0, bmrKcal) * max(1.0, activityFactor)
        return base * (1.0 + min(0.15, max(0.0, plannedTefRatio)))
    }

    public static func actualDietaryTEF(
        proteinG: Double,
        carbsG: Double,
        fatG: Double
    ) -> Double {
        let pTef = max(0.0, proteinG) * 4.0 * 0.25
        let cTef = max(0.0, carbsG) * 4.0 * 0.075
        let fTef = max(0.0, fatG) * 9.0 * 0.015
        return pTef + cTef + fTef
    }

    public static func adaptiveTDEE(
        dailyIntakesKcal: [Double?],
        dailyFastedWeightsKg: [Double?],
        holdOutActive: Bool,
        previousTDEE: Double? = nil
    ) -> AdaptiveTDEEResult {
        let validIntakes = dailyIntakesKcal.compactMap { v -> Double? in
            guard let v, v > 0 else { return nil }
            return v
        }

        // Filter non-nil weights and reject single-day spikes > 0.8 kg/day relative to last accepted weigh-in.
        // Do not overwrite lastAccepted on outlier rejection; recover cleanly if 2 consecutive weigh-ins confirm a step change.
        var filteredWeights: [Double] = []
        var lastAcceptedWeight: Double?
        var lastAcceptedDay: Int?
        var pendingOutlier: (day: Int, weight: Double)?

        for (idx, maybeW) in dailyFastedWeightsKg.enumerated() {
            guard let w = maybeW, w > 20.0 else { continue }
            if let prevW = lastAcceptedWeight, let prevDay = lastAcceptedDay {
                let daysElapsed = Double(max(1, idx - prevDay))
                if abs(w - prevW) / daysElapsed <= 0.8 {
                    filteredWeights.append(w)
                    lastAcceptedWeight = w
                    lastAcceptedDay = idx
                    pendingOutlier = nil
                } else if let pending = pendingOutlier,
                          abs(w - pending.weight) / Double(max(1, idx - pending.day)) <= 0.8 {
                    filteredWeights.append(pending.weight)
                    filteredWeights.append(w)
                    lastAcceptedWeight = w
                    lastAcceptedDay = idx
                    pendingOutlier = nil
                } else {
                    pendingOutlier = (day: idx, weight: w)
                }
            } else {
                filteredWeights.append(w)
                lastAcceptedWeight = w
                lastAcceptedDay = idx
            }
        }

        var emaStart: Double?
        var emaEnd: Double?
        if let firstW = filteredWeights.first {
            let alpha = 0.1
            var ema = firstW
            emaStart = ema
            for w in filteredWeights.dropFirst() {
                ema = alpha * w + (1.0 - alpha) * ema
            }
            emaEnd = ema
        }

        if holdOutActive {
            return AdaptiveTDEEResult(
                recommendedTDEE: previousTDEE,
                rawEstimatedTDEE: nil,
                isHoldOutPaused: true,
                validIntakeDays: validIntakes.count,
                validWeighInDays: filteredWeights.count,
                weightEMAKg: emaEnd,
                reason: "Hold-out activo (inicio creatina / retorno): adaptación pausada para evitar falso recorte."
            )
        }

        let nDays = max(dailyIntakesKcal.count, dailyFastedWeightsKg.count)
        let requiredIntake = Int(ceil(Double(max(nDays, 21)) * 5.0 / 7.0))
        let requiredWeights = Int(ceil(Double(max(nDays, 21)) * 4.0 / 7.0))

        guard nDays >= 21,
              validIntakes.count >= requiredIntake,
              filteredWeights.count >= requiredWeights,
              let startEMA = emaStart,
              let endEMA = emaEnd else {
            return AdaptiveTDEEResult(
                recommendedTDEE: previousTDEE,
                rawEstimatedTDEE: nil,
                isHoldOutPaused: false,
                validIntakeDays: validIntakes.count,
                validWeighInDays: filteredWeights.count,
                weightEMAKg: emaEnd,
                reason: "Ventana insuficiente (< 21d o < 5/7 días completos y 4/7 pesajes): se mantiene TDEE previo."
            )
        }

        let meanIntake = validIntakes.reduce(0.0, +) / Double(validIntakes.count)
        let spanDays = Double(max(1, nDays - 1))
        let rawTDEE = meanIntake - ((endEMA - startEMA) * 7700.0 / spanDays)

        let recommended: Double
        if let prev = previousTDEE {
            let maxDelta = 75.0
            recommended = prev + min(maxDelta, max(-maxDelta, rawTDEE - prev))
        } else {
            recommended = rawTDEE
        }

        return AdaptiveTDEEResult(
            recommendedTDEE: max(1000.0, recommended),
            rawEstimatedTDEE: rawTDEE,
            isHoldOutPaused: false,
            validIntakeDays: validIntakes.count,
            validWeighInDays: filteredWeights.count,
            weightEMAKg: endEMA,
            reason: "TDEE adaptativo actualizado (EMA α=0.1, pasos acotados ±75 kcal/sem)."
        )
    }
}
