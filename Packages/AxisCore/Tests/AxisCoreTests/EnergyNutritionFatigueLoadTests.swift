import Foundation
import XCTest
@testable import AxisCore

final class EnergyNutritionFatigueLoadTests: XCTestCase {
    func testBMRTransitionsAtAge19AndMinettiSlopeClamp() {
        let bmr17 = EnergyEngine.bmr(massKg: 70.0, heightCm: 171.0, ageYears: 17, sex: .male, method: .auto)
        XCTAssertEqual(bmr17.equationUsed, .schofieldHenry)
        XCTAssertGreaterThan(bmr17.kcalPerDay, 1800.0)

        let bmr19 = EnergyEngine.bmr(massKg: 70.0, heightCm: 171.0, ageYears: 19, sex: .male, method: .auto)
        XCTAssertEqual(bmr19.equationUsed, .mifflinStJeor)

        let katch = EnergyEngine.bmr(massKg: 70.0, heightCm: 171.0, ageYears: 17, sex: .male, bodyFatPct: 14.0, method: .katchMcArdle)
        XCTAssertEqual(katch.uncertaintyBandPct ?? 0, 3.5, accuracy: 0.01)

        let flat = EnergyEngine.minettiNetRunningCost(massKg: 70.0, segments: [RunSlopeSegment(distanceKm: 10.0, elevationDeltaM: 0.0)])
        XCTAssertEqual(flat, 602.29, accuracy: 1.0)

        let steepClamped = EnergyEngine.minettiNetRunningCost(massKg: 70.0, segments: [RunSlopeSegment(distanceKm: 0.01, elevationDeltaM: 25.0)])
        let exact045 = EnergyEngine.minettiNetRunningCost(massKg: 70.0, segments: [RunSlopeSegment(distanceKm: 0.01, elevationDeltaM: 4.5)])
        XCTAssertEqual(steepClamped, exact045, accuracy: 0.01)

        XCTAssertEqual(EnergyEngine.deduplicatePedometerSteps(totalDailySteps: 12_000, runStepsDuringIntervals: 15_000), 0)
        let eat = EnergyEngine.strengthEAT(durationMinutes: 50.0, workingSets: 16)
        XCTAssertGreaterThan(eat, 120.0)
        XCTAssertLessThan(eat, 280.0)
    }

    func testAdaptiveTDEEGatesOutliersAndHoldOut() {
        // Missing >2/7 days holds previous TDEE
        var sparseIntakes: [Double?] = Array(repeating: 2700.0, count: 21)
        for i in 0..<10 { sparseIntakes[i] = nil }
        let sparseRes = EnergyEngine.adaptiveTDEE(
            dailyIntakesKcal: sparseIntakes,
            dailyFastedWeightsKg: Array(repeating: 70.0, count: 21),
            holdOutActive: false,
            previousTDEE: 2650.0
        )
        XCTAssertEqual(sparseRes.recommendedTDEE ?? 0, 2650.0, accuracy: 0.01)

        // Single-day > 0.8 kg jump is trimmed as hydration outlier
        var weights: [Double?] = Array(repeating: 70.0, count: 21)
        weights[10] = 71.5
        let outlierRes = EnergyEngine.adaptiveTDEE(
            dailyIntakesKcal: Array(repeating: 2700.0, count: 21),
            dailyFastedWeightsKg: weights,
            holdOutActive: false,
            previousTDEE: 2650.0
        )
        XCTAssertEqual(outlierRes.validWeighInDays, 20)
        XCTAssertEqual(outlierRes.recommendedTDEE ?? 0, 2700.0, accuracy: 15.0)

        // Exact 4/7 weigh-in gate (12 of 21) with 1 single-day spike must keep all 12 valid weigh-ins
        let sparseSpikeWeights: [Double?] = [70.0, 75.0] + Array(repeating: 70.0, count: 11) + Array(repeating: nil, count: 8)
        let sparseSpikeRes = EnergyEngine.adaptiveTDEE(
            dailyIntakesKcal: Array(repeating: 2700.0, count: 21),
            dailyFastedWeightsKg: sparseSpikeWeights,
            holdOutActive: false,
            previousTDEE: 2650.0
        )
        XCTAssertEqual(sparseSpikeRes.validWeighInDays, 12)
        XCTAssertNotNil(sparseSpikeRes.rawEstimatedTDEE)

        // Nil-gap rate-of-change: -1.0 kg over 5 days (-0.2 kg/day) must NOT be rejected
        let nilGapWeights: [Double?] = [70.0, nil, nil, nil, nil] + Array(repeating: 69.0, count: 16)
        let nilGapRes = EnergyEngine.adaptiveTDEE(
            dailyIntakesKcal: Array(repeating: 2700.0, count: 21),
            dailyFastedWeightsKg: nilGapWeights,
            holdOutActive: false,
            previousTDEE: 2200.0
        )
        XCTAssertEqual(nilGapRes.validWeighInDays, 17)
        // Step clamp strictly bounded to ±75 kcal
        XCTAssertEqual(nilGapRes.recommendedTDEE ?? 0, 2275.0, accuracy: 0.01)

        // Persistent 2-day step change recovers cleanly
        let stepWeights: [Double?] = Array(repeating: 70.0, count: 10) + Array(repeating: 72.0, count: 11)
        let stepRes = EnergyEngine.adaptiveTDEE(
            dailyIntakesKcal: Array(repeating: 2700.0, count: 21),
            dailyFastedWeightsKg: stepWeights,
            holdOutActive: false,
            previousTDEE: 2700.0
        )
        XCTAssertEqual(stepRes.validWeighInDays, 21)
    }

    func testNutritionValidatorAndThreeStateMicronutrients() {
        XCTAssertEqual(NutritionValidator.convertRawCooked(grams: 100.0, factor: 2.8, toCooked: true), 280.0, accuracy: 0.01)
        XCTAssertEqual(NutritionValidator.convertRawCooked(grams: 280.0, factor: 2.8, toCooked: false), 100.0, accuracy: 0.01)

        XCTAssertFalse(NutritionValidator.validateOpenFoodFactsItem(kcal100g: 1674, protein100g: 10, carbs100g: 80, fat100g: 4).isValid)
        XCTAssertFalse(NutritionValidator.validateOpenFoodFactsItem(kcal100g: 500, protein100g: 40, carbs100g: 40, fat100g: 30).isValid)
        XCTAssertTrue(NutritionValidator.validateOpenFoodFactsItem(kcal100g: 280, protein100g: 10, carbs100g: 45, fat100g: 3, fiber100g: 10).isValid)

        let m1 = MealLogSnapshot(id: "1", logicalDate: "2026-11-22", foodName: "Pollo", kcal100g: 120, protein100g: 23, carbs100g: 0, fat100g: 2.6, vitDUg: nil, weightGrams: 500, state: .raw, trustBadge: .argenfoods)
        let m2 = MealLogSnapshot(id: "2", logicalDate: "2026-11-22", foodName: "Huevo", kcal100g: 150, protein100g: 12, carbs100g: 1, fat100g: 11, vitDUg: 2.0, weightGrams: 100, state: .raw, trustBadge: .usdaCurated)
        let coverage = NutritionValidator.micronutrientCoverage(meals: [m1, m2])
        XCTAssertLessThan(coverage["vit_d"]?.coverageFraction ?? 1.0, 0.60)
        XCTAssertEqual(coverage["vit_d"]?.shouldWarnDeficiency, false)
    }

    func testFatigueTrainingLoadAndFingerTap() {
        let t90 = FatigueEngine.localRecoveryRemaining(initialFatigue: 100.0, hoursElapsed: 21.0, t90Hours: 21.0)
        XCTAssertEqual(t90, 10.0, accuracy: 0.1)

        let doms0 = FatigueEngine.localRecoveryRemaining(initialFatigue: 30.0, hoursElapsed: 0.0, t90Hours: 26.0, eccentricAmplitude: 50.0, eccentricPeakHours: 30.0)
        let doms30 = FatigueEngine.localRecoveryRemaining(initialFatigue: 30.0, hoursElapsed: 30.0, t90Hours: 26.0, eccentricAmplitude: 50.0, eccentricPeakHours: 30.0)
        XCTAssertGreaterThan(doms30, doms0)

        let days28 = (0..<28).map { _ in DailyStreamLoad(running: 10, strength: 100, spinal: 5) }
        let cold = TrainingLoadEngine.computeUncoupledEWMA(history: days28)
        XCTAssertTrue(cold.isCalibratingBaseline)
        XCTAssertNil(cold.strengthACWR)

        var days35 = days28
        days35.append(contentsOf: (0..<7).map { _ in DailyStreamLoad(running: 10, strength: 200, spinal: 5) })
        let warm = TrainingLoadEngine.computeUncoupledEWMA(history: days35)
        XCTAssertFalse(warm.isCalibratingBaseline)
        XCTAssertGreaterThan(warm.strengthACWR ?? 0, 1.8)
        XCTAssertEqual(warm.runningACWR ?? 0, 1.0, accuracy: 0.05)

        let foster = TrainingLoadEngine.fosterWeeklyStats(dailyLoads: [300, 0, 350, 0, 320, 180, 0])
        XCTAssertEqual(foster.totalLoad, 1150.0, accuracy: 0.01)
        XCTAssertGreaterThan(foster.monotony, 0.5)

        let firstTaps: [Double] = (0..<30).map { Double($0) * 0.14 }
        let secondTaps: [Double] = (0..<20).map { 5.0 + Double($0) * 0.24 }
        let taps = firstTaps + secondTaps
        let tapResult = FingerTapTest.evaluate(tapTimestampsSec: taps, baselineTaps: 60)
        XCTAssertEqual(tapResult.totalTaps, 50)
        XCTAssertEqual(tapResult.firstHalfTaps, 30)
        XCTAssertEqual(tapResult.secondHalfTaps, 20)
        XCTAssertGreaterThan(tapResult.fatigueDropOffPct, 30.0)
    }
}
