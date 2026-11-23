import Foundation
import XCTest
@testable import AxisCore

final class SpineClinicalRegressionTests: XCTestCase {
    private let clear = SpineClearance(plyometricsCleared: false, sprintsCleared: false, medicalFollowUpCleared: false)
    private let clearedAll = SpineClearance(plyometricsCleared: true, sprintsCleared: true, medicalFollowUpCleared: true)
    private let noFlags = RedFlagChecklist()

    func testTrafficLightPainBoundariesAndAllFiveRedFlags() {
        XCTAssertEqual(SpineEngine.assessCheckIn(pain: 0, context: .morningStiffness, zone: .l5s1, redFlags: noFlags), .green)
        XCTAssertEqual(SpineEngine.assessCheckIn(pain: 1, context: .movementPain, zone: .l2, redFlags: noFlags), .green)
        XCTAssertEqual(SpineEngine.assessCheckIn(pain: 2, context: .movementPain, zone: .l5s1, redFlags: noFlags), .yellow)
        XCTAssertEqual(SpineEngine.assessCheckIn(pain: 3, context: .morningStiffness, zone: .l3s1, redFlags: noFlags), .yellow)
        XCTAssertEqual(SpineEngine.assessCheckIn(pain: 4, context: .movementPain, zone: .l5s1, redFlags: noFlags), .redStop)
        XCTAssertEqual(SpineEngine.assessCheckIn(pain: 9, context: .restingPain, zone: .l1l2, redFlags: noFlags), .redStop)

        let flags = [
            RedFlagChecklist(radiatingLegPain: true),
            RedFlagChecklist(paresthesia: true),
            RedFlagChecklist(motorWeakness: true),
            RedFlagChecklist(nocturnalPain: true),
            RedFlagChecklist(morningStiffnessOver30Min: true),
        ]
        for rf in flags {
            XCTAssertEqual(SpineEngine.assessCheckIn(pain: 0, context: .morningStiffness, zone: .general, redFlags: rf), .redStop)
        }
    }

    func testDelayed24hCheckInThresholds() {
        let ok = SpineEngine.evaluateDelayed24hCheckIn(pain24h: 1, redFlags: noFlags)
        XCTAssertFalse(ok.flareDetected)
        XCTAssertEqual(ok.trafficLight, .green)
        XCTAssertEqual(ok.nextSessionVolumeMultiplier, 1.0, accuracy: 0.001)

        let yellow = SpineEngine.evaluateDelayed24hCheckIn(pain24h: 2, redFlags: noFlags)
        XCTAssertTrue(yellow.flareDetected)
        XCTAssertEqual(yellow.trafficLight, .yellow)
        XCTAssertEqual(yellow.nextSessionVolumeMultiplier, 0.70, accuracy: 0.001)

        let red = SpineEngine.evaluateDelayed24hCheckIn(pain24h: 4, redFlags: noFlags)
        XCTAssertTrue(red.flareDetected)
        XCTAssertEqual(red.trafficLight, .redStop)
        XCTAssertEqual(red.nextSessionVolumeMultiplier, 0.0, accuracy: 0.001)
    }

    func testPhase1AuditsAllRiskyEtapa1AndPPLExercises() {
        let mustSubstitute: [(String, String)] = [
            ("pistol_squat", "split_squat"),
            ("elevaciones_piernas", "dead_bug"),
            ("lumbar_cama", "bird_dog_glute_bridge"),
            ("remo_1_mano_libre", "remo_1_mano_apoyado_banco"),
            ("press_militar_parado", "press_sentado_respaldo"),
            ("calambres", "mcgill_curl_up"),
            ("oblicuos_laterales", "pallof_press_side_plank"),
            ("abs_con_disco", "dead_bug"),
            ("remo_pendlay", "remo_1_mano_apoyado_banco"),
            ("sentadilla_libre_barra", "bulgarian_split_squat"),
            ("lagartijas_con_aplauso", "flexiones_press_piso"),
            ("triceps_tras_nuca_mancuerna", "extensiones_triceps_barra"),
        ]

        for (id, expectedSafe) in mustSubstitute {
            let audit = SpineEngine.auditExercise(id, phase: .phase1, clearance: clear, trafficLight: .green)
            guard case .substitute(let safeId, _) = audit else {
                return XCTFail("Expected .substitute for \(id), got \(audit)")
            }
            XCTAssertEqual(safeId, expectedSafe)
        }

        for blockedId in ["arranque_colgado", "cargadas_colgado", "salto_largo", "drop_jump", "saltos_coordinativos", "sprint_vmax"] {
            let audit = SpineEngine.auditExercise(blockedId, phase: .phase1, clearance: clear, trafficLight: .green)
            guard case .blocked = audit else {
                return XCTFail("Expected .blocked for \(blockedId), got \(audit)")
            }
        }

        // Safe exercises allowed in Phase 1 green, blocked in redStop
        for safeId in ["split_squat", "dead_bug", "remo_1_mano_apoyado_banco", "press_inclinado_suelo", "elevaciones_laterales", "peso_muerto_rumano"] {
            XCTAssertEqual(SpineEngine.auditExercise(safeId, phase: .phase1, clearance: clear, trafficLight: .green), .allowed)
            if case .blocked = SpineEngine.auditExercise(safeId, phase: .phase2, clearance: clearedAll, trafficLight: .redStop) {
                // ok
            } else {
                XCTFail("Expected .redStop to block \(safeId)")
            }
        }
    }

    func testPhaseTransitionsAndRPECaps() {
        XCTAssertFalse(SpineEngine.canTransitionPhase(
            from: .phase1, to: .phase3,
            consecutivePainFreeWeeks: 12, unilateralSymmetryPct: 98, stableCadence: true, clearance: clearedAll
        ))
        XCTAssertFalse(SpineEngine.canTransitionPhase(
            from: .phase1, to: .phase2,
            consecutivePainFreeWeeks: 4, unilateralSymmetryPct: 95, stableCadence: true, clearance: clear, delayedFlaresCount: 1
        ))
        XCTAssertTrue(SpineEngine.canTransitionPhase(
            from: .phase1, to: .phase2,
            consecutivePainFreeWeeks: 4, unilateralSymmetryPct: 91, stableCadence: true, clearance: clear, delayedFlaresCount: 0
        ))
        XCTAssertFalse(SpineEngine.canTransitionPhase(
            from: .phase2, to: .phase3,
            consecutivePainFreeWeeks: 5, unilateralSymmetryPct: 95, stableCadence: true,
            clearance: SpineClearance(plyometricsCleared: true, sprintsCleared: false, medicalFollowUpCleared: false)
        ))
        XCTAssertTrue(SpineEngine.canTransitionPhase(
            from: .phase3, to: .phase4,
            consecutivePainFreeWeeks: 4, unilateralSymmetryPct: 94, stableCadence: true, clearance: clearedAll
        ))
        XCTAssertLessThanOrEqual(SpineEngine.rpeCap(for: "peso_muerto_rumano", phase: .phase1), 7.5)
    }

    func testWarmupZeroCreditAndObliquityGuidance() {
        let warmup = SpineEngine.spinalWarmupRoutine()
        XCTAssertEqual(warmup.drills.count, 4)
        XCTAssertEqual(warmup.totalDurationSeconds, 240)
        XCTAssertEqual(warmup.hypertrophySetCredit, 0.0, accuracy: 0.0001)
        XCTAssertEqual(warmup.fatigueCredit, 0.0, accuracy: 0.0001)

        let obl = SpineEngine.pelvicObliquityGuidance(leftDeltaMm: 8.0, heelLiftWorn: true)
        XCTAssertFalse(obl.autoCorrectiveAsymmetryPrescribed)
        XCTAssertEqual(obl.heelLiftWorn, true)
    }

    func testPhase2PlyoSprintAndRackAndUncataloguedGates() {
        let phase2Cleared = SpineClearance(plyometricsCleared: true, sprintsCleared: true, medicalFollowUpCleared: false)

        // Phase 2 blocks plyometrics & sprints even when cleared, matching PrescriptionEngine & JumpPowerEngine
        for ex in ["drop_jump", "salto_largo", "saltos_coordinativos", "sprint_vmax"] {
            if case .blocked = SpineEngine.auditExercise(ex, phase: .phase2, clearance: phase2Cleared, trafficLight: .green) {
                // ok
            } else {
                XCTFail("Expected \(ex) to be blocked in Phase 2")
            }
            XCTAssertEqual(
                SpineEngine.auditExercise(ex, phase: .phase3, clearance: clearedAll, trafficLight: .green),
                .allowed
            )
        }

        // sentadilla_libre_barra requires squat rack in Phase 2+ as well as Phase 1
        if case .substitute(let safeId, _) = SpineEngine.auditExercise("sentadilla_libre_barra", phase: .phase2, clearance: clearedAll, trafficLight: .green, hasRack: false) {
            XCTAssertEqual(safeId, "bulgarian_split_squat")
        } else {
            XCTFail("Expected sentadilla_libre_barra without rack to substitute in Phase 2")
        }
        XCTAssertEqual(
            SpineEngine.auditExercise("sentadilla_libre_barra", phase: .phase2, clearance: clearedAll, trafficLight: .green, hasRack: true),
            .allowed
        )

        // Uncatalogued exercises must be blocked in Phase 1 even under green light
        if case .blocked = SpineEngine.auditExercise("good_morning_inventado", phase: .phase1, clearance: clear, trafficLight: .green) {
            // ok
        } else {
            XCTFail("Expected uncatalogued exercise to be blocked in Phase 1 green")
        }
    }
}
