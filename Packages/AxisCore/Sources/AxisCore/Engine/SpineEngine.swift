import Foundation

/// 4-Vector Clinical Spine Engine governing L1–S1 safety gates, pain traffic lights,
/// 24h delayed flare check-ins, 5 radicular red flags, phase transitions, and warmup drills.
public enum SpineEngine: Sendable {
    public static func assessCheckIn(
        pain: Int,
        context: PainContext,
        zone: LumbarZone,
        redFlags: RedFlagChecklist
    ) -> SpineTrafficLight {
        if redFlags.hasAnyRedFlag || pain >= 4 {
            return .redStop
        }
        if pain >= 2 {
            return .yellow
        }
        return .green
    }

    public static func evaluateDelayed24hCheckIn(
        pain24h: Int,
        redFlags: RedFlagChecklist = RedFlagChecklist()
    ) -> Delayed24hCheckInResult {
        if redFlags.hasAnyRedFlag || pain24h >= 4 {
            return Delayed24hCheckInResult(
                flareDetected: true,
                trafficLight: .redStop,
                nextSessionVolumeMultiplier: 0.0,
                message: StringsESAR.delayedFlareRedMessage
            )
        }
        if pain24h >= 2 {
            return Delayed24hCheckInResult(
                flareDetected: true,
                trafficLight: .yellow,
                nextSessionVolumeMultiplier: 0.70,
                message: StringsESAR.delayedFlareYellowMessage
            )
        }
        return Delayed24hCheckInResult(
            flareDetected: false,
            trafficLight: .green,
            nextSessionVolumeMultiplier: 1.0,
            message: StringsESAR.delayedClearMessage
        )
    }

    public static func auditExercise(
        _ id: ExerciseID,
        phase: TrainingPhase,
        clearance: SpineClearance,
        trafficLight: SpineTrafficLight,
        hasBearings: Bool = false,
        hasRack: Bool = false
    ) -> ExerciseAuditResult {
        if trafficLight == .redStop {
            return .blocked(reason: StringsESAR.redStopMessage)
        }

        guard let spec = ExerciseCatalog.lookup(id) else {
            if trafficLight == .yellow || phase == .phase1 {
                return .blocked(reason: "Ejercicio no catalogado bloqueado hasta evaluación clínica de vectores espinales.")
            }
            return .allowed
        }

        if spec.isPlyometric && (phase < .phase3 || !clearance.plyometricsCleared || trafficLight != .green) {
            if let safeId = spec.safeSubstituteId {
                return .substitute(
                    safeId: safeId,
                    reason: "Pliometría bloqueada hasta Fase 3–4 con alta clínica (plyometricsCleared)."
                )
            }
            return .blocked(reason: "Pliometría bloqueada hasta Fase 3–4 con alta clínica explícita.")
        }

        if spec.isSprint && (phase < .phase3 || !clearance.sprintsCleared || trafficLight != .green) {
            if let safeId = spec.safeSubstituteId {
                return .substitute(
                    safeId: safeId,
                    reason: "Sprint bloqueado hasta Fase 3–4 con alta clínica explícita (sprintsCleared)."
                )
            }
            return .blocked(reason: "Sprint bloqueado hasta Fase 3–4 con alta clínica explícita.")
        }

        if spec.requiresBarbellBearings && !hasBearings {
            if let safeId = spec.safeSubstituteId {
                return .substitute(
                    safeId: safeId,
                    reason: "Requiere barra olímpica con rulemanes para recepción sin torque lumbar."
                )
            }
            return .blocked(reason: "Bloqueado: barra hogareña sin rulemanes + choque axial/extensión.")
        }

        if spec.requiresSquatRack && !hasRack {
            if let safeId = spec.safeSubstituteId {
                return .substitute(
                    safeId: safeId,
                    reason: "Requiere rack de sentadilla para descarga segura sin torque lumbar."
                )
            }
            return .blocked(reason: "Bloqueado: requiere rack de sentadilla.")
        }

        if trafficLight == .yellow &&
            (spec.vectors.extensionFacet >= 2 || spec.vectors.axial >= 2 || spec.isPlyometric || spec.isSprint) {
            if let safeId = spec.safeSubstituteId {
                return .substitute(
                    safeId: safeId,
                    reason: StringsESAR.yellowTrafficMessage
                )
            }
            return .blocked(reason: StringsESAR.yellowTrafficMessage)
        }

        if phase == .phase1 && spec.vectors.maxScore >= 2 {
            if let safeId = spec.safeSubstituteId {
                return .substitute(
                    safeId: safeId,
                    reason: "Vector espinal >= 2 en Fase 1: sustitución segura sugerida."
                )
            }
            return .blocked(reason: "Vector espinal >= 2 en Fase 1 sin sustituto directo.")
        }

        return .allowed
    }

    public static func canTransitionPhase(
        from: TrainingPhase,
        to: TrainingPhase,
        consecutivePainFreeWeeks: Int,
        unilateralSymmetryPct: Double,
        stableCadence: Bool,
        clearance: SpineClearance,
        delayedFlaresCount: Int = 0
    ) -> Bool {
        guard to.rawValue == from.rawValue + 1 else {
            return false
        }
        guard delayedFlaresCount == 0,
              consecutivePainFreeWeeks >= 4,
              unilateralSymmetryPct >= 90.0,
              stableCadence else {
            return false
        }

        switch (from, to) {
        case (.phase1, .phase2):
            return true
        case (.phase2, .phase3):
            return clearance.plyometricsCleared && clearance.sprintsCleared
        case (.phase3, .phase4):
            return clearance.plyometricsCleared
                && clearance.sprintsCleared
                && clearance.medicalFollowUpCleared
        default:
            return false
        }
    }

    public static func rpeCap(for id: ExerciseID, phase: TrainingPhase) -> Double {
        if let spec = ExerciseCatalog.lookup(id) {
            if phase == .phase1 {
                return spec.phase1RpeCap
            }
            return min(9.5, spec.phase1RpeCap + Double(phase.rawValue - 1) * 0.5)
        }
        return phase == .phase1 ? 7.5 : 9.0
    }

    public static func spinalWarmupRoutine() -> SpinalWarmupRoutine {
        let drills = [
            SpinalWarmupDrill(
                id: "aplastando_pared",
                name: StringsESAR.drillAplastando,
                durationSeconds: 60,
                coachingCue: "Costillas abajo, zona lumbar neutra apoyada, exhalación lenta."
            ),
            SpinalWarmupDrill(
                id: "levantando_cielo",
                name: StringsESAR.drillLevantando,
                durationSeconds: 60,
                coachingCue: "Elongación axial torácica sin hiperextender L3–S1."
            ),
            SpinalWarmupDrill(
                id: "gato_vaca",
                name: StringsESAR.drillGatoVaca,
                durationSeconds: 60,
                coachingCue: "Movilidad suave en rango medio; evitar extremos de flexión/extensión."
            ),
            SpinalWarmupDrill(
                id: "mcgill_big_3",
                name: StringsESAR.drillMcGillBig3,
                durationSeconds: 60,
                coachingCue: "Curl-up, Side Plank y Bird-Dog con bracing abdominal controlado."
            ),
        ]
        return SpinalWarmupRoutine(
            drills: drills,
            totalDurationSeconds: 240,
            hypertrophySetCredit: 0.0,
            fatigueCredit: 0.0
        )
    }

    public static func pelvicObliquityGuidance(
        leftDeltaMm: Double = 8.0,
        heelLiftWorn: Bool? = nil
    ) -> PelvicObliquityGuidance {
        PelvicObliquityGuidance(
            leftDeltaMm: leftDeltaMm,
            heelLiftWorn: heelLiftWorn,
            clinicalNote: StringsESAR.obliquityClinicalNote(leftDeltaMm: leftDeltaMm),
            autoCorrectiveAsymmetryPrescribed: false
        )
    }

    public static func vectors(for id: ExerciseID) -> SpineVectorScores {
        ExerciseCatalog.lookup(id)?.vectors
            ?? SpineVectorScores(axial: 1, extensionFacet: 1, psoasL2Traction: 0, flexionTorsion: 0)
    }
}
