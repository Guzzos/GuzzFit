import Foundation
import XCTest
@testable import AxisCore

/// Tier 4 (Real-World Multi-Step User Workload Scenarios) Swift E2E tests (8 scenarios: T4_09..T4_16).
final class Tier4WorkloadTests: XCTestCase {

    func test_E2E_T4_09_28DayColdStartReturnRampWithWeeklyPESlotsWorkload() {
        // 17yo, 70kg, 171cm returning with 2x/wk PE (Mon & Fri) + 3x strength + 3x easy run
        var history: [DailyStreamLoad] = []
        for day in 1...28 {
            let weekday = (day - 1) % 7 // 0=Mon, 4=Fri
            let peLoad = (weekday == 0 || weekday == 4) ? 120.0 : 0.0
            let runLoad = (weekday == 1 || weekday == 3 || weekday == 5) ? 15.0 * (1.0 + Double(day / 7) * 0.1) : 0.0
            let strengthLoad = (weekday == 0 || weekday == 2 || weekday == 4) ? 180.0 + peLoad : peLoad
            let spinalLoad = (weekday == 0 || weekday == 2 || weekday == 4) ? 10.0 : 4.0
            history.append(DailyStreamLoad(running: runLoad, strength: strengthLoad, spinal: spinalLoad))
            let ewma = TrainingLoadEngine.computeUncoupledEWMA(history: history)
            XCTAssertTrue(ewma.isCalibratingBaseline, "Day \(day) must remain in 28-day baseline calibration")
            XCTAssertNotEqual(ewma.strengthACWR ?? 0, 4.0, accuracy: 0.1)
        }
        let warmup = SpineEngine.spinalWarmupRoutine()
        XCTAssertEqual(warmup.fatigueCredit, 0.0, accuracy: 0.001)
    }

    func test_E2E_T4_10_acuteLumbarFlareAnd24hDelayedRedFlagStopWorkload() {
        // Day 1: Pain 0 -> Green training; Day 2 (24h delayed): Pain 3 + radiating leg pain -> Red STOP
        var snap1 = DailySnapshot.anonymousBaselinePhase1(now: E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 22, hour: 17))
        let rx1 = PrescriptionEngine.evaluate(snapshot: snap1, now: snap1.now)
        XCTAssertEqual(rx1.spineTrafficLight, .green)

        let delayed = SpineEngine.evaluateDelayed24hCheckIn(pain24h: 3, redFlags: E2EFixtures.greenRedFlags)
        XCTAssertTrue(delayed.flareDetected)

        snap1.latestPainScore = 3
        snap1.latestRedFlags = RedFlagChecklist(radiatingLegPain: true, paresthesia: false, motorWeakness: false, nocturnalPain: false, morningStiffnessOver30Min: false)
        let rx2 = PrescriptionEngine.evaluate(snapshot: snap1, now: E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 23, hour: 17))
        XCTAssertEqual(rx2.spineTrafficLight, .redStop)
        XCTAssertEqual(rx2.volumeMultiplier, 0.0, accuracy: 0.001)
        XCTAssertFalse(rx2.plyometricsAllowed)
        XCTAssertFalse(rx2.sprintsAllowed)
    }

    func test_E2E_T4_11_strengthSessionPlateLoaderAndSideStoreBackupDisasterDrill() throws {
        // Log warmup + 1-tap L/R unilateral strength + PlateLoader + export .axisbackup + wipe + restore 100%
        let provider = TestAESGCMProvider()
        let db1Path = E2EFixtures.makeTempDBPath(name: "disaster-1")
        let db1 = try UserDatabase(path: db1Path)

        let auditPistol = SpineEngine.auditExercise("pistol_squat", phase: .phase1, clearance: E2EFixtures.defaultClearance, trafficLight: .green)
        guard case .substitute(let safeId, _) = auditPistol else {
            return XCTFail("Expected safe substitution for Pistol Squat")
        }

        let loads = PlateLoader.reachableLoads(mode: .twoDumbbells, profile: .casaDefault)
        XCTAssertTrue(loads.contains(12.0))

        for side in [BodySide.left, BodySide.right] {
            try db1.logWorkoutSet(WorkoutSetLog(id: "set-\(side.rawValue)", sessionId: "sess-t4", logicalDate: "2026-11-22", exerciseId: safeId, exerciseName: "Split Squat Neutro", side: side, weightKg: 12.0, reps: 8, rir: 2, isWorkingSet: true))
        }
        let e1rm = StrengthEngine.estimate1RM(weightKg: 12.0, reps: 8, rir: 2)
        XCTAssertTrue(e1rm.isValid)

        let backupBlob = try db1.exportEncryptedBackup(passphrase: "sidestore-recovery-2026", provider: provider)

        // Simulate app deletion & clean reinstall into fresh UserDatabase
        let db2 = try UserDatabase(path: E2EFixtures.makeTempDBPath(name: "disaster-2"))
        try db2.restoreEncryptedBackup(data: backupBlob, passphrase: "sidestore-recovery-2026", provider: provider)
        let restoredSets = try db2.fetchWorkoutSets(logicalDate: "2026-11-22")
        XCTAssertEqual(restoredSets.count, 2)
    }

    func test_E2E_T4_12_outdoor10kmRunPedometerDedupHydrationSodiumAndSleepCycle() throws {
        let runDate = E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 22, hour: 18, minute: 30)
        let logical = LogicalClock.logicalDay(for: runDate, cutoffHour: 4)
        XCTAssertEqual(logical, "2026-11-22")

        let pts = (0..<12).map { idx in
            RunGPSPoint(timestampMs: Int64(1_700_000_000_000 + idx * 60_000), lat: -34.60 + Double(idx) * 0.0085, lon: -58.38, horizontalAccuracyM: 4.5, speedMps: 3.0, altitudeM: 20.0 + Double(idx))
        }
        let cleanPts = SpeedEngine.filterGPSPoints(pts)
        XCTAssertEqual(cleanPts.count, 12)
        let exported = SpeedEngine.trimExportRoute(cleanPts, trimMeters: 200.0)
        XCTAssertLessThan(exported.count, cleanPts.count)

        let netKcal = EnergyEngine.minettiNetRunningCost(massKg: 70.0, segments: [RunSlopeSegment(distanceKm: 10.0, elevationDeltaM: 12.0)])
        let neatSteps = EnergyEngine.deduplicatePedometerSteps(totalDailySteps: 15_000, runStepsDuringIntervals: 9_800)
        XCTAssertGreaterThan(netKcal, 590.0)
        XCTAssertEqual(neatSteps, 5_200)

        let (lat2, lon2) = HydrationEngine.truncateCoordinates(lat: -34.6037, lon: -58.3816)
        XCTAssertEqual(lat2, -34.60, accuracy: 0.001)
        XCTAssertEqual(lon2, -58.38, accuracy: 0.001)

        let na = HydrationEngine.sodiumGuidanceMgPerL(durationMinutes: 65)
        XCTAssertGreaterThanOrEqual(na ?? 0, 500.0)

        let deepLink = SleepEngine.parseDeepLink(URL(string: "axis://sleep/wake")!)
        XCTAssertEqual(deepLink, .wakeConfirm)
        let debt = SleepEngine.ewmaSleepDebtHours(nightsHours: [7.5, 7.0, nil, 8.0], targetHours: 8.0)
        XCTAssertLessThan(debt, 1.5)
    }

    func test_E2E_T4_13_biomarkerWorkup0Of6To2Of6ArgentineUnitsAndVermeulen() {
        let initial = BiomarkerEngine.coverageStatus(completedAreas: [])
        XCTAssertEqual(initial.completed, 0)
        XCTAssertFalse(initial.allowsReassurance)

        let gluMgDl = BiomarkerEngine.convertGlucoseToMgDl(value: 0.88, unit: .gramsPerLiter)
        let tNmol = BiomarkerEngine.convertTestosteroneToNmolL(value: 5.9, unit: .ngPerMl)
        let vitDNgMl = BiomarkerEngine.convertVitaminDToNgMl(value: 90.0, unit: .nmolPerL)
        XCTAssertEqual(gluMgDl, 88.0, accuracy: 0.1)
        XCTAssertGreaterThan(tNmol, 20.0)
        XCTAssertEqual(vitDNgMl, 36.05, accuracy: 0.2)

        let freeT = BiomarkerEngine.vermeulenFreeTestosterone(totalTNmolL: tNmol, shbgNmolL: 34.0, albuminGL: 44.0)
        XCTAssertFalse(freeT.usedDefaultAlbumin)
        XCTAssertGreaterThan(freeT.freeTNmolL, 0.35)

        let updated = BiomarkerEngine.coverageStatus(completedAreas: [.hematologyIron, .endocrineHormonal])
        XCTAssertEqual(updated.completed, 2)
        XCTAssertEqual(updated.total, 6)
    }

    func test_E2E_T4_14_coachRioplatenseVoiceParseScrubAndClinicalOverride() {
        let syntheticId = "D" + "NI 99887766"
        let voice = "Paciente Synthetic Gamma \(syntheticId): hice treinta y siete y medio en press, agregué dos cda aceite y mate a las 19"
        let scrubbed = PIIScrubber.scrub(voice)
        XCTAssertFalse(scrubbed.contains("99887766"))

        let parsed = CoachNLPEngine.parse(scrubbed)
        XCTAssertTrue(parsed.requiresUserConfirmation)
        XCTAssertTrue(parsed.detectedWeightsKg.contains(37.5))
        XCTAssertGreaterThanOrEqual(parsed.addedOilKcal, 175.0)

        var snap = DailySnapshot.anonymousBaselinePhase1(now: E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 22, hour: 20))
        snap.proposedLLMExercises = ["arranque_colgado", "salto_largo"]
        let rx = PrescriptionEngine.evaluate(snapshot: snap, now: snap.now)
        XCTAssertFalse(rx.plyometricsAllowed)
        XCTAssertTrue(rx.blockedExerciseIDs.contains("arranque_colgado"))
    }

    func test_E2E_T4_15_28DayAdaptiveTDEECycleWithCreatineHoldOutAndDBImmutability() throws {
        let fdb = try FoodsDatabase(path: E2EFixtures.foodsDBPath)
        let udb = try UserDatabase(path: E2EFixtures.makeTempDBPath(name: "t4-tdee"))
        let pollo = try fdb.search(query: "pollo", limit: 5).first
        XCTAssertNotNil(pollo)
        if let p = pollo {
            try udb.logMealSnapshot(MealLogSnapshot(id: "m-tdee-1", logicalDate: "2026-11-01", foodName: p.nameEs, kcal100g: p.kcal100g, protein100g: p.protein100g, carbs100g: p.carbs100g, fat100g: p.fat100g, weightGrams: 200, state: .raw, trustBadge: .argenfoods))
        }
        // Creatine hold-out active with +1.8 kg water jump -> TDEE must pause rather than slash calories
        let paused = EnergyEngine.adaptiveTDEE(
            dailyIntakesKcal: Array(repeating: 2650.0, count: 21),
            dailyFastedWeightsKg: (0..<21).map { 70.0 + Double($0) * 0.085 },
            holdOutActive: true,
            previousTDEE: 2650.0
        )
        XCTAssertTrue(paused.isHoldOutPaused)
        XCTAssertEqual(paused.recommendedTDEE ?? 0, 2650.0, accuracy: 1.0)
        XCTAssertEqual(try udb.fetchMealLogs(logicalDate: "2026-11-01").count, 1)
    }

    func test_E2E_T4_16_athletics240fpsProgressionPhase1LockedVsPhase4Cleared() {
        // Phase 1: DropJump & Samozino F-V locked; Sargent wall test allowed; GPS < 100 m banned
        XCTAssertFalse(JumpPowerEngine.auditJumpTest(.dropJumpRSI, phase: .phase1, clearance: E2EFixtures.defaultClearance).allowed)
        XCTAssertFalse(JumpPowerEngine.auditJumpTest(.samozinoFVProfile, phase: .phase1, clearance: E2EFixtures.defaultClearance).allowed)
        XCTAssertFalse(SpeedEngine.validateSprintMeasurement(distanceMeters: 40.0, source: .gps).allowed)

        let sargent = JumpPowerEngine.sargentHeight(touchCm: 268.0, standingReachCm: 223.0)
        XCTAssertEqual(sargent, 45.0, accuracy: 0.01)

        // Phase 4 + medical clearance: 240 fps CMJ, MySprint, DropJump, Samozino F-V unlocked
        XCTAssertTrue(JumpPowerEngine.auditJumpTest(.dropJumpRSI, phase: .phase4, clearance: E2EFixtures.clearedPhase4).allowed)
        XCTAssertTrue(JumpPowerEngine.auditJumpTest(.samozinoFVProfile, phase: .phase4, clearance: E2EFixtures.clearedPhase4).allowed)
        let cmj240 = JumpPowerEngine.compute240fpsJump(takeoffFrame: 50, landingFrame: 196, extendedLandingConfirmed: true)
        XCTAssertTrue(cmj240.isValid)
        let sprint240 = SpeedEngine.compute240fpsSprint(distanceMeters: 20.0, startFrame: 20, endFrame: 668)
        XCTAssertGreaterThan(sprint240.velocityMps, 7.0)
    }
}
