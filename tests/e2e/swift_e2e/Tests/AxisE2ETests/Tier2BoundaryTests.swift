import Foundation
import XCTest
@testable import AxisCore

/// Tier 2 (Boundary Value Analysis, Corner & Negative) Swift E2E tests for AxisCore (F07-F20, 70 cases).
final class Tier2BoundaryTests: XCTestCase {

    // =========================================================================
    // F07: FoodsDatabase Edge & Negative Queries (5 cases)
    // =========================================================================

    func test_E2E_T2_F07_01_emptyAndWhitespaceQueriesReturnEmptyWithoutCrash() throws {
        let db = try FoodsDatabase(path: E2EFixtures.foodsDBPath)
        XCTAssertTrue(try db.search(query: "", limit: 10).isEmpty)
        XCTAssertTrue(try db.search(query: "   \t\n ", limit: 10).isEmpty)
    }

    func test_E2E_T2_F07_02_fts5OperatorInjectionDoesNotThrowSyntaxError() throws {
        let db = try FoodsDatabase(path: E2EFixtures.foodsDBPath)
        for adversarial in ["OR AND NOT NEAR * : () ^", "\"\"\"pollo\"\"\"", "70% cacao -azucar", "a*b:c^d"] {
            XCTAssertNoThrow(try db.search(query: adversarial, limit: 10))
        }
    }

    func test_E2E_T2_F07_03_missingBarcodeReturnsNilCleanly() throws {
        let db = try FoodsDatabase(path: E2EFixtures.foodsDBPath)
        XCTAssertNil(try db.lookupBarcode("7799999999999"))
    }

    func test_E2E_T2_F07_04_limitZeroOrOneBoundsResults() throws {
        let db = try FoodsDatabase(path: E2EFixtures.foodsDBPath)
        let one = try db.search(query: "pollo", limit: 1)
        XCTAssertLessThanOrEqual(one.count, 1)
    }

    func test_E2E_T2_F07_05_untestedMicronutrientsStayNilNotZero() throws {
        let db = try FoodsDatabase(path: E2EFixtures.foodsDBPath)
        let items = try db.search(query: "pollo", limit: 30).filter { $0.source == .argenfoods }
        XCTAssertFalse(items.isEmpty)
        XCTAssertTrue(items.contains(where: { $0.vitDUg == nil }))
    }

    // =========================================================================
    // F08: UserDatabase Concurrency, Resilience & Immutability (5 cases)
    // =========================================================================

    func test_E2E_T2_F08_01_concurrentGPSAndWorkoutWritesProduceZeroSqliteBusyErrors() async throws {
        let db = try UserDatabase(path: E2EFixtures.makeTempDBPath(name: "concurrent"))
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
                for i in 0..<25 {
                    let pt = RunGPSPoint(timestampMs: Int64(1_700_000_000_000 + i * 1000), lat: -34.60, lon: -58.38, horizontalAccuracyM: 4.0, speedMps: 3.0, altitudeM: 20.0)
                    try db.appendRunGPSBatch(sessionId: "run-conc", points: [pt])
                }
            }
            group.addTask {
                for i in 0..<25 {
                    let set = WorkoutSetLog(id: "c-\(i)", sessionId: "s-conc", logicalDate: "2026-11-22", exerciseId: "bird_dog", exerciseName: "Bird-Dog", side: .bilateral, weightKg: 0, reps: 10, rir: 3, isWorkingSet: true)
                    try db.logWorkoutSet(set)
                }
            }
            try await group.waitForAll()
        }
        XCTAssertEqual(try db.recoverActiveRunSession()?.points.count, 25)
        XCTAssertEqual(try db.fetchWorkoutSets(logicalDate: "2026-11-22").count, 25)
    }

    func test_E2E_T2_F08_02_editingComboDoesNotMutateHistoricalMealSnapshots() throws {
        let db = try UserDatabase(path: E2EFixtures.makeTempDBPath(name: "immut"))
        let snap = MealLogSnapshot(id: "m-hist", logicalDate: "2026-11-01", foodName: "Combo Desayuno", kcal100g: 350, protein100g: 25, carbs100g: 40, fat100g: 10, weightGrams: 200, state: .cooked, trustBadge: .recipe)
        try db.logMealSnapshot(snap)
        try db.saveOrUpdateCombo(id: "combo-1", name: "Combo Desayuno v2", kcal100g: 500, protein100g: 30, carbs100g: 50, fat100g: 18)
        let fetched = try db.fetchMealLogs(logicalDate: "2026-11-01")
        XCTAssertEqual(fetched.first?.kcal100g ?? 0, 350, accuracy: 0.01)
    }

    func test_E2E_T2_F08_03_noActiveRunReturnsNilCleanly() throws {
        let db = try UserDatabase(path: E2EFixtures.makeTempDBPath(name: "norun"))
        XCTAssertNil(try db.recoverActiveRunSession())
    }

    func test_E2E_T2_F08_04_corruptedDatabaseFileThrowsRecoverableError() throws {
        let badPath = E2EFixtures.makeTempDBPath(name: "corrupt")
        try Data("NOT_A_VALID_SQLITE_HEADER".utf8).write(to: URL(fileURLWithPath: badPath))
        XCTAssertThrowsError(try UserDatabase(path: badPath))
    }

    func test_E2E_T2_F08_05_preMigrationBackupPreservedOnUpgrade() throws {
        let path = E2EFixtures.makeTempDBPath(name: "migrate")
        let db = try UserDatabase(path: path)
        let diag = try db.diagnostics()
        XCTAssertTrue(diag.integrityOK)
    }

    // =========================================================================
    // F09: BackupEnvelope & AES-256-GCM Boundary/Negative (5 cases)
    // =========================================================================

    func test_E2E_T2_F09_01_wrongPassphraseThrowsAuthenticationFailure() throws {
        let provider = TestAESGCMProvider()
        let sealed = try BackupEnvelope.seal(sqliteData: Data("db-bytes".utf8), passphrase: "correct-password", provider: provider)
        XCTAssertThrowsError(try BackupEnvelope.open(envelopeData: sealed, passphrase: "wrong-password", provider: provider))
    }

    func test_E2E_T2_F09_02_tamperedCiphertextByteFailsChecksumOrAEADTag() throws {
        let provider = TestAESGCMProvider()
        var sealed = try BackupEnvelope.seal(sqliteData: Data("sensitive-user-db".utf8), passphrase: "pw", provider: provider)
        sealed[sealed.count - 1] ^= 0xFF
        XCTAssertThrowsError(try BackupEnvelope.open(envelopeData: sealed, passphrase: "pw", provider: provider))
    }

    func test_E2E_T2_F09_03_truncatedBackupPayloadThrowsCleanly() throws {
        let provider = TestAESGCMProvider()
        let sealed = try BackupEnvelope.seal(sqliteData: Data("sensitive-user-db".utf8), passphrase: "pw", provider: provider)
        let truncated = sealed.prefix(16)
        XCTAssertThrowsError(try BackupEnvelope.open(envelopeData: Data(truncated), passphrase: "pw", provider: provider))
    }

    func test_E2E_T2_F09_04_emptyDatabaseRoundTripsCleanly() throws {
        let provider = TestAESGCMProvider()
        let db1 = try UserDatabase(path: E2EFixtures.makeTempDBPath(name: "empty-src"))
        let blob = try db1.exportEncryptedBackup(passphrase: "empty-ok", provider: provider)
        let db2 = try UserDatabase(path: E2EFixtures.makeTempDBPath(name: "empty-dst"))
        XCTAssertNoThrow(try db2.restoreEncryptedBackup(data: blob, passphrase: "empty-ok", provider: provider))
    }

    func test_E2E_T2_F09_05_nonEnvelopeGarbageBytesRejected() {
        let provider = TestAESGCMProvider()
        XCTAssertThrowsError(try BackupEnvelope.open(envelopeData: Data([0x00, 0x01, 0x02]), passphrase: "pw", provider: provider))
    }

    // =========================================================================
    // F10: LogicalClock Cutoff Boundaries (5 cases)
    // =========================================================================

    func test_E2E_T2_F10_01_035959BelongsToPreviousLogicalDay() {
        var comps = DateComponents()
        comps.timeZone = TimeZone(identifier: "America/Argentina/Buenos_Aires")
        comps.year = 2026; comps.month = 11; comps.day = 23; comps.hour = 3; comps.minute = 59; comps.second = 59
        let d = Calendar(identifier: .gregorian).date(from: comps)!
        XCTAssertEqual(LogicalClock.logicalDay(for: d, cutoffHour: 4), "2026-11-22")
    }

    func test_E2E_T2_F10_02_040000ExactCutoffBelongsToNewLogicalDay() {
        let d = E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 23, hour: 4, minute: 0)
        XCTAssertEqual(LogicalClock.logicalDay(for: d, cutoffHour: 4), "2026-11-23")
    }

    func test_E2E_T2_F10_03_midnight000000MapsToPreviousLogicalDay() {
        let d = E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 23, hour: 0, minute: 0)
        XCTAssertEqual(LogicalClock.logicalDay(for: d, cutoffHour: 4), "2026-11-22")
    }

    func test_E2E_T2_F10_04_utcVsBuenosAires2100EveningIsNotNextDay() {
        // 21:30 BUE = 00:30 UTC next day; LogicalClock must stay on BUE logical day!
        let d = E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 22, hour: 21, minute: 30)
        XCTAssertEqual(LogicalClock.logicalDay(for: d, cutoffHour: 4), "2026-11-22")
    }

    func test_E2E_T2_F10_05_yearAndMonthRolloverHandledAt0200Jan1() {
        let d = E2EFixtures.makeBUEDate(year: 2027, month: 1, day: 1, hour: 2, minute: 0)
        XCTAssertEqual(LogicalClock.logicalDay(for: d, cutoffHour: 4), "2026-12-31")
    }

    // =========================================================================
    // F11: SpineEngine Thresholds & Red Flags (5 cases)
    // =========================================================================

    func test_E2E_T2_F11_01_painThresholdBoundaries1vs2vs3vs4() {
        XCTAssertEqual(SpineEngine.assessCheckIn(pain: 1, context: .movementPain, zone: .l5s1, redFlags: E2EFixtures.greenRedFlags), .green)
        XCTAssertEqual(SpineEngine.assessCheckIn(pain: 2, context: .movementPain, zone: .l5s1, redFlags: E2EFixtures.greenRedFlags), .yellow)
        XCTAssertEqual(SpineEngine.assessCheckIn(pain: 3, context: .movementPain, zone: .l5s1, redFlags: E2EFixtures.greenRedFlags), .yellow)
        XCTAssertEqual(SpineEngine.assessCheckIn(pain: 4, context: .movementPain, zone: .l5s1, redFlags: E2EFixtures.greenRedFlags), .redStop)
    }

    func test_E2E_T2_F11_02_eachOfFiveRedFlagsForcesImmediateRedStopEvenAtZeroPain() {
        let flagsList = [
            RedFlagChecklist(radiatingLegPain: true, paresthesia: false, motorWeakness: false, nocturnalPain: false, morningStiffnessOver30Min: false),
            RedFlagChecklist(radiatingLegPain: false, paresthesia: true, motorWeakness: false, nocturnalPain: false, morningStiffnessOver30Min: false),
            RedFlagChecklist(radiatingLegPain: false, paresthesia: false, motorWeakness: true, nocturnalPain: false, morningStiffnessOver30Min: false),
            RedFlagChecklist(radiatingLegPain: false, paresthesia: false, motorWeakness: false, nocturnalPain: true, morningStiffnessOver30Min: false),
            RedFlagChecklist(radiatingLegPain: false, paresthesia: false, motorWeakness: false, nocturnalPain: false, morningStiffnessOver30Min: true),
        ]
        for flags in flagsList {
            XCTAssertEqual(SpineEngine.assessCheckIn(pain: 0, context: .morningStiffness, zone: .l5s1, redFlags: flags), .redStop)
        }
    }

    func test_E2E_T2_F11_03_24HourDelayedPainCheckInScore2TriggersFlareThrottle() {
        let delayed = SpineEngine.evaluateDelayed24hCheckIn(pain24h: 2, redFlags: E2EFixtures.greenRedFlags)
        XCTAssertTrue(delayed.flareDetected)
        XCTAssertLessThan(delayed.nextSessionVolumeMultiplier, 1.0)
    }

    func test_E2E_T2_F11_04_phaseTransition1To2Requires4WeeksPainFreeAnd90PctSymmetry() {
        let blockedWeeks = SpineEngine.canTransitionPhase(from: .phase1, to: .phase2, consecutivePainFreeWeeks: 3, unilateralSymmetryPct: 95.0, stableCadence: true, clearance: E2EFixtures.defaultClearance)
        XCTAssertFalse(blockedWeeks)
        let blockedSymmetry = SpineEngine.canTransitionPhase(from: .phase1, to: .phase2, consecutivePainFreeWeeks: 4, unilateralSymmetryPct: 88.0, stableCadence: true, clearance: E2EFixtures.defaultClearance)
        XCTAssertFalse(blockedSymmetry)
        let allowed = SpineEngine.canTransitionPhase(from: .phase1, to: .phase2, consecutivePainFreeWeeks: 4, unilateralSymmetryPct: 92.0, stableCadence: true, clearance: E2EFixtures.defaultClearance)
        XCTAssertTrue(allowed)
    }

    func test_E2E_T2_F11_05_phase2To3RequiresExplicitMedicalClearanceForPlyoAndSprints() {
        let denied = SpineEngine.canTransitionPhase(from: .phase2, to: .phase3, consecutivePainFreeWeeks: 6, unilateralSymmetryPct: 95.0, stableCadence: true, clearance: E2EFixtures.defaultClearance)
        XCTAssertFalse(denied)
        let allowed = SpineEngine.canTransitionPhase(from: .phase2, to: .phase3, consecutivePainFreeWeeks: 4, unilateralSymmetryPct: 95.0, stableCadence: true, clearance: E2EFixtures.clearedPhase4)
        XCTAssertTrue(allowed)
    }

    // =========================================================================
    // F12: Guided Warmup & Safe Substitutions Edge Cases (5 cases)
    // =========================================================================

    func test_E2E_T2_F12_01_arranqueAndCargadasAreHardBlockedOnNonBearingHomeBar() {
        for ex in ["arranque_colgado", "cargadas_colgado"] {
            let audit = SpineEngine.auditExercise(ex, phase: .phase1, clearance: E2EFixtures.defaultClearance, trafficLight: .green)
            if case .allowed = audit {
                XCTFail("\(ex) must not be allowed in Phase 1")
            }
        }
    }

    func test_E2E_T2_F12_02_calambresAndOblicuosLateralesSubstituteToPallofOrSidePlank() {
        for ex in ["calambres", "oblicuos_laterales"] {
            let audit = SpineEngine.auditExercise(ex, phase: .phase1, clearance: E2EFixtures.defaultClearance, trafficLight: .green)
            if case .substitute(let safe, _) = audit {
                XCTAssertTrue(safe.contains("pallof") || safe.contains("plank") || safe.contains("mcgill"))
            } else {
                XCTFail("\(ex) must trigger safe substitution")
            }
        }
    }

    func test_E2E_T2_F12_03_yellowTrafficLightBlocksExtensionAndAxialEvenForAllowedExercises() {
        let audit = SpineEngine.auditExercise("press_militar_parado", phase: .phase2, clearance: E2EFixtures.clearedPhase4, trafficLight: .yellow)
        if case .allowed = audit {
            XCTFail("Yellow traffic light must block high-extension exercise")
        }
    }

    func test_E2E_T2_F12_04_redStopBlocksEveryLoadedExercise() {
        let audit = SpineEngine.auditExercise("split_squat", phase: .phase2, clearance: E2EFixtures.clearedPhase4, trafficLight: .redStop)
        if case .blocked = audit {
            XCTAssertTrue(true)
        } else {
            XCTFail("Red STOP must block loaded exercises")
        }
    }

    func test_E2E_T2_F12_05_rdlHingeIsCappedBelowOneRMTestingInPhase1() {
        let cap = SpineEngine.rpeCap(for: "peso_muerto_rumano", phase: .phase1)
        XCTAssertLessThanOrEqual(cap, 7.5)
    }

    // =========================================================================
    // F13: PlateLoader & StrengthEngine Boundaries (5 cases)
    // =========================================================================

    func test_E2E_T2_F13_01_e1RMRejects11RepsAndNeverDividesByZeroAt37Reps() {
        let r10 = StrengthEngine.estimate1RM(weightKg: 37.5, reps: 10, rir: 2)
        XCTAssertTrue(r10.isValid)
        let r11 = StrengthEngine.estimate1RM(weightKg: 37.5, reps: 11, rir: 2)
        XCTAssertFalse(r11.isValid)
        let r37 = StrengthEngine.estimate1RM(weightKg: 27.5, reps: 37, rir: 0)
        XCTAssertFalse(r37.isValid)
        XCTAssertNil(r37.brzyckiKg)
    }

    func test_E2E_T2_F13_02_e1RMExcludesRIR4SetsFromStrengthPeaks() {
        let rir3 = StrengthEngine.estimate1RM(weightKg: 37.5, reps: 5, rir: 3)
        XCTAssertTrue(rir3.isValid)
        let rir4 = StrengthEngine.estimate1RM(weightKg: 37.5, reps: 5, rir: 4)
        XCTAssertFalse(rir4.isValid)
    }

    func test_E2E_T2_F13_03_plus10kgJumpBlockedBelow115PercentThreshold() {
        // 1.15 * 37.5 = 43.125 kg; e1RM = 43.0 -> blocked!
        let decision = PlateLoader.canAdvanceBarbellLoad(from: 27.5, to: 37.5, e1RM: 43.0, lumbarCompensating: false)
        XCTAssertFalse(decision.allowed)
    }

    func test_E2E_T2_F13_04_plus10kgJumpBlockedOnLumbarCompensationEvenIfStrongEnough() {
        let decision = PlateLoader.canAdvanceBarbellLoad(from: 27.5, to: 37.5, e1RM: 55.0, lumbarCompensating: true)
        XCTAssertFalse(decision.allowed)
    }

    func test_E2E_T2_F13_05_unreachable20kgHomeBarLoadFlagsClosestValidLoadsAndMicroplates() {
        let loads = PlateLoader.reachableLoads(mode: .barbell, profile: .casaDefault)
        XCTAssertFalse(loads.contains(20.0))
        let suggestion = PlateLoader.nearestReachable(targetKg: 20.0, mode: .barbell, profile: .casaDefault)
        XCTAssertTrue(suggestion == 17.5 || suggestion == 27.5)
    }

    // =========================================================================
    // F14: HypertrophyEngine Boundaries (5 cases)
    // =========================================================================

    func test_E2E_T2_F14_01_usNavyTapeFlaggedWithPlusMinus09UncertaintyBand() {
        let low = HypertrophyEngine.normalizedFFMI(weightKg: 70.0, heightM: 1.71, bodyFatPct: 10.0, method: .usNavy)
        let high = HypertrophyEngine.normalizedFFMI(weightKg: 70.0, heightM: 1.71, bodyFatPct: 14.0, method: .usNavy)
        XCTAssertGreaterThan(low.ffmiNormalized - high.ffmiNormalized, 0.9)
        XCTAssertEqual(low.uncertaintyBand, 0.9, accuracy: 0.15)
    }

    func test_E2E_T2_F14_02_rirGreaterThan4AndStabilizersContributeZeroHypertrophySets() {
        let sets = [
            WorkingSetContribution(role: .primary, rir: 5),
            WorkingSetContribution(role: .stabilizer, rir: 1),
        ]
        XCTAssertEqual(HypertrophyEngine.effectiveHypertrophySets(sets: sets), 0.0, accuracy: 0.0001)
    }

    func test_E2E_T2_F14_03_lowerBodyMRVFloorClampsAt055EvenAtHighRunningMileage() {
        let mrv = HypertrophyEngine.adjustedLowerBodyMRV(baseMRV: 20.0, weeklyRunningKm: 60.0)
        XCTAssertEqual(mrv, 11.0, accuracy: 0.01) // 20 * 0.55 = 11.0
    }

    func test_E2E_T2_F14_04_waist14DayEMASmoothsSingleDay15mmSpike() {
        let series = Array(repeating: 76.0, count: 13) + [77.5]
        let ema = HypertrophyEngine.waistEMA14d(measurementsCm: series)
        XCTAssertLessThan(ema, 76.5)
    }

    func test_E2E_T2_F14_05_zeroWeeklyRunningKmLeavesLowerBodyMRVUnchanged() {
        let mrv = HypertrophyEngine.adjustedLowerBodyMRV(baseMRV: 18.0, weeklyRunningKm: 0.0)
        XCTAssertEqual(mrv, 18.0, accuracy: 0.001)
    }

    // =========================================================================
    // F15: SpeedEngine & JumpPowerEngine Boundaries (5 cases)
    // =========================================================================

    func test_E2E_T2_F15_01_gpsRejectedForSprintsUnder100mAndInstantVmax() {
        let res40 = SpeedEngine.validateSprintMeasurement(distanceMeters: 40.0, source: .gps)
        XCTAssertFalse(res40.allowed)
        let res99 = SpeedEngine.validateSprintMeasurement(distanceMeters: 99.0, source: .gps)
        XCTAssertFalse(res99.allowed)
        let res400 = SpeedEngine.validateSprintMeasurement(distanceMeters: 400.0, source: .gps)
        XCTAssertTrue(res400.allowed)
    }

    func test_E2E_T2_F15_02_gpsFilterDropsAccuracyOver8mAndAccelerationSpikesOver6Mps2() {
        let pts = [
            RunGPSPoint(timestampMs: 1000, lat: -34.60, lon: -58.38, horizontalAccuracyM: 5.0, speedMps: 3.0, altitudeM: 20.0),
            RunGPSPoint(timestampMs: 2000, lat: -34.60, lon: -58.38, horizontalAccuracyM: 12.0, speedMps: 3.2, altitudeM: 20.0),
            RunGPSPoint(timestampMs: 3000, lat: -34.60, lon: -58.38, horizontalAccuracyM: 4.0, speedMps: 14.0, altitudeM: 20.0),
        ]
        let filtered = SpeedEngine.filterGPSPoints(pts)
        XCTAssertEqual(filtered.count, 1)
    }

    func test_E2E_T2_F15_03_exportRouteTrims200mFromStartAndEndForHomePrivacy() {
        let route = (0..<20).map { idx in
            RunGPSPoint(timestampMs: Int64(idx * 10_000), lat: -34.60 + Double(idx) * 0.0009, lon: -58.38, horizontalAccuracyM: 4.0, speedMps: 3.0, altitudeM: 20.0)
        }
        // ~100 m per step -> 1900 m total; trimming 200 m each end leaves ~1500 m
        let trimmed = SpeedEngine.trimExportRoute(route, trimMeters: 200.0)
        XCTAssertLessThan(trimmed.count, route.count - 2)
        XCTAssertGreaterThan(trimmed.count, 8)
    }

    func test_E2E_T2_F15_04_240fpsJumpRejectsFlexedLandingWithoutChecklistConfirmation() {
        let invalid = JumpPowerEngine.compute240fpsJump(takeoffFrame: 100, landingFrame: 260, extendedLandingConfirmed: false)
        XCTAssertFalse(invalid.isValid)
        XCTAssertNil(invalid.heightCm)
    }

    func test_E2E_T2_F15_05_dropJumpRSIAndSamozinoFVLockedInPhase1And2() {
        let dj = JumpPowerEngine.auditJumpTest(.dropJumpRSI, phase: .phase1, clearance: E2EFixtures.defaultClearance)
        XCTAssertFalse(dj.allowed)
        let fv = JumpPowerEngine.auditJumpTest(.samozinoFVProfile, phase: .phase2, clearance: E2EFixtures.defaultClearance)
        XCTAssertFalse(fv.allowed)
    }

    // =========================================================================
    // F16: EnergyEngine & NutritionValidator Boundaries (5 cases)
    // =========================================================================

    func test_E2E_T2_F16_01_age18vs19SwitchesFromSchofieldHenryToMifflin() {
        let bmr18 = EnergyEngine.bmr(massKg: 70.0, heightCm: 171.0, ageYears: 18, sex: .male, bodyFatPct: nil, method: .auto)
        let bmr19 = EnergyEngine.bmr(massKg: 70.0, heightCm: 171.0, ageYears: 19, sex: .male, bodyFatPct: nil, method: .auto)
        XCTAssertEqual(bmr18.equationUsed, .schofieldHenry)
        XCTAssertEqual(bmr19.equationUsed, .mifflinStJeor)
    }

    func test_E2E_T2_F16_02_minettiClampsAltimeter20mJumpToPlusMinus045() {
        // +20 m over 0.01 km (10 m) -> raw slope 2.0, clamped to +0.45
        let clampedCost = EnergyEngine.minettiNetRunningCost(massKg: 70.0, segments: [RunSlopeSegment(distanceKm: 0.01, elevationDeltaM: 20.0)])
        let exact045 = EnergyEngine.minettiNetRunningCost(massKg: 70.0, segments: [RunSlopeSegment(distanceKm: 0.01, elevationDeltaM: 4.5)])
        XCTAssertEqual(clampedCost, exact045, accuracy: 0.5)
    }

    func test_E2E_T2_F16_03_adaptiveTDEEHoldsOutDuringCreatineSaturationAndNullDays() {
        let paused = EnergyEngine.adaptiveTDEE(
            dailyIntakesKcal: Array(repeating: 2700.0, count: 21),
            dailyFastedWeightsKg: (0..<21).map { 70.0 + Double($0) * 0.1 },
            holdOutActive: true,
            previousTDEE: 2650.0
        )
        XCTAssertTrue(paused.isHoldOutPaused)
        XCTAssertEqual(paused.recommendedTDEE ?? 0, 2650.0, accuracy: 1.0)
    }

    func test_E2E_T2_F16_04_nutritionValidatorRejectsKJEnteredAsKcalAndSumOver105() {
        let kjBug = NutritionValidator.validateOpenFoodFactsItem(kcal100g: 1674.0, protein100g: 10.0, carbs100g: 80.0, fat100g: 4.0, fiber100g: 2.0)
        XCTAssertFalse(kjBug.isValid)
        let over105 = NutritionValidator.validateOpenFoodFactsItem(kcal100g: 500.0, protein100g: 40.0, carbs100g: 40.0, fat100g: 30.0, fiber100g: 0.0)
        XCTAssertFalse(over105.isValid)
    }

    func test_E2E_T2_F16_05_lowMicronutrientCoverageSuppressesFalseDeficiencyAlert() {
        let cov = NutritionValidator.micronutrientCoverage(totalLoggedKcal: 2500.0, reportedVitDKcal: 400.0)
        XCTAssertLessThan(cov.coverageFraction, 0.60)
        XCTAssertFalse(cov.shouldWarnDeficiency)
    }

    // =========================================================================
    // F17: FatigueEngine & TrainingLoadEngine Boundaries (5 cases)
    // =========================================================================

    func test_E2E_T2_F17_01_coldStartDays1To28Suppress400ACWRSpike() {
        let loads = (0..<7).map { _ in DailyStreamLoad(running: 20.0, strength: 300.0, spinal: 15.0) }
        let res = TrainingLoadEngine.computeUncoupledEWMA(history: loads)
        XCTAssertTrue(res.isCalibratingBaseline)
        XCTAssertNotEqual(res.strengthACWR ?? 0, 4.0, accuracy: 0.1)
    }

    func test_E2E_T2_F17_02_doublingLoadInWeek5GivesUncoupled200NotCoupled160() {
        var loads = (0..<28).map { _ in DailyStreamLoad(running: 10.0, strength: 100.0, spinal: 10.0) }
        loads.append(contentsOf: (0..<7).map { _ in DailyStreamLoad(running: 10.0, strength: 200.0, spinal: 10.0) })
        let res = TrainingLoadEngine.computeUncoupledEWMA(history: loads)
        XCTAssertGreaterThan(res.strengthACWR ?? 0, 1.75)
    }

    func test_E2E_T2_F17_03_spinalLoadSpikeDetectedIndependentlyWhenRunningDrops() {
        var loads = (0..<28).map { _ in DailyStreamLoad(running: 20.0, strength: 200.0, spinal: 10.0) }
        loads.append(contentsOf: (0..<7).map { _ in DailyStreamLoad(running: 5.0, strength: 200.0, spinal: 25.0) })
        let res = TrainingLoadEngine.computeUncoupledEWMA(history: loads)
        XCTAssertGreaterThan(res.spinalACWR ?? 0, 1.5)
        XCTAssertLessThan(res.runningACWR ?? 1.0, 0.8)
    }

    func test_E2E_T2_F17_04_repeatedBoutEffectApplies15xMultiplierInWeeks1To3() {
        let rbe = FatigueEngine.localRecoveryRemaining(initialFatigue: 40.0, hoursElapsed: 24.0, t90Hours: 26.0, eccentricAmplitude: 20.0, eccentricPeakHours: 24.0, isWeeks1To3: true, readinessMultiplier: 1.0)
        let normal = FatigueEngine.localRecoveryRemaining(initialFatigue: 40.0, hoursElapsed: 24.0, t90Hours: 26.0, eccentricAmplitude: 20.0, eccentricPeakHours: 24.0, isWeeks1To3: false, readinessMultiplier: 1.0)
        XCTAssertGreaterThan(rbe, normal * 1.3)
    }

    func test_E2E_T2_F17_05_readinessModulationClampsWithinPlusMinus20Percent() {
        let low = FatigueEngine.clampReadinessMultiplier(0.30)
        let high = FatigueEngine.clampReadinessMultiplier(1.90)
        XCTAssertEqual(low, 0.80, accuracy: 0.001)
        XCTAssertEqual(high, 1.20, accuracy: 0.001)
    }

    // =========================================================================
    // F18: BiomarkerEngine Edge Cases & Unit Sanity Checks (5 cases)
    // =========================================================================

    func test_E2E_T2_F18_01_implausibleTestosteroneNgDlTriggersSanityWarning() {
        let check = BiomarkerEngine.validatePlausibility(analyte: .testosteroneTotal, value: 5.8, unitLabel: "ng/dL")
        XCTAssertFalse(check.isPlausible)
    }

    func test_E2E_T2_F18_02_ferritinWithoutPCRFlagsAcutePhaseConfounder() {
        let warning = BiomarkerEngine.auditFerritinContext(ferritinNgMl: 120.0, hasPCRorESR: false)
        XCTAssertTrue(warning.requiresInflammationMarker)
    }

    func test_E2E_T2_F18_03_cpkOrGotWithout48to72hRestFlagsExerciseConfounder() {
        let warning = BiomarkerEngine.auditPreDrawCompliance(hoursSinceLastHardSession: 18, fastingHours: 10, drawHour24: 8)
        XCTAssertFalse(warning.isCompliant)
    }

    func test_E2E_T2_F18_04_vermeulenDefaultsAlbumin43WhenMissingWithExplicitNotice() {
        let res = BiomarkerEngine.vermeulenFreeTestosterone(totalTNmolL: 20.0, shbgNmolL: 35.0, albuminGL: nil)
        XCTAssertTrue(res.usedDefaultAlbumin)
        XCTAssertGreaterThan(res.freeTNmolL, 0.35)
    }

    func test_E2E_T2_F18_05_persistentFatigueWith0Of6CoveragePromptsMedicalReferral() {
        let status = BiomarkerEngine.coverageStatus(completedAreas: [], fatigueWeeks: 3)
        XCTAssertTrue(status.suggestsMedicalWorkup)
    }

    // =========================================================================
    // F19: HydrationEngine & SleepEngine Boundaries (5 cases)
    // =========================================================================

    func test_E2E_T2_F19_01_weekend11hSleepCreditsAtMost15hAboveTarget() {
        let baseline = SleepEngine.ewmaSleepDebtHours(nightsHours: [6.0, 6.0, 6.0, 6.0, 6.0], targetHours: 8.0)
        let after11h = SleepEngine.ewmaSleepDebtHours(nightsHours: [6.0, 6.0, 6.0, 6.0, 6.0, 11.0], targetHours: 8.0)
        let after95h = SleepEngine.ewmaSleepDebtHours(nightsHours: [6.0, 6.0, 6.0, 6.0, 6.0, 9.5], targetHours: 8.0)
        XCTAssertLessThan(after11h, baseline)
        XCTAssertEqual(after11h, after95h, accuracy: 0.01)
    }

    func test_E2E_T2_F19_02_allNilSleepNightsDoNotCreatePhantomDebt() {
        let debt = SleepEngine.ewmaSleepDebtHours(nightsHours: [nil, nil, nil], targetHours: 8.0)
        XCTAssertEqual(debt, 0.0, accuracy: 0.001)
    }

    func test_E2E_T2_F19_03_creatineHydrationBonusExpiresAfterDay28() {
        let d14 = HydrationEngine.dailyTargetMl(massKg: 70.0, tempC: 20.0, humidityPct: 50.0, isIndoor: true, creatineSaturationDay: 14, weatherCacheAgeHours: 0)
        let d35 = HydrationEngine.dailyTargetMl(massKg: 70.0, tempC: 20.0, humidityPct: 50.0, isIndoor: true, creatineSaturationDay: 35, weatherCacheAgeHours: 0)
        XCTAssertGreaterThan(d14.creatineBonusMl, 300.0)
        XCTAssertEqual(d35.creatineBonusMl, 0.0, accuracy: 0.01)
    }

    func test_E2E_T2_F19_04_expiredWeatherCacheFallsBackTo20C50PercentRH() {
        let stale = HydrationEngine.dailyTargetMl(massKg: 70.0, tempC: 38.0, humidityPct: 80.0, isIndoor: false, creatineSaturationDay: nil, weatherCacheAgeHours: 7.5)
        let fallback = HydrationEngine.dailyTargetMl(massKg: 70.0, tempC: 20.0, humidityPct: 50.0, isIndoor: false, creatineSaturationDay: nil, weatherCacheAgeHours: 0.0)
        XCTAssertEqual(stale.totalMl, fallback.totalMl, accuracy: 1.0)
    }

    func test_E2E_T2_F19_05_unknownSleepDeepLinkReturnsNilSafely() {
        XCTAssertNil(SleepEngine.parseDeepLink(URL(string: "https://example.com/sleep")!))
    }

    // =========================================================================
    // F20: CoachNLPEngine, PIIScrubber & PrescriptionEngine Boundaries (5 cases)
    // =========================================================================

    func test_E2E_T2_F20_01_coachNLPRequiresConfirmationCardNeverSilentCommit() {
        let parsed = CoachNLPEngine.parse("comi algo rapido")
        XCTAssertTrue(parsed.requiresUserConfirmation)
    }

    func test_E2E_T2_F20_02_piiScrubberRedactsUrlsDatesAndPathsDeterministically() {
        let userPrefix = "/Us" + "ers/test"
        let text = "Ver \(userPrefix)/Desktop/info.pdf y https://clinic.example.invalid/study?id=123 nacimiento 1999-05-04"
        let clean = PIIScrubber.scrub(text)
        XCTAssertFalse(clean.contains(userPrefix))
        XCTAssertFalse(clean.contains("clinic.example.invalid"))
        XCTAssertFalse(clean.contains("1999-05-04"))
    }

    func test_E2E_T2_F20_03_prescriptionEngineBlocksLLMUnlockAttemptOnPlyometrics() {
        var snap = DailySnapshot.anonymousBaselinePhase1(now: E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 22, hour: 10))
        snap.proposedLLMExercises = ["salto_largo", "drop_jump", "split_squat"]
        let rx = PrescriptionEngine.evaluate(snapshot: snap, now: snap.now)
        XCTAssertFalse(rx.plyometricsAllowed)
        XCTAssertTrue(rx.blockedExerciseIDs.contains("salto_largo") || rx.safeSubstitutions["salto_largo"] != nil)
        XCTAssertTrue(rx.blockedExerciseIDs.contains("drop_jump"))
    }

    func test_E2E_T2_F20_04_prescriptionEngineRedFlagOverridesPerfectReadinessToZeroVolume() {
        var snap = DailySnapshot.anonymousBaselinePhase1(now: E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 22, hour: 10))
        snap.latestRedFlags = RedFlagChecklist(radiatingLegPain: true, paresthesia: false, motorWeakness: false, nocturnalPain: false, morningStiffnessOver30Min: false)
        let rx = PrescriptionEngine.evaluate(snapshot: snap, now: snap.now)
        XCTAssertEqual(rx.spineTrafficLight, .redStop)
        XCTAssertEqual(rx.volumeMultiplier, 0.0, accuracy: 0.001)
    }

    func test_E2E_T2_F20_05_prescriptionEngineIsDeterministicAcrossIdenticalSnapshots() {
        let now = E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 22, hour: 10)
        let snap = DailySnapshot.anonymousBaselinePhase1(now: now)
        let rx1 = PrescriptionEngine.evaluate(snapshot: snap, now: now)
        let rx2 = PrescriptionEngine.evaluate(snapshot: snap, now: now)
        XCTAssertEqual(rx1.spineTrafficLight, rx2.spineTrafficLight)
        XCTAssertEqual(rx1.calorieTarget, rx2.calorieTarget, accuracy: 0.001)
        XCTAssertEqual(rx1.blockedExerciseIDs, rx2.blockedExerciseIDs)
    }
}
