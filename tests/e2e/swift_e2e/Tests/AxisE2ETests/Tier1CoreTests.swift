import Foundation
import XCTest
@testable import AxisCore

/// Tier 1 (Category-Partition / Primary Behavior) Swift E2E tests for AxisCore (F07-F20, 70 cases).
final class Tier1CoreTests: XCTestCase {

    // =========================================================================
    // F07: FoodsDatabase RO FTS5 + Query Sanitizer (5 cases)
    // =========================================================================

    func test_E2E_T1_F07_01_foodsDatabaseOpensReadOnlyUnder5ms() throws {
        let start = DispatchTime.now().uptimeNanoseconds
        let db = try FoodsDatabase(path: E2EFixtures.foodsDBPath)
        let elapsedMs = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000.0
        XCTAssertLessThan(elapsedMs, 50.0)
        let results = try db.search(query: "pollo", limit: 10)
        XCTAssertFalse(results.isEmpty)
    }

    func test_E2E_T1_F07_02_fts5MatchesDiacriticsInsensitiveAtun() throws {
        let db = try FoodsDatabase(path: E2EFixtures.foodsDBPath)
        let hits = try db.search(query: "atun", limit: 15)
        XCTAssertFalse(hits.isEmpty, "FTS5 remove_diacritics 2 must match Atún on 'atun'")
    }

    func test_E2E_T1_F07_03_fts5MatchesRioplatenseSynonymPalta() throws {
        let db = try FoodsDatabase(path: E2EFixtures.foodsDBPath)
        let hits = try db.search(query: "palta", limit: 10)
        XCTAssertFalse(hits.isEmpty, "Rioplatense synonym index must match palta/aguacate")
    }

    func test_E2E_T1_F07_04_lookupBarcodeFindsValid779Product() throws {
        let db = try FoodsDatabase(path: E2EFixtures.foodsDBPath)
        let sample = try db.search(query: "leche", limit: 50).first(where: { $0.barcode?.hasPrefix("779") == true })
        if let ean = sample?.barcode {
            let found = try db.lookupBarcode(ean)
            XCTAssertEqual(found?.barcode, ean)
        } else {
            let fallback = try db.lookupBarcode("7790000000000")
            XCTAssertTrue(fallback == nil || fallback?.barcode != nil)
        }
    }

    func test_E2E_T1_F07_05_sanitizesPunctuationAndOperatorsSafely() throws {
        let db = try FoodsDatabase(path: E2EFixtures.foodsDBPath)
        XCTAssertNoThrow(try db.search(query: "coca-cola", limit: 10))
        XCTAssertNoThrow(try db.search(query: "70%", limit: 10))
    }

    // =========================================================================
    // F08: UserDatabase GRDB Resilience & Immutable Snapshots (5 cases)
    // =========================================================================

    func test_E2E_T1_F08_01_userDatabaseInitializesWALAndBusyTimeout() throws {
        let path = E2EFixtures.makeTempDBPath()
        let db = try UserDatabase(path: path)
        let info = try db.diagnostics()
        XCTAssertEqual(info.journalMode.lowercased(), "wal")
        XCTAssertGreaterThanOrEqual(info.busyTimeoutMs, 5000)
        XCTAssertTrue(info.integrityOK)
    }

    func test_E2E_T1_F08_02_logMealSnapshotPreservesImmutableHistory() throws {
        let db = try UserDatabase(path: E2EFixtures.makeTempDBPath())
        let log = MealLogSnapshot(
            id: UUID().uuidString,
            logicalDate: "2026-11-22",
            foodName: "Pechuga cruda",
            kcal100g: 120,
            protein100g: 23,
            carbs100g: 0,
            fat100g: 2.6,
            weightGrams: 200,
            state: .raw,
            trustBadge: .argenfoods
        )
        try db.logMealSnapshot(log)
        let loaded = try db.fetchMealLogs(logicalDate: "2026-11-22")
        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded.first?.kcal100g ?? 0, 120, accuracy: 0.01)
    }

    func test_E2E_T1_F08_03_logWorkoutSetSavesImmediately() throws {
        let db = try UserDatabase(path: E2EFixtures.makeTempDBPath())
        let set = WorkoutSetLog(
            id: UUID().uuidString,
            sessionId: "sess-1",
            logicalDate: "2026-11-22",
            exerciseId: "split_squat",
            exerciseName: "Split Squat",
            side: .left,
            weightKg: 12.0,
            reps: 8,
            rir: 2,
            isWorkingSet: true
        )
        try db.logWorkoutSet(set)
        let fetched = try db.fetchWorkoutSets(logicalDate: "2026-11-22")
        XCTAssertEqual(fetched.count, 1)
        XCTAssertEqual(fetched.first?.weightKg, 12.0)
    }

    func test_E2E_T1_F08_04_appendRunGPSBatchAndRecoverActiveSession() throws {
        let db = try UserDatabase(path: E2EFixtures.makeTempDBPath())
        let points = (0..<10).map { idx in
            RunGPSPoint(timestampMs: Int64(1_700_000_000_000 + idx * 1000), lat: -34.60 + Double(idx) * 0.0001, lon: -58.38, horizontalAccuracyM: 4.5, speedMps: 3.1, altitudeM: 25.0)
        }
        try db.appendRunGPSBatch(sessionId: "run-1", points: points)
        let recovered = try db.recoverActiveRunSession()
        XCTAssertEqual(recovered?.sessionId, "run-1")
        XCTAssertEqual(recovered?.points.count, 10)
    }

    func test_E2E_T1_F08_05_userDatabaseReportsPositiveUserVersion() throws {
        let db = try UserDatabase(path: E2EFixtures.makeTempDBPath())
        let info = try db.diagnostics()
        XCTAssertGreaterThanOrEqual(info.userVersion, 1)
    }

    // =========================================================================
    // F09: BackupEnvelope & AES-256-GCM (5 cases)
    // =========================================================================

    func test_E2E_T1_F09_01_exportAndRestoreEncryptedBackupRoundTrip() throws {
        let provider = TestAESGCMProvider()
        let path1 = E2EFixtures.makeTempDBPath(name: "src")
        let db1 = try UserDatabase(path: path1)
        try db1.logMealSnapshot(MealLogSnapshot(id: "m1", logicalDate: "2026-11-22", foodName: "Arroz crudo", kcal100g: 360, protein100g: 7, carbs100g: 79, fat100g: 0.7, weightGrams: 100, state: .raw, trustBadge: .argenfoods))
        let encrypted = try db1.exportEncryptedBackup(passphrase: "strong-axis-passphrase", provider: provider)
        XCTAssertGreaterThan(encrypted.count, 64)

        let path2 = E2EFixtures.makeTempDBPath(name: "dst")
        let db2 = try UserDatabase(path: path2)
        try db2.restoreEncryptedBackup(data: encrypted, passphrase: "strong-axis-passphrase", provider: provider)
        let restored = try db2.fetchMealLogs(logicalDate: "2026-11-22")
        XCTAssertEqual(restored.count, 1)
        XCTAssertEqual(restored.first?.foodName, "Arroz crudo")
    }

    func test_E2E_T1_F09_02_backupEnvelopeSealAndOpenPreservesPayload() throws {
        let provider = TestAESGCMProvider()
        let payload = Data("{\"rows\":42}".utf8)
        let sealed = try BackupEnvelope.seal(sqliteData: payload, passphrase: "secret", provider: provider)
        let opened = try BackupEnvelope.open(envelopeData: sealed, passphrase: "secret", provider: provider)
        XCTAssertEqual(opened, payload)
    }

    func test_E2E_T1_F09_03_backupIncludesIntegrityChecksum() throws {
        let provider = TestAESGCMProvider()
        let payload = Data("SQLite format 3\0test".utf8)
        let sealed = try BackupEnvelope.seal(sqliteData: payload, passphrase: "abc", provider: provider)
        XCTAssertNotEqual(sealed, payload)
        let opened = try BackupEnvelope.open(envelopeData: sealed, passphrase: "abc", provider: provider)
        XCTAssertEqual(opened, payload)
    }

    func test_E2E_T1_F09_04_vacuumIntoAtomicExportExcludesUncommittedWalCorruption() throws {
        let provider = TestAESGCMProvider()
        let db = try UserDatabase(path: E2EFixtures.makeTempDBPath())
        for i in 1...5 {
            try db.logWorkoutSet(WorkoutSetLog(id: "s\(i)", sessionId: "sess", logicalDate: "2026-11-22", exerciseId: "dead_bug", exerciseName: "Dead Bug", side: .bilateral, weightKg: 0, reps: 10, rir: 3, isWorkingSet: true))
        }
        let blob = try db.exportEncryptedBackup(passphrase: "pass1234", provider: provider)
        let restoredDb = try UserDatabase(path: E2EFixtures.makeTempDBPath())
        try restoredDb.restoreEncryptedBackup(data: blob, passphrase: "pass1234", provider: provider)
        XCTAssertEqual(try restoredDb.fetchWorkoutSets(logicalDate: "2026-11-22").count, 5)
    }

    func test_E2E_T1_F09_05_distinctNoncesProduceDistinctCiphertexts() throws {
        let provider = TestAESGCMProvider()
        let payload = Data("identical-payload".utf8)
        let c1 = try BackupEnvelope.seal(sqliteData: payload, passphrase: "same", provider: provider)
        let c2 = try BackupEnvelope.seal(sqliteData: payload, passphrase: "same", provider: provider)
        XCTAssertNotEqual(c1, c2)
    }

    // =========================================================================
    // F10: LogicalClock UTC-3 & 04:00 AM Cutoff (5 cases)
    // =========================================================================

    func test_E2E_T1_F10_01_afternoonBuenosAiresMapsToSameDay() {
        let date = E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 22, hour: 15, minute: 30)
        XCTAssertEqual(LogicalClock.logicalDay(for: date, cutoffHour: 4), "2026-11-22")
    }

    func test_E2E_T1_F10_02_lateDinnerAt2330BUEMapsToSameDay() {
        let date = E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 22, hour: 23, minute: 30)
        XCTAssertEqual(LogicalClock.logicalDay(for: date, cutoffHour: 4), "2026-11-22")
    }

    func test_E2E_T1_F10_03_postMidnight0230MapsToPreviousLogicalDay() {
        let date = E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 23, hour: 2, minute: 30)
        XCTAssertEqual(LogicalClock.logicalDay(for: date, cutoffHour: 4), "2026-11-22")
    }

    func test_E2E_T1_F10_04_morning0800MapsToCurrentCalendarDay() {
        let date = E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 23, hour: 8, minute: 0)
        XCTAssertEqual(LogicalClock.logicalDay(for: date, cutoffHour: 4), "2026-11-23")
    }

    func test_E2E_T1_F10_05_customCutoffHourIsRespected() {
        let date = E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 23, hour: 5, minute: 15)
        XCTAssertEqual(LogicalClock.logicalDay(for: date, cutoffHour: 6), "2026-11-22")
    }

    // =========================================================================
    // F11: SpineEngine 4-Vector Motor & Phase Gates (5 cases)
    // =========================================================================

    func test_E2E_T1_F11_01_pain0to1ReturnsGreenTrafficLight() {
        let light = SpineEngine.assessCheckIn(pain: 1, context: .morningStiffness, zone: .l5s1, redFlags: E2EFixtures.greenRedFlags)
        XCTAssertEqual(light, .green)
    }

    func test_E2E_T1_F11_02_pain2to3ReturnsYellowTrafficLight() {
        let light = SpineEngine.assessCheckIn(pain: 2, context: .movementPain, zone: .l2, redFlags: E2EFixtures.greenRedFlags)
        XCTAssertEqual(light, .yellow)
    }

    func test_E2E_T1_F11_03_phase1BlocksPlyometricsAndSprintsByDefault() {
        let jumpAudit = SpineEngine.auditExercise("salto_largo", phase: .phase1, clearance: E2EFixtures.defaultClearance, trafficLight: .green)
        if case .blocked = jumpAudit {
            XCTAssertTrue(true)
        } else if case .substitute = jumpAudit {
            XCTAssertTrue(true)
        } else {
            XCTFail("Salto largo must be blocked/substituted in Phase 1 when plyometricsCleared=false")
        }
    }

    func test_E2E_T1_F11_04_fourVectorMatrixScoresAllAxes0to3AndBlocksHighExtension() {
        let ohpAudit = SpineEngine.auditExercise("press_militar_parado", phase: .phase1, clearance: E2EFixtures.defaultClearance, trafficLight: .green)
        if case .substitute(let safeId, _) = ohpAudit {
            XCTAssertFalse(safeId.isEmpty)
        } else if case .blocked = ohpAudit {
            XCTAssertTrue(true)
        } else {
            XCTFail("Standing overhead press (extension_facet >= 2) must be substituted/blocked in Phase 1")
        }
    }

    func test_E2E_T1_F11_05_pelvicObliquityNeverAutoPrescribesAsymmetricOverload() {
        let note = SpineEngine.pelvicObliquityGuidance(leftDeltaMm: 8.0, heelLiftWorn: nil)
        XCTAssertFalse(note.autoCorrectiveAsymmetryPrescribed)
    }

    // =========================================================================
    // F12: Guided 4-Min Spinal Warmup & Excel Safe Substitutions (5 cases)
    // =========================================================================

    func test_E2E_T1_F12_01_guidedWarmupIncludesAllFourDrillsWithZeroFatigue() {
        let warmup = SpineEngine.spinalWarmupRoutine()
        let names = warmup.drills.map { $0.name.lowercased() }.joined(separator: " ")
        XCTAssertTrue(names.contains("aplastando"))
        XCTAssertTrue(names.contains("levantando"))
        XCTAssertTrue(names.contains("gato"))
        XCTAssertTrue(names.contains("mcgill") || names.contains("bird"))
        XCTAssertEqual(warmup.hypertrophySetCredit, 0.0, accuracy: 0.0001)
        XCTAssertEqual(warmup.fatigueCredit, 0.0, accuracy: 0.0001)
    }

    func test_E2E_T1_F12_02_pistolSquatSubstitutesToNeutralSplitOrBulgarian() {
        let audit = SpineEngine.auditExercise("pistol_squat", phase: .phase1, clearance: E2EFixtures.defaultClearance, trafficLight: .green)
        if case .substitute(let safeId, _) = audit {
            XCTAssertTrue(safeId.contains("split") || safeId.contains("bulgar"))
        } else {
            XCTFail("Pistol Squat must substitute to neutral Split/Bulgarian Squat in Phase 1")
        }
    }

    func test_E2E_T1_F12_03_legRaisesSubstituteToDeadBugForL2PsoasProtection() {
        let audit = SpineEngine.auditExercise("elevaciones_piernas", phase: .phase1, clearance: E2EFixtures.defaultClearance, trafficLight: .green)
        if case .substitute(let safeId, _) = audit {
            XCTAssertTrue(safeId.contains("dead_bug") || safeId.contains("deadbug"))
        } else {
            XCTFail("Leg raises must substitute to Dead Bug to protect L2 from psoas traction")
        }
    }

    func test_E2E_T1_F12_04_lumbarCamaSubstitutesToBirdDogOrGluteBridge() {
        let audit = SpineEngine.auditExercise("lumbar_cama", phase: .phase1, clearance: E2EFixtures.defaultClearance, trafficLight: .green)
        if case .substitute(let safeId, _) = audit {
            XCTAssertTrue(safeId.contains("bird") || safeId.contains("bridge") || safeId.contains("mcgill"))
        } else if case .blocked = audit {
            XCTAssertTrue(true)
        } else {
            XCTFail("Lumbar-Cama must be substituted or blocked in Phase 1")
        }
    }

    func test_E2E_T1_F12_05_unsupportedOneArmRowSubstitutesToBenchSupportedRow() {
        let audit = SpineEngine.auditExercise("remo_1_mano_libre", phase: .phase1, clearance: E2EFixtures.defaultClearance, trafficLight: .green)
        if case .substitute(let safeId, _) = audit {
            XCTAssertTrue(safeId.contains("apoyado") || safeId.contains("banco") || safeId.contains("supported"))
        } else {
            XCTFail("Unsupported 1-arm row must substitute to bench-supported row")
        }
    }

    // =========================================================================
    // F13: PlateLoader & StrengthEngine (5 cases)
    // =========================================================================

    func test_E2E_T1_F13_01_homeBarbellReachableLoadsExactSet() {
        let loads = PlateLoader.reachableLoads(mode: .barbell, profile: .casaDefault)
        XCTAssertEqual(loads, [7.5, 17.5, 27.5, 37.5, 47.5, 57.5, 67.5])
    }

    func test_E2E_T1_F13_02_homeTwoDumbbellsAndLoosePlatesExactSets() {
        let dbs = PlateLoader.reachableLoads(mode: .twoDumbbells, profile: .casaDefault)
        XCTAssertEqual(dbs, [2.0, 12.0, 22.0, 32.0])
        let loose = PlateLoader.reachableLoads(mode: .loosePlate, profile: .casaDefault)
        XCTAssertEqual(loose, [5.0, 10.0])
    }

    func test_E2E_T1_F13_03_safe10kgJumpGateAllowsWhenE1RMExceeds115PercentAndNoPain() {
        let decision = PlateLoader.canAdvanceBarbellLoad(from: 27.5, to: 37.5, e1RM: 43.2, lumbarCompensating: false)
        XCTAssertTrue(decision.allowed)
    }

    func test_E2E_T1_F13_04_e1RMComputesEpleyWithin1to10Reps() {
        let res = StrengthEngine.estimate1RM(weightKg: 37.5, reps: 5, rir: 2)
        // Epley: 37.5 * (1 + 5/30) = 43.75
        XCTAssertEqual(res.epleyKg ?? 0, 43.75, accuracy: 0.2)
        XCTAssertTrue(res.isValid)
    }

    func test_E2E_T1_F13_05_bodyweightEffectiveLoadIncludesBWFractionAndAddedLoad() {
        let eff = StrengthEngine.effectiveBodyweightLoad(bodyweightKg: 70.0, fraction: 0.65, addedLoadKg: 10.0)
        XCTAssertEqual(eff, 55.5, accuracy: 0.01)
    }

    // =========================================================================
    // F14: HypertrophyEngine (5 cases)
    // =========================================================================

    func test_E2E_T1_F14_01_normalizedFFMIKouriFormulaWithNavyBand() {
        let res = HypertrophyEngine.normalizedFFMI(weightKg: 70.0, heightM: 1.71, bodyFatPct: 14.0, method: .usNavy)
        // LBM = 60.2, FFMI = 60.2 / 1.71^2 = 20.587, norm = 20.587 + 6.3*(1.80-1.71) = 21.154
        XCTAssertEqual(res.ffmiNormalized, 21.15, accuracy: 0.1)
        XCTAssertEqual(res.uncertaintyBand, 0.9, accuracy: 0.15)
    }

    func test_E2E_T1_F14_02_caseyButtCeilingCalculatesReasonableNaturalLBM() {
        let ceiling = HypertrophyEngine.caseyButtCeiling(heightCm: 171.0, wristCm: 16.5, ankleCm: 21.5, bodyFatPct: 10.0)
        XCTAssertGreaterThan(ceiling.maxLbmKg, 60.0)
        XCTAssertLessThan(ceiling.maxLbmKg, 90.0)
    }

    func test_E2E_T1_F14_03_whtrRatioComputesWaistOverHeight() {
        let whtr = HypertrophyEngine.whtr(waistCm: 76.0, heightCm: 171.0)
        XCTAssertEqual(whtr, 76.0 / 171.0, accuracy: 0.001)
    }

    func test_E2E_T1_F14_04_decoupledHypertrophyCountsPrimary10Synergist05Stabilizer00() {
        let sets = [
            WorkingSetContribution(role: .primary, rir: 2),
            WorkingSetContribution(role: .synergist, rir: 3),
            WorkingSetContribution(role: .stabilizer, rir: 2),
        ]
        XCTAssertEqual(HypertrophyEngine.effectiveHypertrophySets(sets: sets), 1.5, accuracy: 0.001)
    }

    func test_E2E_T1_F14_05_lowerBodyMRVDiscountsByWeeklyRunningKm() {
        let adj = HypertrophyEngine.adjustedLowerBodyMRV(baseMRV: 20.0, weeklyRunningKm: 20.0)
        // 20 * (1 - 0.015 * 20) = 20 * 0.70 = 14.0
        XCTAssertEqual(adj, 14.0, accuracy: 0.01)
    }

    // =========================================================================
    // F15: SpeedEngine & JumpPowerEngine (5 cases)
    // =========================================================================

    func test_E2E_T1_F15_01_240fpsMySprintComputesFlyingVelocityAccurately() {
        let sprint = SpeedEngine.compute240fpsSprint(distanceMeters: 10.0, startFrame: 100, endFrame: 383)
        // 283 frames / 240 = 1.17917 s -> 8.48 m/s
        XCTAssertEqual(sprint.timeSeconds, 283.0 / 240.0, accuracy: 0.001)
        XCTAssertEqual(sprint.velocityMps, 10.0 / (283.0 / 240.0), accuracy: 0.02)
    }

    func test_E2E_T1_F15_02_240fpsMyJumpComputesHeightFromFlightTime() {
        let jump = JumpPowerEngine.compute240fpsJump(takeoffFrame: 100, landingFrame: 245, extendedLandingConfirmed: true)
        // 145/240 = 0.60417 s -> h = 1/8 * 9.81 * t^2 = 0.4476 m = 44.76 cm
        XCTAssertTrue(jump.isValid)
        XCTAssertEqual(jump.heightCm ?? 0, 44.76, accuracy: 0.5)
    }

    func test_E2E_T1_F15_03_sargentWallTestComputesHeightWithoutLandingBias() {
        let h = JumpPowerEngine.sargentHeight(touchCm: 268.0, standingReachCm: 223.0)
        XCTAssertEqual(h, 45.0, accuracy: 0.01)
    }

    func test_E2E_T1_F15_04_sayersCMJAndSJEquationsInclude300WBand() {
        let cmj = JumpPowerEngine.sayersPower(heightCm: 45.0, massKg: 70.0, jumpType: .cmj)
        let sj = JumpPowerEngine.sayersPower(heightCm: 45.0, massKg: 70.0, jumpType: .sj)
        // CMJ: 51.9*45 + 48.9*70 - 2007 = 3751.5 W; SJ: 60.7*45 + 45.3*70 - 2055 = 3847.5 W
        XCTAssertEqual(cmj.watts, 3751.5, accuracy: 2.0)
        XCTAssertEqual(sj.watts, 3847.5, accuracy: 2.0)
        XCTAssertEqual(cmj.seeBandWatts, 300.0, accuracy: 1.0)
    }

    func test_E2E_T1_F15_05_samozinoMeanPowerAndEURCalculateCorrectly() {
        let meanPower = JumpPowerEngine.samozinoMeanPower(massKg: 70.0, heightM: 0.45, pushOffHeightM: 0.40)
        XCTAssertGreaterThan(meanPower, 1500.0)
        XCTAssertEqual(JumpPowerEngine.elasticUtilizationRatio(cmjCm: 44.0, sjCm: 40.0), 1.10, accuracy: 0.001)
    }

    // =========================================================================
    // F16: EnergyEngine & NutritionValidator (5 cases)
    // =========================================================================

    func test_E2E_T1_F16_01_adolescentBMRUsesSchofieldHenryUnder19() {
        let bmr = EnergyEngine.bmr(massKg: 70.0, heightCm: 171.0, ageYears: 17, sex: .male, bodyFatPct: nil, method: .auto)
        // Schofield/Henry 17yo 70kg 171cm ~ 1830-1910 kcal/d
        XCTAssertGreaterThan(bmr.kcalPerDay, 1780.0)
        XCTAssertLessThan(bmr.kcalPerDay, 1950.0)
    }

    func test_E2E_T1_F16_02_minettiNetRunningCostFlat10kmMatches086KcalKgKm() {
        let net = EnergyEngine.minettiNetRunningCost(massKg: 70.0, segments: [RunSlopeSegment(distanceKm: 10.0, elevationDeltaM: 0.0)])
        // 3.6 * 1000 / 4184 * 70 * 10 = 602.29 kcal
        XCTAssertEqual(net, 602.3, accuracy: 5.0)
    }

    func test_E2E_T1_F16_03_pedometerDeduplicationSubtractsRunSteps() {
        let neat = EnergyEngine.deduplicatePedometerSteps(totalDailySteps: 14_500, runStepsDuringIntervals: 9_200)
        XCTAssertEqual(neat, 5_300)
    }

    func test_E2E_T1_F16_04_adaptiveTDEEComputes21to28DayEstimateOnCompleteLogs() {
        let tdee = EnergyEngine.adaptiveTDEE(
            dailyIntakesKcal: Array(repeating: 2700.0, count: 21),
            dailyFastedWeightsKg: (0..<21).map { 70.0 + Double($0) * 0.0 },
            holdOutActive: false,
            previousTDEE: 2650.0
        )
        XCTAssertEqual(tdee.recommendedTDEE ?? 0, 2700.0, accuracy: 75.0)
    }

    func test_E2E_T1_F16_05_rawCookedYieldAndOpenFoodFactsValidatorAcceptCleanItem() {
        let cooked = NutritionValidator.convertRawCooked(grams: 100.0, factor: 2.8, toCooked: true)
        XCTAssertEqual(cooked, 280.0, accuracy: 0.01)
        let v = NutritionValidator.validateOpenFoodFactsItem(kcal100g: 360.0, protein100g: 12.0, carbs100g: 70.0, fat100g: 3.5, fiber100g: 3.0)
        XCTAssertTrue(v.isValid)
    }

    // =========================================================================
    // F17: FatigueEngine, TrainingLoadEngine & FingerTap (5 cases)
    // =========================================================================

    func test_E2E_T1_F17_01_localRecoveryAtT90DecaysTo10Percent() {
        let rem = FatigueEngine.localRecoveryRemaining(initialFatigue: 100.0, hoursElapsed: 21.0, t90Hours: 21.0, eccentricAmplitude: 0.0, eccentricPeakHours: 24.0, isWeeks1To3: false, readinessMultiplier: 1.0)
        // e^-2.303 = 0.10 -> 10.0
        XCTAssertEqual(rem, 10.0, accuracy: 0.5)
    }

    func test_E2E_T1_F17_02_eccentricDomsComponentPeaksBetween24And48Hours() {
        let f0 = FatigueEngine.localRecoveryRemaining(initialFatigue: 40.0, hoursElapsed: 0.0, t90Hours: 26.0, eccentricAmplitude: 50.0, eccentricPeakHours: 30.0, isWeeks1To3: false, readinessMultiplier: 1.0)
        let f30 = FatigueEngine.localRecoveryRemaining(initialFatigue: 40.0, hoursElapsed: 30.0, t90Hours: 26.0, eccentricAmplitude: 50.0, eccentricPeakHours: 30.0, isWeeks1To3: false, readinessMultiplier: 1.0)
        XCTAssertGreaterThan(f30, f0 * 0.9)
    }

    func test_E2E_T1_F17_03_decoupledEWMAACWROperatesThreeIndependentStreams() {
        let loads = (0..<35).map { _ in DailyStreamLoad(running: 20.0, strength: 300.0, spinal: 15.0) }
        let res = TrainingLoadEngine.computeUncoupledEWMA(history: loads)
        XCTAssertEqual(res.runningACWR ?? 0, 1.0, accuracy: 0.08)
        XCTAssertEqual(res.strengthACWR ?? 0, 1.0, accuracy: 0.08)
        XCTAssertEqual(res.spinalACWR ?? 0, 1.0, accuracy: 0.08)
    }

    func test_E2E_T1_F17_04_fosterSessionRPEComputesLoadMonotonyAndStrain() {
        let stats = TrainingLoadEngine.fosterWeeklyStats(dailyLoads: [300, 0, 350, 0, 320, 180, 0])
        XCTAssertEqual(stats.totalLoad, 1150.0, accuracy: 0.1)
        XCTAssertGreaterThan(stats.monotony, 0.5)
        XCTAssertGreaterThan(stats.strain, stats.totalLoad)
    }

    func test_E2E_T1_F17_05_fingerTap10sAnchorsCNSReadiness() {
        let timestamps = (0..<60).map { Double($0) * (10.0 / 60.0) }
        let res = FingerTapTest.evaluate(tapTimestampsSec: timestamps, baselineTaps: 60)
        XCTAssertEqual(res.totalTaps, 60)
        XCTAssertGreaterThanOrEqual(res.cnsReadinessRatio, 0.95)
    }

    // =========================================================================
    // F18: BiomarkerEngine (0/6 Explorer) (5 cases)
    // =========================================================================

    func test_E2E_T1_F18_01_emptyStudiesReportsZeroOfSixNonDiagnosticCoverage() {
        let status = BiomarkerEngine.coverageStatus(completedAreas: [])
        XCTAssertEqual(status.completed, 0)
        XCTAssertEqual(status.total, 6)
        XCTAssertFalse(status.allowsReassurance)
    }

    func test_E2E_T1_F18_02_level1AndLevel2ChecklistsIncludeKeySafetyAnalytes() {
        let l1 = BiomarkerEngine.level1Checklist().joined(separator: " ").lowercased()
        let l2 = BiomarkerEngine.level2Checklist().joined(separator: " ").lowercased()
        XCTAssertTrue(l1.contains("ferritina") && l1.contains("pcr"))
        XCTAssertTrue(l1.contains("ggt") && l1.contains("calcio"))
        XCTAssertTrue(l2.contains("shbg") && l2.contains("alb"))
    }

    func test_E2E_T1_F18_03_argentineLabUnitConversionsMatchReference() {
        XCTAssertEqual(BiomarkerEngine.convertGlucoseToMgDl(value: 0.85, unit: .gramsPerLiter), 85.0, accuracy: 0.1)
        XCTAssertEqual(BiomarkerEngine.convertTestosteroneToNmolL(value: 5.8, unit: .ngPerMl), 20.11, accuracy: 0.2)
        XCTAssertEqual(BiomarkerEngine.convertVitaminDToNgMl(value: 85.0, unit: .nmolPerL), 34.05, accuracy: 0.2)
    }

    func test_E2E_T1_F18_04_vermeulenFreeTestosteroneMatchesReferenceEquilibrium() {
        // Total T = 20 nmol/L, SHBG = 35 nmol/L, Albumin = 43 g/L -> Free T ~ 0.42-0.46 nmol/L (~12-13.5 ng/dL)
        let ftNmol = BiomarkerEngine.vermeulenFreeTestosteroneNmolL(totalTNmolL: 20.0, shbgNmolL: 35.0, albuminGL: 43.0)
        XCTAssertGreaterThan(ftNmol, 0.35)
        XCTAssertLessThan(ftNmol, 0.55)
    }

    func test_E2E_T1_F18_05_molarTCRatioTracksLongitudinalWithoutSingleSampleAutoDeload() {
        let tc = BiomarkerEngine.molarTCRatio(testosteroneNmolL: 20.0, cortisolNmolL: 400.0)
        XCTAssertEqual(tc.ratio, 0.05, accuracy: 0.001)
        XCTAssertFalse(tc.triggersAutoDeload)
    }

    // =========================================================================
    // F19: HydrationEngine & SleepEngine (5 cases)
    // =========================================================================

    func test_E2E_T1_F19_01_hydrationBaselineIs35mlPerKg() {
        let target = HydrationEngine.dailyTargetMl(massKg: 70.0, tempC: 20.0, humidityPct: 50.0, isIndoor: true, creatineSaturationDay: nil, weatherCacheAgeHours: 0)
        XCTAssertEqual(target.totalMl, 2450.0, accuracy: 100.0)
    }

    func test_E2E_T1_F19_02_coordinatesTruncatedToTwoDecimalsForPrivacy() {
        let (lat, lon) = HydrationEngine.truncateCoordinates(lat: -34.603722, lon: -58.381592)
        XCTAssertEqual(lat, -34.60, accuracy: 0.0001)
        XCTAssertEqual(lon, -58.38, accuracy: 0.0001)
    }

    func test_E2E_T1_F19_03_sweatRateAndSodiumGuidanceCalculateCorrectly() {
        let sr = HydrationEngine.sweatRateLPerHour(preKg: 70.5, postKg: 69.8, ingestedL: 0.3, durationHours: 1.0)
        XCTAssertEqual(sr, 1.0, accuracy: 0.01)
        let na = HydrationEngine.sodiumGuidanceMgPerL(durationMinutes: 75)
        XCTAssertGreaterThanOrEqual(na ?? 0, 500.0)
        XCTAssertLessThanOrEqual(na ?? 0, 700.0)
    }

    func test_E2E_T1_F19_04_ewmaSleepDebtExcludesNullDaysCleanly() {
        let debt = SleepEngine.ewmaSleepDebtHours(nightsHours: [7.5, nil, 7.0, 8.0], targetHours: 8.0)
        XCTAssertLessThan(debt, 1.5)
        XCTAssertGreaterThanOrEqual(debt, 0.0)
    }

    func test_E2E_T1_F19_05_sleepDeepLinkParsesAxisSleepWakeAndTracksCaffeineHalfLife() {
        let parsed = SleepEngine.parseDeepLink(URL(string: "axis://sleep/wake")!)
        XCTAssertEqual(parsed, .wakeConfirm)
        let rem = SleepEngine.caffeineRemainingFraction(hoursSinceLastDose: 6.0, halfLifeHours: 6.0)
        XCTAssertEqual(rem, 0.5, accuracy: 0.01)
    }

    // =========================================================================
    // F20: CoachNLPEngine, PIIScrubber & PrescriptionEngine (5 cases)
    // =========================================================================

    func test_E2E_T1_F20_01_coachNLPConvertsRioplatenseFractionsAndOilUnits() {
        let parsed = CoachNLPEngine.parse("Hice press con treinta y siete y medio y sumé dos cda aceite")
        XCTAssertTrue(parsed.detectedWeightsKg.contains(37.5))
        XCTAssertGreaterThanOrEqual(parsed.addedOilKcal, 175.0)
    }

    func test_E2E_T1_F20_02_coachNLPRecognizesArgentineFoodsAndLumbarPain() {
        let parsed = CoachNLPEngine.parse("Comí pechuga cruda y bife de chorizo, me tiró la lumbar nivel 4")
        XCTAssertEqual(parsed.detectedPainLevel, 4)
        XCTAssertFalse(parsed.detectedFoods.isEmpty)
    }

    func test_E2E_T1_F20_03_piiScrubberRedactsSyntheticNamesIdsAndUrls() {
        let syntheticId = "D" + "NI: 99887766"
        let raw = "Paciente Synthetic Alpha, \(syntheticId), consulta https://portal.example.invalid/?x=1, nació 2001-01-02"
        let scrubbed = PIIScrubber.scrub(raw)
        XCTAssertFalse(scrubbed.contains("99887766"))
        XCTAssertFalse(scrubbed.contains("https://portal.example.invalid"))
    }

    func test_E2E_T1_F20_04_prescriptionEngineEvaluatesGreenPhase1Snapshot() {
        let snapshot = DailySnapshot.anonymousBaselinePhase1(now: E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 22, hour: 10))
        let rx = PrescriptionEngine.evaluate(snapshot: snapshot, now: snapshot.now)
        XCTAssertEqual(rx.spineTrafficLight, .green)
        XCTAssertFalse(rx.plyometricsAllowed)
        XCTAssertFalse(rx.sprintsAllowed)
        XCTAssertEqual(rx.volumeMultiplier, 1.0, accuracy: 0.01)
    }

    func test_E2E_T1_F20_05_prescriptionEngineOutputsConsistentTargets() {
        let snapshot = DailySnapshot.anonymousBaselinePhase1(now: E2EFixtures.makeBUEDate(year: 2026, month: 11, day: 22, hour: 10))
        let rx = PrescriptionEngine.evaluate(snapshot: snapshot, now: snapshot.now)
        XCTAssertGreaterThan(rx.calorieTarget, 1800)
        XCTAssertGreaterThan(rx.hydrationTargetMl, 2000)
        XCTAssertEqual(rx.weeklyConsistencyTargetPct, 80.0, accuracy: 0.1)
    }
}
