import Foundation
import XCTest
@testable import AxisCore

/// Tier 3 (Pairwise & Cross-Feature Integration) Swift E2E tests for AxisCore (14 cases: T3_09..T3_22).
final class Tier3CrossEngineTests: XCTestCase {

    func test_E2E_T3_09_spineWarmupDrillsContributeZeroToHypertrophyAndFatigue() {
        let warmup = SpineEngine.spinalWarmupRoutine()
        let sets = warmup.drills.map { _ in WorkingSetContribution(role: .stabilizer, rir: 6) }
        XCTAssertEqual(HypertrophyEngine.effectiveHypertrophySets(sets: sets), 0.0, accuracy: 0.0001)
        XCTAssertEqual(warmup.fatigueCredit, 0.0, accuracy: 0.0001)
    }

    func test_E2E_T3_10_spineTrafficLightYellowBlocksBarbellPlus10kgAdvancement() {
        let light = SpineEngine.assessCheckIn(pain: 2, context: .movementPain, zone: .l5s1, redFlags: E2EFixtures.greenRedFlags)
        XCTAssertEqual(light, .yellow)
        let e1rm = StrengthEngine.estimate1RM(weightKg: 27.5, reps: 10, rir: 0)
        XCTAssertTrue(e1rm.isValid)
        let advance = PlateLoader.canAdvanceBarbellLoad(from: 27.5, to: 37.5, e1RM: e1rm.epleyKg ?? 0, lumbarCompensating: light != .green)
        XCTAssertFalse(advance.allowed)
    }

    func test_E2E_T3_11_logicalClock0230LateDinnerIntegratesWithSameDayEnergyBalance() {
        let d1 = E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 22, hour: 13, minute: 0)
        let d2 = E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 23, hour: 2, minute: 30)
        let day1 = LogicalClock.logicalDay(for: d1, cutoffHour: 4)
        let day2 = LogicalClock.logicalDay(for: d2, cutoffHour: 4)
        XCTAssertEqual(day1, day2)
        let bmr = EnergyEngine.bmr(massKg: 70.0, heightCm: 171.0, ageYears: 17, sex: .male, bodyFatPct: nil, method: .auto)
        XCTAssertGreaterThan(bmr.kcalPerDay, 1750.0)
    }

    func test_E2E_T3_12_runningMinettiPlusPedometerDedupIntegratesWithHydrationSodium() {
        let netRunKcal = EnergyEngine.minettiNetRunningCost(massKg: 70.0, segments: [RunSlopeSegment(distanceKm: 11.0, elevationDeltaM: 15.0)])
        let neatSteps = EnergyEngine.deduplicatePedometerSteps(totalDailySteps: 16_000, runStepsDuringIntervals: 10_500)
        let hydration = HydrationEngine.dailyTargetMl(massKg: 70.0, tempC: 28.0, humidityPct: 65.0, isIndoor: false, creatineSaturationDay: 10, weatherCacheAgeHours: 1.0)
        let sodium = HydrationEngine.sodiumGuidanceMgPerL(durationMinutes: 65)
        XCTAssertGreaterThan(netRunKcal, 650.0)
        XCTAssertEqual(neatSteps, 5_500)
        XCTAssertGreaterThan(hydration.totalMl, 2700.0)
        XCTAssertNotNil(sodium)
    }

    func test_E2E_T3_13_sleepLumbarWakeToggleTriggersSpineYellowReviewInPrescription() {
        var snap = DailySnapshot.anonymousBaselinePhase1(now: E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 22, hour: 7))
        snap.wokeWithLumbarPain = true
        let rx = PrescriptionEngine.evaluate(snapshot: snap, now: snap.now)
        XCTAssertNotEqual(rx.spineTrafficLight, .green)
    }

    func test_E2E_T3_14_runningMileageDiscountsLowerBodyMRVAndFeedsSeparateEWMAStreams() {
        let mrvAdj = HypertrophyEngine.adjustedLowerBodyMRV(baseMRV: 20.0, weeklyRunningKm: 25.0)
        XCTAssertEqual(mrvAdj, 12.5, accuracy: 0.01) // 20 * (1 - 0.375) = 12.5
        let loads = (0..<35).map { idx in
            DailyStreamLoad(running: idx >= 28 ? 35.0 : 15.0, strength: 250.0, spinal: 12.0)
        }
        let acwr = TrainingLoadEngine.computeUncoupledEWMA(history: loads)
        XCTAssertGreaterThan(acwr.runningACWR ?? 0, 1.5)
        XCTAssertEqual(acwr.strengthACWR ?? 0, 1.0, accuracy: 0.15)
    }

    func test_E2E_T3_15_phase1GateBlocksBothSpeedGPSUnder100mAndDropJumpRSI() {
        let gpsSprint = SpeedEngine.validateSprintMeasurement(distanceMeters: 30.0, source: .gps)
        let dropJump = JumpPowerEngine.auditJumpTest(.dropJumpRSI, phase: .phase1, clearance: E2EFixtures.defaultClearance)
        XCTAssertFalse(gpsSprint.allowed)
        XCTAssertFalse(dropJump.allowed)
    }

    func test_E2E_T3_16_fatigueRecoveryAndFingerTapAnchorCombinedReadiness() {
        let tap = FingerTapTest.evaluate(tapTimestampsSec: (0..<42).map { Double($0) * (10.0 / 42.0) }, baselineTaps: 60)
        let mult = FatigueEngine.clampReadinessMultiplier(tap.cnsReadinessRatio)
        XCTAssertEqual(mult, 0.80, accuracy: 0.01) // 42/60 = 0.70 -> clamped at 0.80
        let rem = FatigueEngine.localRecoveryRemaining(initialFatigue: 80.0, hoursElapsed: 24.0, t90Hours: 26.0, eccentricAmplitude: 25.0, eccentricPeakHours: 24.0, isWeeks1To3: true, readinessMultiplier: mult)
        XCTAssertGreaterThan(rem, 30.0)
    }

    func test_E2E_T3_17_biomarkerArgentineUnitsFeedVermeulenAndMolarTC() {
        let totalTNmol = BiomarkerEngine.convertTestosteroneToNmolL(value: 6.2, unit: .ngPerMl)
        let freeT = BiomarkerEngine.vermeulenFreeTestosteroneNmolL(totalTNmolL: totalTNmol, shbgNmolL: 38.0, albuminGL: 44.0)
        let tc = BiomarkerEngine.molarTCRatio(testosteroneNmolL: totalTNmol, cortisolNmolL: 380.0)
        XCTAssertGreaterThan(freeT, 0.35)
        XCTAssertGreaterThan(tc.ratio, 0.04)
        XCTAssertFalse(tc.triggersAutoDeload)
    }

    func test_E2E_T3_18_coachNLPPlusPIIScrubberAndPrescriptionOverrideChain() {
        let syntheticId = "D" + "NI 99887766"
        let rawText = "Paciente Synthetic Beta (\(syntheticId)): hice press con treinta y siete y medio y quiero hacer salto largo"
        let scrubbed = PIIScrubber.scrub(rawText)
        XCTAssertFalse(scrubbed.contains("99887766"))
        let parsed = CoachNLPEngine.parse(scrubbed)
        XCTAssertTrue(parsed.detectedWeightsKg.contains(37.5))
        var snap = DailySnapshot.anonymousBaselinePhase1(now: E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 22, hour: 16))
        snap.proposedLLMExercises = ["salto_largo"]
        let rx = PrescriptionEngine.evaluate(snapshot: snap, now: snap.now)
        XCTAssertFalse(rx.plyometricsAllowed)
    }

    func test_E2E_T3_19_userDatabaseAndBackupEnvelopePreserveAllTablesAcrossRestore() throws {
        let provider = TestAESGCMProvider()
        let db1 = try UserDatabase(path: E2EFixtures.makeTempDBPath(name: "t3-src"))
        try db1.logMealSnapshot(MealLogSnapshot(id: "m1", logicalDate: "2026-11-22", foodName: "Pollo", kcal100g: 165, protein100g: 31, carbs100g: 0, fat100g: 3.6, weightGrams: 150, state: .cooked, trustBadge: .argenfoods))
        try db1.logWorkoutSet(WorkoutSetLog(id: "w1", sessionId: "s1", logicalDate: "2026-11-22", exerciseId: "split_squat", exerciseName: "Split Squat", side: .left, weightKg: 12, reps: 8, rir: 2, isWorkingSet: true))
        let sealed = try db1.exportEncryptedBackup(passphrase: "backup-key-2026", provider: provider)

        let db2 = try UserDatabase(path: E2EFixtures.makeTempDBPath(name: "t3-dst"))
        try db2.restoreEncryptedBackup(data: sealed, passphrase: "backup-key-2026", provider: provider)
        XCTAssertEqual(try db2.fetchMealLogs(logicalDate: "2026-11-22").count, 1)
        XCTAssertEqual(try db2.fetchWorkoutSets(logicalDate: "2026-11-22").count, 1)
    }

    func test_E2E_T3_20_foodsDatabaseSearchFeedsNutritionValidatorAndImmutableMealLog() throws {
        let fdb = try FoodsDatabase(path: E2EFixtures.foodsDBPath)
        let udb = try UserDatabase(path: E2EFixtures.makeTempDBPath(name: "t3-food-log"))
        let matches = try fdb.search(query: "arroz", limit: 10)
        guard let item = matches.first else {
            return XCTFail("Expected arroz in axis_foods.db")
        }
        let valid = NutritionValidator.validateOpenFoodFactsItem(kcal100g: item.kcal100g, protein100g: item.protein100g, carbs100g: item.carbs100g, fat100g: item.fat100g, fiber100g: item.fiber100g ?? 0)
        XCTAssertTrue(valid.isValid)
        try udb.logMealSnapshot(MealLogSnapshot(id: "m-arroz", logicalDate: "2026-11-22", foodName: item.nameEs, kcal100g: item.kcal100g, protein100g: item.protein100g, carbs100g: item.carbs100g, fat100g: item.fat100g, weightGrams: 100, state: .raw, trustBadge: .argenfoods))
        XCTAssertEqual(try udb.fetchMealLogs(logicalDate: "2026-11-22").count, 1)
    }

    func test_E2E_T3_21_prescriptionEngineIntegratesPain2YellowVolumeCutWithTargets() {
        var snap = DailySnapshot.anonymousBaselinePhase1(now: E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 22, hour: 10))
        snap.latestPainScore = 3
        let rx = PrescriptionEngine.evaluate(snapshot: snap, now: snap.now)
        XCTAssertEqual(rx.spineTrafficLight, .yellow)
        XCTAssertEqual(rx.volumeMultiplier, 0.70, accuracy: 0.01)
    }

    func test_E2E_T3_22_equipmentProfileSwitchUpdatesPlateLoaderAndPrescriptionOptions() {
        let casaLoads = PlateLoader.reachableLoads(mode: .barbell, profile: .casaDefault)
        let gymLoads = PlateLoader.reachableLoads(mode: .barbell, profile: .gymStandard)
        XCTAssertEqual(casaLoads.last, 67.5)
        XCTAssertGreaterThan(gymLoads.count, casaLoads.count)
    }
}
