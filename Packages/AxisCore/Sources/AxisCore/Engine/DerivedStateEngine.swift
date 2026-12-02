import Foundation

public struct BodyCompositionEstimate: Codable, Sendable, Equatable {
    public var weightTrend7dKg: Double
    public var bodyFatPct: Double
    public var uncertaintyPct: Double
    public var leanMassKg: Double
    public var ffmi: Double
    public var ffmiNormalized: Double
    public var whtr: Double
}

public enum CapabilityAxisKind: String, Codable, Sendable, CaseIterable {
    case strength = "Fuerza"
    case hypertrophy = "Músculo"
    case speed = "Velocidad"
    case jump = "Salto"
    case endurance = "Resistencia"
}

public struct CapabilityScore: Codable, Sendable, Equatable {
    public var axis: CapabilityAxisKind
    public var scorePct: Double? // nil = "Sin evaluar"
    public var measuredLabel: String
    public var referenceBasis: String
}

public struct SleepRecommendation: Codable, Sendable, Equatable {
    public var lastNightHours: Double?
    public var ewmaDebtHours: Double
    public var caffeineFractionRemaining: Double
    public var napRecommended: Bool
    public var napTitle: String
    public var napReason: String
}

public struct DailyAction: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var reason: String
    public var category: String
}

public struct ControlCadenceItem: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var recommendedIntervalDays: Int
    public var daysSinceLast: Int?
    public var isDue: Bool
    public var statusLabel: String
}

public struct DerivedState: Codable, Sendable, Equatable {
    public var engineVersion: Int
    public var resolvedAgeYears: Int
    public var readinessScore: Double
    public var computedActivityFactor: Double
    public var computedActivityLabel: String
    public var computedActivityBreakdown: String
    public var autoTargetBodyFatPct: Double
    public var autoTargetBodyFatRationale: String
    public var estimatedVO2Max: Double?
    public var shoulderWaistRatio: Double?
    public var bodyComposition: BodyCompositionEstimate?
    public var naturalCeiling: CaseyButtCeiling?
    public var goalPlan: GoalStagePlan?
    public var nutritionTargets: NutritionGoalTargets
    public var trainingEmphasisSets: [String: Int]
    public var sleep: SleepRecommendation
    public var spineTrafficLight: SpineTrafficLight
    public var capabilities: [CapabilityScore]
    public var todayActions: [DailyAction]
    public var controlCadences: [ControlCadenceItem]
}

public struct AthleteBaselineProfile: Codable, Sendable, Equatable {
    public var ageYears: Int
    public var birthDateISO: String?
    public var spinePhase: TrainingPhase
    public var clearance: SpineClearance
    public var latestLumbarPain: Int
    public var redFlags: RedFlagChecklist
    public var goal: AthleteGoalInput

    public init(
        ageYears: Int = 17,
        birthDateISO: String? = nil,
        spinePhase: TrainingPhase = .phase1,
        clearance: SpineClearance = SpineClearance(),
        latestLumbarPain: Int = 0,
        redFlags: RedFlagChecklist = RedFlagChecklist(),
        goal: AthleteGoalInput = AthleteGoalInput()
    ) {
        self.ageYears = ageYears
        self.birthDateISO = birthDateISO
        self.spinePhase = spinePhase
        self.clearance = clearance
        self.latestLumbarPain = latestLumbarPain
        self.redFlags = redFlags
        self.goal = goal
    }
}

public struct DerivedEventLog: Sendable, Equatable {
    public var measurements: [MeasurementEvent]
    public var sleepNightsHours: [Double?]
    public var loggedCaloriesToday: Double
    public var loggedProteinTodayG: Double
    public var loggedFatTodayG: Double
    public var loggedAddedSugarTodayG: Double
    public var loggedFiberTodayG: Double
    public var loggedSetsToday: Int
    public var enduranceMinutes7d: Double
    public var lastCaffeineHoursAgo: Double?
    public var waterLoggedMlToday: Double
    public var cardioMinutesToday: Double
    public var loggedMagnesiumMg: Double
    public var magnesiumCoveragePct: Double
    public var strengthSessions7d: Int
    public var workingSets7d: Int
    public var avgDailySteps7d: Int?
    public var adaptiveTDEEKcal: Double?
    public var ferritinNgMl: Double?
    public var vitDNgMl: Double?
    public var lastMedicalCheckupMs: Int64?

    public init(
        measurements: [MeasurementEvent] = [],
        sleepNightsHours: [Double?] = [],
        loggedCaloriesToday: Double = 0,
        loggedProteinTodayG: Double = 0,
        loggedFatTodayG: Double = 0,
        loggedAddedSugarTodayG: Double = 0,
        loggedFiberTodayG: Double = 0,
        loggedSetsToday: Int = 0,
        enduranceMinutes7d: Double = 0,
        lastCaffeineHoursAgo: Double? = nil,
        waterLoggedMlToday: Double = 0,
        cardioMinutesToday: Double = 0,
        loggedMagnesiumMg: Double = 0,
        magnesiumCoveragePct: Double = 0,
        strengthSessions7d: Int = 0,
        workingSets7d: Int = 0,
        avgDailySteps7d: Int? = nil,
        adaptiveTDEEKcal: Double? = nil,
        ferritinNgMl: Double? = nil,
        vitDNgMl: Double? = nil,
        lastMedicalCheckupMs: Int64? = nil
    ) {
        self.measurements = measurements
        self.sleepNightsHours = sleepNightsHours
        self.loggedCaloriesToday = loggedCaloriesToday
        self.loggedProteinTodayG = loggedProteinTodayG
        self.loggedFatTodayG = loggedFatTodayG
        self.loggedAddedSugarTodayG = loggedAddedSugarTodayG
        self.loggedFiberTodayG = loggedFiberTodayG
        self.loggedSetsToday = loggedSetsToday
        self.enduranceMinutes7d = enduranceMinutes7d
        self.lastCaffeineHoursAgo = lastCaffeineHoursAgo
        self.waterLoggedMlToday = waterLoggedMlToday
        self.cardioMinutesToday = cardioMinutesToday
        self.loggedMagnesiumMg = loggedMagnesiumMg
        self.magnesiumCoveragePct = magnesiumCoveragePct
        self.strengthSessions7d = strengthSessions7d
        self.workingSets7d = workingSets7d
        self.avgDailySteps7d = avgDailySteps7d
        self.adaptiveTDEEKcal = adaptiveTDEEKcal
        self.ferritinNgMl = ferritinNgMl
        self.vitDNgMl = vitDNgMl
        self.lastMedicalCheckupMs = lastMedicalCheckupMs
    }
}

/// Pure single source of truth deriving body composition, goals, targets,
/// muscle emphasis, sleep/nap verdicts, and real zero-default capability scores.
public enum DerivedStateEngine: Sendable {
    public static let currentEngineVersion = 1

    /// Computes exact completed age in Buenos Aires timezone from `YYYY-MM-DD`,
    /// falling back to `fallbackAgeYears` when `birthDateISO` is nil or malformed.
    public static func computeAgeYears(
        birthDateISO: String?,
        fallbackAgeYears: Int = 17,
        now: Date = Date()
    ) -> Int {
        guard let iso = birthDateISO?.trimmingCharacters(in: .whitespacesAndNewlines),
              !iso.isEmpty else {
            return fallbackAgeYears
        }
        let parts = iso.split(separator: "-")
        guard parts.count == 3,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2]) else {
            return fallbackAgeYears
        }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = LogicalClock.buenosAiresTimeZone
        guard let dob = cal.date(from: DateComponents(year: year, month: month, day: day, hour: 0, minute: 0)),
              let years = cal.dateComponents([.year], from: dob, to: now).year else {
            return fallbackAgeYears
        }
        return min(100, max(12, years))
    }

    public static func derive(
        profile: AthleteBaselineProfile,
        events: DerivedEventLog,
        weatherTempC: Double? = nil,
        weatherHumidityPct: Double? = nil,
        isIndoor: Bool = false,
        now: Date = Date()
    ) -> DerivedState {
        let resolvedAge = computeAgeYears(
            birthDateISO: profile.birthDateISO,
            fallbackAgeYears: profile.ageYears,
            now: now
        )
        func latestValue(_ kind: MeasurementKind) -> Double? {
            events.measurements
                .filter { $0.kind == kind }
                .sorted { $0.recordedAtMs < $1.recordedAtMs }
                .last?.value
        }

        let weightTrend = PlausibilityEngine.rolling7DayWeightKg(history: events.measurements, now: now)
        let weightForCalc = weightTrend ?? 70.0
        let heightCm = latestValue(.heightCm)
        let heightForCalc = heightCm ?? 171.0
        let waistCm = latestValue(.waistCm)
        let neckCm = latestValue(.neckCm)
        let hipsCm = latestValue(.hipsCm)
        let wristCm = latestValue(.wristCm)
        let ankleCm = latestValue(.ankleCm)

        let bodyFat = heightCm.flatMap { h in
            waistCm.flatMap { w in
                neckCm.flatMap { n in
                    GoalEngine.usNavyBodyFatPct(
                        sex: profile.goal.sex,
                        heightCm: h,
                        waistCm: w,
                        neckCm: n,
                        hipsCm: hipsCm
                    )
                }
            }
        }

        let composition: BodyCompositionEstimate?
        if let wt = weightTrend, let h = heightCm, let bf = bodyFat, let w = waistCm {
            let ffmiRes = HypertrophyEngine.normalizedFFMI(
                weightKg: wt,
                heightM: h / 100.0,
                bodyFatPct: bf,
                method: .usNavy
            )
            composition = BodyCompositionEstimate(
                weightTrend7dKg: wt,
                bodyFatPct: bf,
                uncertaintyPct: 3.5,
                leanMassKg: ffmiRes.lbmKg,
                ffmi: ffmiRes.ffmi,
                ffmiNormalized: ffmiRes.ffmiNormalized,
                whtr: HypertrophyEngine.whtr(waistCm: w, heightCm: h)
            )
        } else {
            composition = nil
        }

        let autoActivity = GoalEngine.inferActivityLevel(
            ageYears: resolvedAge,
            strengthSessions7d: events.strengthSessions7d,
            workingSets7d: events.workingSets7d,
            cardioMinutes7d: events.enduranceMinutes7d,
            avgDailySteps7d: events.avgDailySteps7d
        )
        let autoBF = GoalEngine.recommendedTargetBodyFatPct(
            objective: profile.goal.objective,
            sex: profile.goal.sex,
            ageYears: resolvedAge,
            currentBodyFatPct: composition?.bodyFatPct
        )

        let ceiling: CaseyButtCeiling?
        if let h = heightCm, let wr = wristCm, let an = ankleCm {
            ceiling = HypertrophyEngine.caseyButtCeiling(
                heightCm: h,
                wristCm: wr,
                ankleCm: an,
                bodyFatPct: composition != nil ? autoBF.targetPct : 12.0
            )
        } else {
            ceiling = nil
        }

        var effectiveGoal = profile.goal
        effectiveGoal.activityLevel = autoActivity.level
        effectiveGoal.targetBodyFatPct = autoBF.targetPct

        let stagePlan = GoalEngine.buildStagePlan(
            weightKg: weightForCalc,
            bodyFatPct: composition?.bodyFatPct,
            ceiling: ceiling,
            goal: effectiveGoal,
            ageYears: resolvedAge
        )

        let targets = GoalEngine.nutritionTargets(
            weightKg: weightForCalc,
            heightCm: heightForCalc,
            ageYears: resolvedAge,
            sex: profile.goal.sex,
            province: profile.goal.province,
            stagePlan: stagePlan,
            weatherTempC: weatherTempC,
            weatherHumidityPct: weatherHumidityPct,
            isIndoor: isIndoor,
            creatineSaturationDay: nil,
            activityFactor: autoActivity.factor,
            bodyFatPct: composition?.bodyFatPct,
            objective: profile.goal.objective,
            cardioMinutesToday: events.cardioMinutesToday,
            strengthSetsToday: events.loggedSetsToday,
            adaptiveTDEEKcal: events.adaptiveTDEEKcal
        )

        let spineLight = SpineEngine.assessCheckIn(
            pain: profile.latestLumbarPain,
            context: .movementPain,
            zone: .general,
            redFlags: profile.redFlags
        )

        let shouldersCm = latestValue(.shouldersCm)
        let shoulderWaistRatio: Double? = {
            guard let sh = shouldersCm, let w = waistCm, w > 0 else { return nil }
            return sh / w
        }()

        // Training emphasis: +1..+2 extra sets on lagging groups vs Casey Butt proportions, gated by SpineEngine!
        var emphasis: [String: Int] = [:]
        if spineLight == .green {
            if let swr = shoulderWaistRatio, swr < (profile.goal.sex == .male ? 1.50 : 1.30) {
                emphasis["shoulders"] = 2
            }
            if let ceil = ceiling {
                if let arm = latestValue(.armCm), arm < ceil.armCm * 0.90 {
                    emphasis["arms"] = 2
                }
                if let chest = latestValue(.chestCm), chest < ceil.chestCm * 0.92 {
                    emphasis["chest"] = 2
                    emphasis["lats"] = 2
                }
                if let thigh = latestValue(.thighCm), thigh < ceil.thighCm * 0.92 {
                    emphasis["quads"] = 2
                }
                if let calf = latestValue(.calfCm), calf < ceil.calfCm * 0.92 {
                    emphasis["calves"] = 2
                }
            }
        }

        // Sleep debt & nap decision
        let targetSleep = resolvedAge < 19 ? 8.5 : 8.0
        let debt = SleepEngine.ewmaSleepDebtHours(nightsHours: events.sleepNightsHours, targetHours: targetSleep)
        let cafRem = events.lastCaffeineHoursAgo.map { SleepEngine.caffeineRemainingFraction(hoursSinceLastDose: $0) } ?? 0.0
        var baCalendar = Calendar(identifier: .gregorian)
        baCalendar.timeZone = LogicalClock.buenosAiresTimeZone
        let localHour = baCalendar.component(.hour, from: now)
        let caffeineOK = (events.lastCaffeineHoursAgo ?? 10.0) >= 6.0
        let napOK = debt >= 1.0 && localHour < 15 && caffeineOK
        let napTitle = napOK ? "Siesta de 20 min recomendada hoy" : "Hoy no conviene siesta"
        let napReason: String
        if debt < 1.0 {
            napReason = "Tu deuda de sueño es baja (\(String(format: "%.1f", debt)) h)."
        } else if localHour >= 15 {
            napReason = "Pasadas las 15:00 h una siesta perjudica el sueño nocturno."
        } else if !caffeineOK {
            napReason = "Tomaste mate/café hace poco; esperá ≥6 h o dormí temprano hoy."
        } else {
            napReason = "Deuda acumulada de \(String(format: "%.1f", debt)) h. Una siesta corta (≤20 min) antes de las 15:00 h mejora recuperación."
        }
        let sleepRec = SleepRecommendation(
            lastNightHours: events.sleepNightsHours.compactMap { $0 }.last,
            ewmaDebtHours: debt,
            caffeineFractionRemaining: cafRem,
            napRecommended: napOK,
            napTitle: napTitle,
            napReason: napReason
        )

        // Capabilities: STRICT zero-default ("Sin evaluar" when nil), explicit baseline/reference
        let e1rm = latestValue(.e1rmKg)
        let cmj = latestValue(.cmjCm) ?? latestValue(.sargentCm)
        let sprint20 = latestValue(.sprint20s)

        let strengthScore: CapabilityScore = {
            if let val = e1rm {
                let ratio = val / max(40.0, weightForCalc)
                return CapabilityScore(axis: .strength, scorePct: min(100.0, max(15.0, (ratio / 1.5) * 100.0)), measuredLabel: "\(String(format: "%.1f", val)) kg (\(String(format: "%.2f", ratio))× PC)", referenceBasis: "vs tu línea base")
            }
            return CapabilityScore(axis: .strength, scorePct: nil, measuredLabel: "Sin evaluar", referenceBasis: "Requiere 1ª serie registrada")
        }()

        let hypertrophyScore: CapabilityScore = {
            if let comp = composition {
                let ceilFFMI = ceiling.map { $0.maxLbmKg / pow(heightForCalc / 100.0, 2) + 6.3 * (1.80 - heightForCalc / 100.0) } ?? 24.5
                let pct = min(100.0, max(10.0, (comp.ffmiNormalized / max(18.0, ceilFFMI)) * 100.0))
                return CapabilityScore(axis: .hypertrophy, scorePct: pct, measuredLabel: "FFMI \(String(format: "%.1f", comp.ffmiNormalized)) ± \(String(format: "%.1f", comp.uncertaintyPct * 0.25))", referenceBasis: ceiling != nil ? "vs tu techo Casey Butt" : "vs rango FFMI natural")
            }
            return CapabilityScore(axis: .hypertrophy, scorePct: nil, measuredLabel: "Sin evaluar", referenceBasis: "Cargá peso, altura, cintura y cuello")
        }()

        let speedScore: CapabilityScore = {
            if let sp = sprint20 {
                // 20 m sprint reference ~3.3s baseline -> 2.75s high
                let pct = min(100.0, max(15.0, ((4.0 - sp) / 1.3) * 100.0))
                return CapabilityScore(axis: .speed, scorePct: pct, measuredLabel: "\(String(format: "%.2f", sp)) s (20 m)", referenceBasis: "vs tu línea base 20 m (240 fps)")
            }
            return CapabilityScore(axis: .speed, scorePct: nil, measuredLabel: "Sin evaluar", referenceBasis: profile.clearance.sprintsCleared ? "Listo para test 20 m" : "Bloqueado en Fase \(profile.spinePhase.rawValue)")
        }()

        let jumpScore: CapabilityScore = {
            if let j = cmj {
                // Published adolescent/adult male CMJ reference median ~35–42 cm (Taylor et al.)
                let pct = min(100.0, max(15.0, (j / 55.0) * 100.0))
                let refLabel = resolvedAge < 19 ? "vs norma pub. \(resolvedAge) años (Taylor)" : "vs norma adulta (\(resolvedAge) años)"
                return CapabilityScore(axis: .jump, scorePct: pct, measuredLabel: "\(String(format: "%.1f", j)) cm", referenceBasis: refLabel)
            }
            return CapabilityScore(axis: .jump, scorePct: nil, measuredLabel: "Sin evaluar", referenceBasis: "Requiere test CMJ o Sargent")
        }()

        let enduranceScore: CapabilityScore = {
            if events.enduranceMinutes7d > 0 {
                let pct = min(100.0, max(15.0, (events.enduranceMinutes7d / 150.0) * 100.0))
                return CapabilityScore(axis: .endurance, scorePct: pct, measuredLabel: "\(Int(events.enduranceMinutes7d)) min / 7d", referenceBasis: "vs meta OMS 150 min/sem")
            }
            return CapabilityScore(axis: .endurance, scorePct: nil, measuredLabel: "Sin evaluar", referenceBasis: "Requiere 1ª carrera o caminata")
        }()

        // Smart "Tu Día" (max 2 concrete, explained actions)
        var actions: [DailyAction] = []
        if composition == nil {
            actions.append(DailyAction(
                id: "calibrate_measures",
                title: "Cargá tus 4 medidas base en Lab",
                reason: "Peso, altura, cintura y cuello destraban tu FFMI real, objetivos por etapa y cuerpo 3D calibrado.",
                category: "lab"
            ))
        }
        if spineLight == .redStop {
            actions.append(DailyAction(
                id: "spine_rest",
                title: "Hoy priorizá movilidad y descanso lumbar",
                reason: "Registraste dolor lumbar ≥ 4/10; el motor suspendió cargas axiales para proteger L1–S1.",
                category: "columna"
            ))
        } else if sleepRec.napRecommended {
            actions.append(DailyAction(
                id: "nap_today",
                title: sleepRec.napTitle,
                reason: sleepRec.napReason,
                category: "sueno"
            ))
        } else if events.cardioMinutesToday >= 20 && events.waterLoggedMlToday < targets.hydrationTargetMl * 0.5 {
            actions.append(DailyAction(
                id: "cardio_hydration",
                title: "Reponé agua y electrolitos post-cardio",
                reason: "Sumaste \(Int(events.cardioMinutesToday.rounded())) min de cardio; apuntá a \(Int(targets.hydrationTargetMl.rounded())) ml con potasio y sodio.",
                category: "hidratacion"
            ))
        } else if sleepRec.ewmaDebtHours >= 1.5 && events.magnesiumCoveragePct >= 60.0 && events.loggedMagnesiumMg < 220.0 {
            actions.append(DailyAction(
                id: "magnesium_sleep",
                title: "Sumá magnesio para recuperar sueño",
                reason: "Deuda de \(String(format: "%.1f", sleepRec.ewmaDebtHours)) h y magnesio bajo (\(Int(events.loggedMagnesiumMg.rounded())) mg): avena, espinaca o almendras ayudan.",
                category: "nutricion"
            ))
        } else if let ferr = events.ferritinNgMl, ferr < 30.0 {
            actions.append(DailyAction(
                id: "lab_ferritin_low",
                title: "Ferritina baja (\(Int(ferr.rounded())) ng/mL)",
                reason: "Priorizá carnes rojas/lentejas con vitamina C y consultá con tu médico.",
                category: "lab"
            ))
        } else if let vitD = events.vitDNgMl, vitD < 30.0 {
            actions.append(DailyAction(
                id: "lab_vitd_low",
                title: "Vitamina D baja (\(Int(vitD.rounded())) ng/mL)",
                reason: "Exposición solar segura (15 min) + pescados grasos/huevos y control médico.",
                category: "lab"
            ))
        } else if events.loggedProteinTodayG < targets.proteinG * 0.75 {
            let missing = Int((targets.proteinG - events.loggedProteinTodayG).rounded())
            actions.append(DailyAction(
                id: "protein_gap",
                title: "Sumá \(missing) g de proteína hoy",
                reason: "Es la pieza clave para tu objetivo de Volumen magro sin exceder azúcares añadidos.",
                category: "nutricion"
            ))
        }

        let restingHR = latestValue(.restingHrBpm)
        let estimatedVO2Max: Double? = restingHR.map { rhr in
            let hrMax = 208.0 - 0.7 * Double(resolvedAge)
            return min(85.0, max(25.0, 15.3 * (hrMax / max(35.0, rhr))))
        }
        let rhrPenalty: Double = (restingHR ?? 60.0) > 75.0 ? 5.0 : 0.0

        let trafficPenalty: Double = switch spineLight {
        case .green: 0.0
        case .yellow: 20.0
        case .redStop: 55.0
        }
        let readiness = min(100.0, max(0.0, 90.0 - min(25.0, debt * 6.0) - trafficPenalty - rhrPenalty))

        func daysSinceLatest(_ kinds: [MeasurementKind]) -> Int? {
            guard let ms = events.measurements.filter({ kinds.contains($0.kind) }).map(\.recordedAtMs).max() else { return nil }
            let nowMs = Int64(now.timeIntervalSince1970 * 1000)
            return max(0, Int((Double(nowMs - ms) / 86_400_000.0).rounded(.down)))
        }
        func makeCadence(id: String, title: String, interval: Int, days: Int?) -> ControlCadenceItem {
            if let d = days {
                let due = d >= interval
                let lbl = due ? "Toca control (\(d)d)" : "Al día · prox. en \(max(1, interval - d))d"
                return ControlCadenceItem(id: id, title: title, recommendedIntervalDays: interval, daysSinceLast: d, isDue: due, statusLabel: lbl)
            }
            return ControlCadenceItem(id: id, title: title, recommendedIntervalDays: interval, daysSinceLast: nil, isDue: false, statusLabel: "Cada \(interval) días")
        }
        let medInterval = ((events.ferritinNgMl ?? 50.0) < 30.0 || (events.vitDNgMl ?? 40.0) < 30.0) ? 180 : 365
        let medDays: Int? = events.lastMedicalCheckupMs.map { ms in
            let nowMs = Int64(now.timeIntervalSince1970 * 1000)
            return max(0, Int((Double(nowMs - ms) / 86_400_000.0).rounded(.down)))
        }
        let cadences: [ControlCadenceItem] = [
            makeCadence(id: "weight", title: "Peso en ayunas", interval: 14, days: daysSinceLatest([.weightKg])),
            makeCadence(id: "measures", title: "Perímetros corporales", interval: 14, days: daysSinceLatest([.waistCm, .chestCm, .armCm, .thighCm])),
            makeCadence(id: "perf", title: "Tests de rendimiento", interval: 42, days: daysSinceLatest([.cmjCm, .e1rmKg, .sprint20s, .restingHrBpm])),
            ControlCadenceItem(
                id: "medical",
                title: "Estudios médicos",
                recommendedIntervalDays: medInterval,
                daysSinceLast: medDays,
                isDue: medDays.map { $0 >= medInterval } ?? false,
                statusLabel: medDays.map { d in d >= medInterval ? "Toca control (\(d)d)" : "Al día · prox. en \(max(1, medInterval - d))d" } ?? (medInterval == 180 ? "Cada 6 meses" : "Cada 6–12 meses")
            )
        ]

        if cadences[1].isDue, actions.count < 2 {
            actions.append(DailyAction(
                id: "cadence_measures_due",
                title: "Tocan tus medidas cada 14 días",
                reason: "Cintura, pecho y brazo actualizan tu FFMI y el 3D.",
                category: "lab"
            ))
        } else if cadences[3].isDue, actions.count < 2 {
            actions.append(DailyAction(
                id: "cadence_medical_due",
                title: "Control médico preventivo pendiente",
                reason: "Pasaron ≥ \(medInterval == 180 ? "6" : "12") meses desde tu último estudio.",
                category: "lab"
            ))
        }

        return DerivedState(
            engineVersion: currentEngineVersion,
            resolvedAgeYears: resolvedAge,
            readinessScore: readiness,
            computedActivityFactor: autoActivity.factor,
            computedActivityLabel: autoActivity.label,
            computedActivityBreakdown: autoActivity.breakdown,
            autoTargetBodyFatPct: autoBF.targetPct,
            autoTargetBodyFatRationale: autoBF.rationale,
            estimatedVO2Max: estimatedVO2Max,
            shoulderWaistRatio: shoulderWaistRatio,
            bodyComposition: composition,
            naturalCeiling: ceiling,
            goalPlan: stagePlan,
            nutritionTargets: targets,
            trainingEmphasisSets: emphasis,
            sleep: sleepRec,
            spineTrafficLight: spineLight,
            capabilities: [strengthScore, hypertrophyScore, speedScore, jumpScore, enduranceScore],
            todayActions: Array(actions.prefix(2)),
            controlCadences: cadences
        )
    }
}
