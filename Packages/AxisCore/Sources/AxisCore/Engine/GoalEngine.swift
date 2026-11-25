import Foundation

public enum AthleteSex: String, Codable, Sendable, CaseIterable {
    case male = "Hombre"
    case female = "Mujer"
}

public enum ArgentineProvince: String, Codable, Sendable, CaseIterable, Identifiable {
    case sanLuis = "san_luis"
    case mendoza = "mendoza"
    case cordoba = "cordoba"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .sanLuis: return "San Luis"
        case .mendoza: return "Mendoza"
        case .cordoba: return "Córdoba"
        }
    }

    /// Reference altitude in meters above sea level (informational barometric context only).
    public var capitalAltitudeM: Int {
        switch self {
        case .sanLuis: return 709
        case .mendoza: return 769
        case .cordoba: return 402
        }
    }

    /// Barometric oxygen pressure ratio vs sea level (informational; O2% in air remains 20.9%).
    public var relativeBarometricPressurePct: Double {
        switch self {
        case .sanLuis: return 92.0
        case .mendoza: return 91.3
        case .cordoba: return 95.4
        }
    }

    /// Typical daytime dry/aridity seasonal baseline (Cuyo semi-arid / arid vs Córdoba) when live Open-Meteo is offline.
    public var offlineClimateNormal: (tempC: Double, humidityPct: Double, aridityBonusMl: Double) {
        switch self {
        case .sanLuis: return (23.0, 42.0, 120.0)
        case .mendoza: return (24.0, 35.0, 180.0)
        case .cordoba: return (24.0, 56.0, 80.0)
        }
    }
}

public enum GoalObjectiveKind: String, Codable, Sendable, CaseIterable {
    case leanMuscleStages = "masa_etapas"
    case athleticRecomp = "recomposicion"
    case fatLossClean = "definicion"
}

public enum ActivityLevel: String, Codable, Sendable, CaseIterable, Identifiable {
    case sedentary = "sedentario"
    case light = "ligero"
    case moderate = "moderado"
    case active = "activo"
    case veryActive = "muy_alto"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .sedentary: return "Bajo"
        case .light: return "Ligero (1–2×)"
        case .moderate: return "Moderado (3–4×)"
        case .active: return "Alto (5–6× / EF)"
        case .veryActive: return "Muy alto"
        }
    }

    public var multiplier: Double {
        switch self {
        case .sedentary: return 1.30
        case .light: return 1.42
        case .moderate: return 1.55
        case .active: return 1.72
        case .veryActive: return 1.85
        }
    }
}

public struct AthleteGoalInput: Codable, Sendable, Equatable {
    public var sex: AthleteSex
    public var province: ArgentineProvince
    public var objective: GoalObjectiveKind
    public var targetBodyFatPct: Double
    public var activityLevel: ActivityLevel

    public init(
        sex: AthleteSex = .male,
        province: ArgentineProvince = .sanLuis,
        objective: GoalObjectiveKind = .leanMuscleStages,
        targetBodyFatPct: Double = 12.0,
        activityLevel: ActivityLevel = .moderate
    ) {
        self.sex = sex
        self.province = province
        self.objective = objective
        self.targetBodyFatPct = targetBodyFatPct
        self.activityLevel = activityLevel
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.sex = try c.decodeIfPresent(AthleteSex.self, forKey: .sex) ?? .male
        self.province = try c.decodeIfPresent(ArgentineProvince.self, forKey: .province) ?? .sanLuis
        self.objective = try c.decodeIfPresent(GoalObjectiveKind.self, forKey: .objective) ?? .leanMuscleStages
        self.targetBodyFatPct = try c.decodeIfPresent(Double.self, forKey: .targetBodyFatPct) ?? 12.0
        self.activityLevel = try c.decodeIfPresent(ActivityLevel.self, forKey: .activityLevel) ?? .moderate
    }
}

public struct GoalStagePlan: Codable, Sendable, Equatable {
    public var currentLeanMassKg: Double
    public var naturalCeilingLeanMassKg: Double?
    public var nextStageTargetLeanKg: Double
    public var weeklyGainTargetKg: Double
    public var estimatedWeeksForStage: Int
    public var calorieSurplusOrDeficitKcal: Double
    public var explanation: String
}

public struct NutritionGoalTargets: Codable, Sendable, Equatable {
    public var tdeeKcal: Double
    public var targetKcal: Double
    public var proteinG: Double
    public var carbsG: Double
    public var fatMinFloorG: Double
    public var fatTargetG: Double
    public var fiberMinG: Double
    public var addedSugarMaxG: Double
    public var hydrationTargetMl: Double
    public var climateNote: String
}

public enum HormoneAndAcneVerdict: String, Codable, Sendable {
    case optimal = "Óptimo"
    case watch = "Ajustar"
    case alert = "Prioritario"
}

public struct NutritionClinicalSignals: Codable, Sendable, Equatable {
    public var acneVerdict: HormoneAndAcneVerdict
    public var acneNote: String
    public var testosteroneVerdict: HormoneAndAcneVerdict
    public var testosteroneNote: String
}

/// GoalEngine computes realistic staged hypertrophy plans and macro/micro targets
/// with strict adolescent clinical guardrails (`age < 19`, zero supplements, `SpineEngine` priority).
public enum GoalEngine: Sendable {
    public static func usNavyBodyFatPct(
        sex: AthleteSex,
        heightCm: Double,
        waistCm: Double,
        neckCm: Double,
        hipsCm: Double? = nil
    ) -> Double? {
        guard heightCm > 100, waistCm > 40, neckCm > 20 else { return nil }
        if sex == .male {
            let diff = waistCm - neckCm
            guard diff > 5.0 else { return nil }
            let bf = 495.0 / (1.0324 - 0.19077 * log10(diff) + 0.15456 * log10(heightCm)) - 450.0
            return min(55.0, max(4.0, bf))
        } else {
            guard let hips = hipsCm, hips > 50 else { return nil }
            let sum = waistCm + hips - neckCm
            guard sum > 10.0 else { return nil }
            let bf = 495.0 / (1.29579 - 0.35004 * log10(sum) + 0.22100 * log10(heightCm)) - 450.0
            return min(55.0, max(10.0, bf))
        }
    }

    public static func buildStagePlan(
        weightKg: Double,
        bodyFatPct: Double?,
        ceiling: CaseyButtCeiling?,
        goal: AthleteGoalInput,
        ageYears: Int
    ) -> GoalStagePlan? {
        guard let bf = bodyFatPct else { return nil }
        let leanKg = max(20.0, weightKg * (1.0 - bf / 100.0))
        let isAdolescent = ageYears < 19
        let minSafeBF = goal.sex == .male ? (isAdolescent ? 10.0 : 8.0) : (isAdolescent ? 18.0 : 16.0)
        let safeTargetBF = max(minSafeBF, min(35.0, goal.targetBodyFatPct))

        let nextStageLean: Double
        let weeklyTarget: Double
        let surplus: Double
        let explanation: String

        switch goal.objective {
        case .leanMuscleStages:
            // Realistic staged milestone (+3.0 kg lean or capped to natural ceiling)
            let headroom = ceiling.map { max(0.0, $0.maxLbmKg - leanKg) } ?? 8.0
            let stageGain = min(3.0, max(0.5, headroom))
            nextStageLean = leanKg + stageGain
            // Adolescent guardrail: 0.25–0.45% BW/week (~0.2–0.3 kg/week), +250–350 kcal surplus
            weeklyTarget = min(weightKg * 0.0045, max(weightKg * 0.0025, 0.22))
            let conservativeForBF = bf > safeTargetBF + 5.0
            surplus = conservativeForBF ? 200.0 : (isAdolescent ? 300.0 : 350.0)
            let wks = max(8, Int((stageGain / max(0.15, weeklyTarget * 0.7)).rounded()))
            explanation = conservativeForBF
                ? "Etapa conservadora de +\(String(format: "%.1f", stageGain)) kg magros (+200 kcal para acercarte a tu \(Int(safeTargetBF))% de grasa objetivo sin taparte)."
                : "Etapa de +\(String(format: "%.1f", stageGain)) kg magros (superávit moderado +\(Int(surplus)) kcal para cuidar composición y columna)."
            return GoalStagePlan(
                currentLeanMassKg: leanKg,
                naturalCeilingLeanMassKg: ceiling?.maxLbmKg,
                nextStageTargetLeanKg: nextStageLean,
                weeklyGainTargetKg: weeklyTarget,
                estimatedWeeksForStage: wks,
                calorieSurplusOrDeficitKcal: surplus,
                explanation: explanation
            )

        case .athleticRecomp:
            nextStageLean = leanKg + 1.5
            weeklyTarget = 0.0
            surplus = 0.0
            return GoalStagePlan(
                currentLeanMassKg: leanKg,
                naturalCeilingLeanMassKg: ceiling?.maxLbmKg,
                nextStageTargetLeanKg: nextStageLean,
                weeklyGainTargetKg: weeklyTarget,
                estimatedWeeksForStage: 16,
                calorieSurplusOrDeficitKcal: surplus,
                explanation: "Mantenimiento calórico con alta proteína para ganar músculo y tender hacia \(Int(safeTargetBF))% de grasa."
            )

        case .fatLossClean:
            nextStageLean = leanKg
            weeklyTarget = isAdolescent ? -weightKg * 0.003 : -weightKg * 0.005
            surplus = isAdolescent ? -200.0 : -350.0
            let targetWeightKg = leanKg / max(0.5, 1.0 - safeTargetBF / 100.0)
            let fatToLose = max(0.5, weightKg - targetWeightKg)
            let estWeeks = max(4, Int((fatToLose / max(0.15, abs(weeklyTarget))).rounded()))
            return GoalStagePlan(
                currentLeanMassKg: leanKg,
                naturalCeilingLeanMassKg: ceiling?.maxLbmKg,
                nextStageTargetLeanKg: nextStageLean,
                weeklyGainTargetKg: weeklyTarget,
                estimatedWeeksForStage: estWeeks,
                calorieSurplusOrDeficitKcal: surplus,
                explanation: isAdolescent
                    ? "Déficit muy suave (−200 kcal, ~\(estWeeks) sem hasta \(Int(safeTargetBF))% grasa): en crecimiento no se recomiendan recortes agresivos."
                    : "Déficit controlado (−350 kcal, ~\(estWeeks) sem hasta \(Int(safeTargetBF))% grasa) protegiendo masa magra."
            )
        }
    }

    public static func nutritionTargets(
        weightKg: Double,
        heightCm: Double,
        ageYears: Int,
        sex: AthleteSex,
        province: ArgentineProvince,
        stagePlan: GoalStagePlan?,
        weatherTempC: Double?,
        weatherHumidityPct: Double?,
        isIndoor: Bool,
        creatineSaturationDay: Int?,
        activityFactor: Double = 1.55
    ) -> NutritionGoalTargets {
        // Unified BMR via EnergyEngine (Henry 2005 weight+height < 19 yrs; Mifflin-St Jeor >= 19 yrs)
        let bioSex: BiologicalSex = sex == .male ? .male : .female
        let bmr = EnergyEngine.bmr(
            massKg: weightKg,
            heightCm: heightCm,
            ageYears: ageYears,
            sex: bioSex,
            bodyFatPct: nil,
            method: .auto
        ).kcalPerDay

        let tdee = bmr * max(1.15, min(2.2, activityFactor))
        let adj = stagePlan?.calorieSurplusOrDeficitKcal ?? 250.0
        let targetKcal = max(1600.0, tdee + adj)

        let proteinG = (weightKg * 2.0).rounded()
        // Hormonal / testosterone floor: >= 0.9 g/kg and >= 22% of total kcal
        let fatMinFloorG = max(weightKg * 0.9, (targetKcal * 0.22) / 9.0).rounded()
        let fatTargetG = max(fatMinFloorG, (targetKcal * 0.26) / 9.0).rounded()
        let remainingKcal = max(200.0, targetKcal - proteinG * 4.0 - fatTargetG * 9.0)
        let carbsG = (remainingKcal / 4.0).rounded()

        let normal = province.offlineClimateNormal
        let effT = weatherTempC ?? normal.tempC
        let effRH = weatherHumidityPct ?? normal.humidityPct
        let baseHydration = HydrationEngine.dailyTargetMl(
            massKg: weightKg,
            tempC: effT,
            humidityPct: effRH,
            isIndoor: isIndoor,
            creatineSaturationDay: creatineSaturationDay,
            weatherCacheAgeHours: weatherTempC != nil ? 1.0 : 0.0
        )
        let totalWater = (baseHydration.totalMl + (isIndoor ? 0.0 : normal.aridityBonusMl)).rounded()
        let climateNote = "\(province.displayName) (\(province.capitalAltitudeM) m s.n.m. · \(Int(province.relativeBarometricPressurePct))% presión mar · \(Int(effT))°C / \(Int(effRH))% HR)"

        return NutritionGoalTargets(
            tdeeKcal: tdee.rounded(),
            targetKcal: targetKcal.rounded(),
            proteinG: proteinG,
            carbsG: carbsG,
            fatMinFloorG: fatMinFloorG,
            fatTargetG: fatTargetG,
            fiberMinG: max(25.0, (targetKcal / 1000.0) * 14.0).rounded(),
            addedSugarMaxG: 25.0,
            hydrationTargetMl: totalWater,
            climateNote: climateNote
        )
    }

    public static func evaluateClinicalSignals(
        loggedFatG: Double,
        fatMinFloorG: Double,
        loggedAddedSugarG: Double,
        addedSugarMaxG: Double,
        loggedFiberG: Double,
        sugarDataCoveragePct: Double,
        sleepHours: Double?
    ) -> NutritionClinicalSignals {
        let acneVerdict: HormoneAndAcneVerdict
        let acneNote: String
        if loggedAddedSugarG > addedSugarMaxG * 1.3 {
            acneVerdict = .alert
            acneNote = "Azúcar añadido estimado alto (\(Int(loggedAddedSugarG))g > \(Int(addedSugarMaxG))g). Priorizá fruta entera + fibra; si persiste el acné, consultá a un dermatólogo."
        } else if loggedAddedSugarG > addedSugarMaxG || loggedFiberG < 18.0 {
            acneVerdict = .watch
            acneNote = "Moderá azúcares refinados y sumá fibra (cobertura \(Int(sugarDataCoveragePct))%). La fructosa natural de fruta entera es preferible a jugos/jarabes."
        } else {
            acneVerdict = .optimal
            acneNote = "Carga glucémica bajo control (cobertura de dato \(Int(sugarDataCoveragePct))%)."
        }

        let testoVerdict: HormoneAndAcneVerdict
        let testoNote: String
        if loggedFatG < fatMinFloorG * 0.75 || (sleepHours ?? 8.0) < 6.5 {
            testoVerdict = .alert
            testoNote = "Grasas (\(Int(loggedFatG))g) por debajo del piso hormonal (\(Int(fatMinFloorG))g) o sueño insuficiente. Priorizá huevos, palta, aceite de oliva y ≥8 h de sueño."
        } else if loggedFatG < fatMinFloorG {
            testoVerdict = .watch
            testoNote = "Faltan \(Int(fatMinFloorG - loggedFatG))g de grasas saludables hoy para sostener el entorno hormonal (sin suplementos)."
        } else {
            testoVerdict = .optimal
            testoNote = "Piso de grasas saludables cubierto (\(Int(loggedFatG))g ≥ \(Int(fatMinFloorG))g)."
        }

        return NutritionClinicalSignals(
            acneVerdict: acneVerdict,
            acneNote: acneNote,
            testosteroneVerdict: testoVerdict,
            testosteroneNote: testoNote
        )
    }
}
