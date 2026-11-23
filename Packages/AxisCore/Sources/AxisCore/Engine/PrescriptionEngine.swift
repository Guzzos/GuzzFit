import Foundation

/// Single Deterministic Cross-Module Orchestrator consumed uniformly by Home,
/// Train, Run, AthleticsLab, Nutrition, and Coach. Deterministic spinal and medical
/// gates override any external LLM suggestion.
public enum PrescriptionEngine: Sendable {
    public static func evaluate(
        snapshot: DailySnapshot,
        now: Date
    ) -> DailyPrescription {
        let logicalDate = LogicalClock.logicalDay(for: now)

        var trafficLight = SpineEngine.assessCheckIn(
            pain: snapshot.latestPainScore,
            context: snapshot.painContext,
            zone: snapshot.lumbarZone,
            redFlags: snapshot.latestRedFlags
        )

        var clinicalFlags: [String] = []
        if snapshot.latestRedFlags.hasAnyRedFlag {
            clinicalFlags.append("Bandera roja radicular activa: STOP obligatorio.")
        }

        if snapshot.wokeWithLumbarPain {
            clinicalFlags.append("Despertar nocturno/matinal con dolor lumbar reportado.")
            if trafficLight == .green {
                trafficLight = .yellow
            }
        }

        if let delayedPain = snapshot.delayed24hPainScore {
            let delayed = SpineEngine.evaluateDelayed24hCheckIn(
                pain24h: delayedPain,
                redFlags: snapshot.latestRedFlags
            )
            if delayed.flareDetected {
                clinicalFlags.append(delayed.message)
                if delayed.trafficLight == .redStop {
                    trafficLight = .redStop
                } else if trafficLight == .green && delayed.trafficLight == .yellow {
                    trafficLight = .yellow
                }
            }
        }

        let volumeMultiplier: Double
        switch trafficLight {
        case .green: volumeMultiplier = 1.0
        case .yellow: volumeMultiplier = 0.70
        case .redStop: volumeMultiplier = 0.0
        }

        let plyometricsAllowed = (snapshot.phase >= .phase3)
            && snapshot.clearance.plyometricsCleared
            && (trafficLight == .green)
        let sprintsAllowed = (snapshot.phase >= .phase3)
            && snapshot.clearance.sprintsCleared
            && (trafficLight == .green)

        let baselineRiskyIDs: [ExerciseID] = [
            "arranque_colgado",
            "cargadas_colgado",
            "salto_largo",
            "drop_jump",
            "saltos_coordinativos",
        ]
        let allToAudit = Array(Set(snapshot.proposedLLMExercises + baselineRiskyIDs)).sorted()

        var blockedIDs: Set<ExerciseID> = []
        var substitutions: [ExerciseID: ExerciseID] = [:]

        for exID in allToAudit {
            let audit = SpineEngine.auditExercise(
                exID,
                phase: snapshot.phase,
                clearance: snapshot.clearance,
                trafficLight: trafficLight,
                hasBearings: snapshot.equipmentProfile.hasBearings,
                hasRack: snapshot.equipmentProfile.hasRack
            )
            switch audit {
            case .allowed:
                break
            case .blocked:
                blockedIDs.insert(exID)
            case .substitute(let safeId, _):
                substitutions[exID] = safeId
            }
        }

        let bmr = EnergyEngine.bmr(
            massKg: snapshot.massKg,
            heightCm: snapshot.heightCm,
            ageYears: snapshot.ageYears,
            sex: snapshot.sex,
            bodyFatPct: nil,
            method: .auto
        )
        let calorieTarget = EnergyEngine.plannedTargetWithTEF(
            bmrKcal: bmr.kcalPerDay,
            activityFactor: snapshot.activityFactor,
            plannedTefRatio: 0.11
        )

        let proteinTargetG = max(110.0, snapshot.massKg * 2.0)
        let fatTargetG = max(45.0, snapshot.massKg * 0.9)
        let remainingKcal = max(200.0, calorieTarget - (proteinTargetG * 4.0 + fatTargetG * 9.0))
        let carbsTargetG = remainingKcal / 4.0

        let hydration = HydrationEngine.dailyTargetMl(
            massKg: snapshot.massKg,
            tempC: snapshot.tempC,
            humidityPct: snapshot.humidityPct,
            isIndoor: snapshot.isIndoor,
            creatineSaturationDay: snapshot.creatineSaturationDay,
            weatherCacheAgeHours: snapshot.weatherCacheAgeHours
        )
        let sodium = HydrationEngine.sodiumGuidanceMgPerL(
            durationMinutes: snapshot.expectedRunDurationMinutes
        )

        let biomarkerStatus = BiomarkerEngine.coverageStatus(
            completedAreas: snapshot.completedBiomarkerAreas,
            fatigueWeeks: snapshot.fatigueWeeks
        )
        if biomarkerStatus.suggestsMedicalWorkup {
            clinicalFlags.append("Fatiga persistente con cobertura bioquímica \(biomarkerStatus.completed)/\(biomarkerStatus.total): sugerir valoración médica.")
        }

        let sleepPenalty = min(25.0, max(0.0, snapshot.sleepDebtHours * 6.0))
        let cnsFactor = FatigueEngine.clampReadinessMultiplier(snapshot.cnsReadinessRatio)
        let trafficPenalty: Double
        switch trafficLight {
        case .green: trafficPenalty = 0.0
        case .yellow: trafficPenalty = 20.0
        case .redStop: trafficPenalty = 55.0
        }
        let readinessScore = min(100.0, max(0.0, (90.0 * cnsFactor) - sleepPenalty - trafficPenalty))

        let consistencyPct = snapshot.weeklyPlannedSessions > 0
            ? min(100.0, (Double(snapshot.weeklyCompletedSessions) / Double(snapshot.weeklyPlannedSessions)) * 100.0)
            : 100.0

        return DailyPrescription(
            logicalDate: logicalDate,
            spineTrafficLight: trafficLight,
            blockedExerciseIDs: blockedIDs,
            safeSubstitutions: substitutions,
            volumeMultiplier: volumeMultiplier,
            plyometricsAllowed: plyometricsAllowed,
            sprintsAllowed: sprintsAllowed,
            readinessScore: readinessScore,
            calorieTarget: calorieTarget,
            proteinTargetG: proteinTargetG,
            carbsTargetG: carbsTargetG,
            fatTargetG: fatTargetG,
            hydrationTargetMl: hydration.totalMl,
            sodiumGuidanceMgPerL: sodium,
            weeklyConsistencyTargetPct: 80.0,
            weeklyConsistencyPct: consistencyPct,
            clinicalFlags: clinicalFlags
        )
    }
}
