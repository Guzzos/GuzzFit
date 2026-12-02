import Foundation
import XCTest
@testable import AxisCore

final class PlausibilityAndDerivedTests: XCTestCase {
    func testWeightPlausibilityRejects10KgIn24Hours() {
        let now = Date()
        let yesterday = now.addingTimeInterval(-12 * 3600)
        let history = [
            MeasurementEvent(logicalDate: "2026-11-24", recordedAtMs: Int64(yesterday.timeIntervalSince1970 * 1000), kind: .weightKg, value: 70.0, unit: "kg")
        ]
        let verdict = PlausibilityEngine.evaluateWeight(newKg: 80.0, at: now, history: history)
        guard case let .reject(reason) = verdict else {
            return XCTFail("Expected .reject for +10 kg in 12h, got \(verdict)")
        }
        XCTAssertTrue(reason.contains("24 h"))
    }

    func testWeightPlausibilityConfirms10KgIn30Days() {
        let now = Date()
        let monthAgo = now.addingTimeInterval(-30 * 86400)
        let history = [
            MeasurementEvent(logicalDate: "2026-10-26", recordedAtMs: Int64(monthAgo.timeIntervalSince1970 * 1000), kind: .weightKg, value: 70.0, unit: "kg")
        ]
        let verdict = PlausibilityEngine.evaluateWeight(newKg: 80.0, at: now, history: history)
        guard case .confirm = verdict else {
            return XCTFail("Expected .confirm for +10 kg in 30 days, got \(verdict)")
        }
    }

    func testHeightAllowsModestGrowthAt17AndRejectsDrop() {
        let now = Date()
        let history = [
            MeasurementEvent(logicalDate: "2026-10-01", recordedAtMs: Int64(now.addingTimeInterval(-45 * 86400).timeIntervalSince1970 * 1000), kind: .heightCm, value: 171.0, unit: "cm")
        ]
        XCTAssertEqual(PlausibilityEngine.evaluateHeight(newCm: 172.0, ageYears: 17, history: history), .accept)
        guard case .reject = PlausibilityEngine.evaluateHeight(newCm: 169.0, ageYears: 17, history: history) else {
            return XCTFail("Expected height drop > 1cm to be rejected")
        }
    }

    func testDerivedStateZeroDataDefaultsToNilCompositionAndUnratedCapabilities() {
        let state = DerivedStateEngine.derive(
            profile: AthleteBaselineProfile(),
            events: DerivedEventLog(),
            now: Date()
        )
        XCTAssertNil(state.bodyComposition)
        XCTAssertNil(state.naturalCeiling)
        XCTAssertTrue(state.capabilities.allSatisfy { $0.scorePct == nil && $0.measuredLabel == "Sin evaluar" })
        XCTAssertFalse(state.todayActions.isEmpty)
    }

    func testDerivedStateCascadesMeasuresToFFMIAndRegionalHydration() {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let events = DerivedEventLog(
            measurements: [
                MeasurementEvent(logicalDate: "2026-11-25", recordedAtMs: nowMs, kind: .weightKg, value: 70.0, unit: "kg"),
                MeasurementEvent(logicalDate: "2026-11-25", recordedAtMs: nowMs, kind: .heightCm, value: 171.0, unit: "cm"),
                MeasurementEvent(logicalDate: "2026-11-25", recordedAtMs: nowMs, kind: .waistCm, value: 76.0, unit: "cm"),
                MeasurementEvent(logicalDate: "2026-11-25", recordedAtMs: nowMs, kind: .neckCm, value: 37.0, unit: "cm"),
                MeasurementEvent(logicalDate: "2026-11-25", recordedAtMs: nowMs, kind: .wristCm, value: 16.5, unit: "cm"),
                MeasurementEvent(logicalDate: "2026-11-25", recordedAtMs: nowMs, kind: .ankleCm, value: 21.5, unit: "cm"),
            ],
            sleepNightsHours: [6.0, 6.2]
        )
        let mendozaProfile = AthleteBaselineProfile(goal: AthleteGoalInput(sex: .male, province: .mendoza, objective: .leanMuscleStages))
        let state = DerivedStateEngine.derive(profile: mendozaProfile, events: events, now: Date())

        XCTAssertNotNil(state.bodyComposition)
        XCTAssertNotNil(state.naturalCeiling)
        XCTAssertNotNil(state.goalPlan)
        XCTAssertGreaterThanOrEqual(state.nutritionTargets.fatMinFloorG, 63.0)
        XCTAssertTrue(state.nutritionTargets.climateNote.contains("Mendoza"))
        XCTAssertEqual(state.capabilities.first(where: { $0.axis == .hypertrophy })?.scorePct != nil, true)
    }

    func testVolumetricCoachParsesTaperDimensionsAndPercentages() {
        let res = CoachNLPEngine.parseVolumetric(
            "taper 15x10x5 cm: 50% arroz, 35% pollo, 15% ensalada",
            province: .sanLuis
        )
        XCTAssertEqual(res.totalVolumeCm3, 585.0, accuracy: 2.0)
        XCTAssertEqual(res.estimatedItems.count, 3)
        XCTAssertEqual(res.errorMarginPct, 12)
        XCTAssertTrue(res.requiresUserConfirmation)
    }

    func testUserDatabaseV2RecordsEventsSleepAndContainers() throws {
        let path = FileManager.default.temporaryDirectory
            .appendingPathComponent("guzzfit_v2_\(UUID().uuidString).sqlite").path
        let db = try UserDatabase(path: path)
        try db.recordMeasurementEvent(MeasurementEvent(logicalDate: "2026-11-25", kind: .weightKg, value: 70.0, unit: "kg"))
        try db.recordSleepSession(SleepSessionRecord(logicalDate: "2026-11-25", bedMs: 1_000_000, wakeMs: 29_800_000, source: "manual", isNap: false))
        try db.saveUserContainer(UserContainerRecord(id: "vaso", name: "Mi Vaso", volumeMl: 300, calibrated: true))

        XCTAssertEqual(try db.fetchMeasurementEvents(kind: .weightKg).count, 1)
        XCTAssertEqual(try db.fetchSleepSessions().count, 1)
        XCTAssertEqual(try db.fetchUserContainers().first?.volumeMl, 300)
    }

    func testDynamicAgeFromBirthDateTransitionsAtBirthday() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = LogicalClock.buenosAiresTimeZone
        let dayBefore19 = cal.date(from: DateComponents(year: 2024, month: 5, day: 14, hour: 12))!
        let on19thBirthday = cal.date(from: DateComponents(year: 2024, month: 5, day: 15, hour: 12))!

        let profile = AthleteBaselineProfile(ageYears: 17, birthDateISO: "2005-05-15")
        let events = DerivedEventLog(sleepNightsHours: [8.0])

        let before = DerivedStateEngine.derive(profile: profile, events: events, now: dayBefore19)
        let after = DerivedStateEngine.derive(profile: profile, events: events, now: on19thBirthday)

        XCTAssertEqual(before.resolvedAgeYears, 18)
        XCTAssertEqual(after.resolvedAgeYears, 19)
        // Before 19: target sleep is 8.5h -> 8.0h night leaves 0.15h EWMA debt; at 19: target is 8.0h -> 0.0h debt
        XCTAssertGreaterThan(before.sleep.ewmaDebtHours, 0.1)
        XCTAssertEqual(after.sleep.ewmaDebtHours, 0.0, accuracy: 0.001)
        // BMR method switches from Schofield/Henry (< 19) to Mifflin-St Jeor (>= 19)
        XCTAssertNotEqual(before.nutritionTargets.tdeeKcal, after.nutritionTargets.tdeeKcal)
    }

    func testGoalEngineUsesHenryHeightAwareBMRAndActivityLevel() {
        let shortTargets = GoalEngine.nutritionTargets(
            weightKg: 70.0, heightCm: 165.0, ageYears: 17, sex: .male, province: .sanLuis,
            stagePlan: nil, weatherTempC: nil, weatherHumidityPct: nil, isIndoor: false,
            creatineSaturationDay: nil, activityFactor: ActivityLevel.moderate.multiplier
        )
        let tallTargets = GoalEngine.nutritionTargets(
            weightKg: 70.0, heightCm: 185.0, ageYears: 17, sex: .male, province: .sanLuis,
            stagePlan: nil, weatherTempC: nil, weatherHumidityPct: nil, isIndoor: false,
            creatineSaturationDay: nil, activityFactor: ActivityLevel.moderate.multiplier
        )
        XCTAssertGreaterThan(tallTargets.tdeeKcal, shortTargets.tdeeKcal)

        let activeTargets = GoalEngine.nutritionTargets(
            weightKg: 70.0, heightCm: 171.0, ageYears: 17, sex: .male, province: .sanLuis,
            stagePlan: nil, weatherTempC: nil, weatherHumidityPct: nil, isIndoor: false,
            creatineSaturationDay: nil, activityFactor: ActivityLevel.active.multiplier
        )
        let sedentaryTargets = GoalEngine.nutritionTargets(
            weightKg: 70.0, heightCm: 171.0, ageYears: 17, sex: .male, province: .sanLuis,
            stagePlan: nil, weatherTempC: nil, weatherHumidityPct: nil, isIndoor: false,
            creatineSaturationDay: nil, activityFactor: ActivityLevel.sedentary.multiplier
        )
        XCTAssertGreaterThan(activeTargets.targetKcal, sedentaryTargets.targetKcal)
    }

    func testHipsTargetBodyFatEnduranceAndCaffeineCascadeCorrectly() {
        let bfFemale = GoalEngine.usNavyBodyFatPct(sex: .female, heightCm: 165.0, waistCm: 72.0, neckCm: 33.0, hipsCm: 96.0)
        XCTAssertNotNil(bfFemale)

        let cutPlan = GoalEngine.buildStagePlan(
            weightKg: 80.0,
            bodyFatPct: 20.0,
            ceiling: nil,
            goal: AthleteGoalInput(sex: .male, province: .sanLuis, objective: .fatLossClean, targetBodyFatPct: 12.0),
            ageYears: 17
        )
        XCTAssertNotNil(cutPlan)
        XCTAssertGreaterThan(cutPlan?.estimatedWeeksForStage ?? 0, 10)

        let state = DerivedStateEngine.derive(
            profile: AthleteBaselineProfile(),
            events: DerivedEventLog(sleepNightsHours: [5.5, 5.5], enduranceMinutes7d: 90.0, lastCaffeineHoursAgo: 2.0),
            now: Date()
        )
        let enduranceScore = state.capabilities.first(where: { $0.axis == .endurance })?.scorePct
        XCTAssertNotNil(enduranceScore)
        XCTAssertFalse(state.sleep.napRecommended)
    }

    func testAutoActivityAutoTargetBFAndNewSignals() {
        let low = DerivedStateEngine.derive(
            profile: AthleteBaselineProfile(goal: AthleteGoalInput(sex: .male, province: .sanLuis, objective: .leanMuscleStages)),
            events: DerivedEventLog(strengthSessions7d: 0, workingSets7d: 0),
            now: Date()
        )
        let high = DerivedStateEngine.derive(
            profile: AthleteBaselineProfile(goal: AthleteGoalInput(sex: .male, province: .sanLuis, objective: .fatLossClean)),
            events: DerivedEventLog(
                measurements: [
                    MeasurementEvent(logicalDate: "2026-11-26", kind: .weightKg, value: 78.0, unit: "kg"),
                    MeasurementEvent(logicalDate: "2026-11-26", kind: .heightCm, value: 175.0, unit: "cm"),
                    MeasurementEvent(logicalDate: "2026-11-26", kind: .waistCm, value: 84.0, unit: "cm"),
                    MeasurementEvent(logicalDate: "2026-11-26", kind: .neckCm, value: 38.0, unit: "cm"),
                    MeasurementEvent(logicalDate: "2026-11-26", kind: .shouldersCm, value: 118.0, unit: "cm"),
                    MeasurementEvent(logicalDate: "2026-11-26", kind: .restingHrBpm, value: 54.0, unit: "bpm"),
                ],
                enduranceMinutes7d: 140.0,
                strengthSessions7d: 4,
                workingSets7d: 48,
                avgDailySteps7d: 9500
            ),
            now: Date()
        )
        XCTAssertGreaterThan(high.computedActivityFactor, low.computedActivityFactor)
        XCTAssertLessThan(high.autoTargetBodyFatPct, low.autoTargetBodyFatPct)
        XCTAssertNotNil(high.estimatedVO2Max)
        XCTAssertNotNil(high.shoulderWaistRatio)
        XCTAssertEqual(high.trainingEmphasisSets["shoulders"], 2)
    }

    func testUserDatabaseFetchAllMealsAndWorkoutsReturnsMultiDayHistory() throws {
        let path = FileManager.default.temporaryDirectory
            .appendingPathComponent("guzzfit_hist_\(UUID().uuidString).sqlite").path
        let db = try UserDatabase(path: path)
        try db.logMealSnapshot(MealLogSnapshot(logicalDate: "2026-11-24", foodName: "Pollo", kcal100g: 165, protein100g: 31, carbs100g: 0, fat100g: 3.6, weightGrams: 150, state: .cooked, trustBadge: .argenfoods))
        try db.logMealSnapshot(MealLogSnapshot(logicalDate: "2026-11-25", foodName: "Arroz", kcal100g: 130, protein100g: 2.7, carbs100g: 28.2, fat100g: 0.3, weightGrams: 200, state: .cooked, trustBadge: .argenfoods))
        try db.logWorkoutSet(WorkoutSetLog(sessionId: "s1", logicalDate: "2026-11-24", exerciseId: "bulgarian_split_squat", exerciseName: "Sentadilla Búlgara", weightKg: 10, reps: 10, rir: 2))
        try db.logWorkoutSet(WorkoutSetLog(sessionId: "s2", logicalDate: "2026-11-25", exerciseId: "remo_1_mano_apoyado", exerciseName: "Remo 1 Mano", weightKg: 12.5, reps: 10, rir: 2))

        XCTAssertEqual(try db.fetchAllMealLogs().count, 2)
        XCTAssertEqual(try db.fetchAllWorkoutSets().count, 2)
    }

    func testControlCadencesComputeIntervalsAndOverdueReminders() {
        let now = Date()
        let twentyDaysAgoMs = Int64(now.addingTimeInterval(-20 * 86400).timeIntervalSince1970 * 1000)
        let state = DerivedStateEngine.derive(
            profile: AthleteBaselineProfile(),
            events: DerivedEventLog(
                measurements: [
                    MeasurementEvent(logicalDate: "2026-11-06", recordedAtMs: twentyDaysAgoMs, kind: .weightKg, value: 70.0, unit: "kg"),
                    MeasurementEvent(logicalDate: "2026-11-06", recordedAtMs: twentyDaysAgoMs, kind: .waistCm, value: 76.0, unit: "cm"),
                ],
                vitDNgMl: 22.0,
                lastMedicalCheckupMs: twentyDaysAgoMs
            ),
            now: now
        )
        XCTAssertEqual(state.controlCadences.count, 4)
        XCTAssertEqual(state.controlCadences.first(where: { $0.id == "weight" })?.recommendedIntervalDays, 14)
        XCTAssertTrue(state.controlCadences.first(where: { $0.id == "weight" })?.isDue ?? false)
        XCTAssertTrue(state.controlCadences.first(where: { $0.id == "measures" })?.isDue ?? false)
        XCTAssertEqual(state.controlCadences.first(where: { $0.id == "perf" })?.recommendedIntervalDays, 42)
        XCTAssertEqual(state.controlCadences.first(where: { $0.id == "medical" })?.recommendedIntervalDays, 180)
        XCTAssertFalse(state.controlCadences.first(where: { $0.id == "medical" })?.isDue ?? true)
    }
}
