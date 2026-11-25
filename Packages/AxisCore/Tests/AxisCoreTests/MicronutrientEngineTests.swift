import Foundation
import XCTest
@testable import AxisCore

final class MicronutrientEngineTests: XCTestCase {
    func testTargetsAdaptToAgeSexAndCardioSweat() {
        let teenMale = MicronutrientEngine.targets(ageYears: 17, sex: .male, weightKg: 70, cardioMinutesToday: 0)
        let adultMale = MicronutrientEngine.targets(ageYears: 25, sex: .male, weightKg: 75, cardioMinutesToday: 45)
        let teenFemale = MicronutrientEngine.targets(ageYears: 17, sex: .female, weightKg: 58, cardioMinutesToday: 0)

        XCTAssertEqual(teenMale.calciumMg, 1300.0)
        XCTAssertEqual(adultMale.calciumMg, 1000.0)
        XCTAssertEqual(teenMale.phosphorusMg, 1250.0)
        XCTAssertEqual(adultMale.phosphorusMg, 700.0)
        XCTAssertEqual(teenMale.magnesiumMg, 410.0)
        XCTAssertEqual(teenFemale.ironMg, 15.0)
        XCTAssertEqual(adultMale.sodiumTargetMg, 2000.0 + 45.0 * 12.0)
    }

    func testNullMicronutrientsDoNotTriggerFalseDeficiencies() {
        let mealWithNulls = MealLogSnapshot(
            logicalDate: "2026-11-25",
            foodName: "Comida sin micros",
            kcal100g: 250,
            protein100g: 22,
            carbs100g: 20,
            fat100g: 9,
            weightGrams: 300,
            state: .cooked,
            trustBadge: .userCustom
        )
        let intake = MicronutrientEngine.aggregate(meals: [mealWithNulls])
        XCTAssertEqual(intake.coveragePct(for: "magnesium"), 0.0)
        XCTAssertNil(intake.sodiumPotassiumRatio)

        let targets = MicronutrientEngine.targets(ageYears: 17, sex: .male, weightKg: 70)
        let macros = GoalEngine.nutritionTargets(
            weightKg: 70, heightCm: 171, ageYears: 17, sex: .male,
            province: .sanLuis, stagePlan: nil, weatherTempC: nil,
            weatherHumidityPct: nil, isIndoor: true, creatineSaturationDay: nil
        )
        let signals = MicronutrientEngine.evaluatePhysiologicalSignals(
            intake: intake,
            targets: targets,
            macroTargets: macros,
            waterMl: 2000,
            sleepHours: 8.0,
            lastCaffeineHoursAgo: 10.0,
            cardioMinutesToday: 0
        )
        XCTAssertEqual(signals.sleepCnsVerdict, .optimal)
    }

    func testCoveredLowMagnesiumAndOmega3ProduceActionableWatchSignals() {
        let meal = MealLogSnapshot(
            logicalDate: "2026-11-25",
            foodName: "Arroz y pollo",
            kcal100g: 150,
            protein100g: 25,
            carbs100g: 15,
            fat100g: 2,
            fiber100g: 1,
            magnesiumMg: 15,
            omega3G: 0.05,
            vitCMg: 0,
            vitB6Mg: 0.1,
            weightGrams: 400,
            state: .cooked,
            trustBadge: .usdaCurated
        )
        let intake = MicronutrientEngine.aggregate(meals: [meal])
        XCTAssertEqual(intake.coveragePct(for: "magnesium"), 100.0, accuracy: 0.1)
        XCTAssertEqual(intake.coveragePct(for: "omega3"), 100.0, accuracy: 0.1)

        let targets = MicronutrientEngine.targets(ageYears: 17, sex: .male, weightKg: 70)
        let macros = GoalEngine.nutritionTargets(
            weightKg: 70, heightCm: 171, ageYears: 17, sex: .male,
            province: .sanLuis, stagePlan: nil, weatherTempC: nil,
            weatherHumidityPct: nil, isIndoor: true, creatineSaturationDay: nil
        )
        let signals = MicronutrientEngine.evaluatePhysiologicalSignals(
            intake: intake,
            targets: targets,
            macroTargets: macros,
            waterMl: 2000,
            sleepHours: 8.0,
            lastCaffeineHoursAgo: 10.0,
            cardioMinutesToday: 0
        )
        XCTAssertEqual(signals.sleepCnsVerdict, .watch)
        XCTAssertEqual(signals.muscleRecoveryVerdict, .watch)
    }

    func testUserDatabaseV3PersistsExtendedMicronutrients() throws {
        let path = FileManager.default.temporaryDirectory
            .appendingPathComponent("axis_micro_v3_\(UUID().uuidString).sqlite")
            .path
        let db = try UserDatabase(path: path)
        let diag = try db.diagnostics()
        XCTAssertEqual(diag.userVersion, 3)

        let snap = MealLogSnapshot(
            id: "v3-meal",
            logicalDate: "2026-11-25",
            foodName: "Salmón con kiwi",
            kcal100g: 180,
            protein100g: 20,
            carbs100g: 5,
            fat100g: 9,
            vitCMg: 42.0,
            vitB6Mg: 0.65,
            phosphorusMg: 210.0,
            cholesterolMg: 55.0,
            weightGrams: 150,
            state: .cooked,
            trustBadge: .usdaCurated
        )
        try db.logMealSnapshot(snap)
        let fetched = try db.fetchMealLogs(logicalDate: "2026-11-25")
        XCTAssertEqual(fetched.count, 1)
        XCTAssertEqual(fetched[0].vitCMg ?? 0, 42.0, accuracy: 0.01)
        XCTAssertEqual(fetched[0].vitB6Mg ?? 0, 0.65, accuracy: 0.01)
        XCTAssertEqual(fetched[0].phosphorusMg ?? 0, 210.0, accuracy: 0.01)
        XCTAssertEqual(fetched[0].cholesterolMg ?? 0, 55.0, accuracy: 0.01)
    }
}
