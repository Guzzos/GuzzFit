import Foundation
import XCTest
@testable import AxisCore

final class BiomarkerHydrationSleepNLPTests: XCTestCase {
    func testBiomarkerCoverageConversionsVermeulenAndAudits() {
        let zero = BiomarkerEngine.coverageStatus(completedAreas: [], fatigueWeeks: 3)
        XCTAssertEqual(zero.completed, 0)
        XCTAssertFalse(zero.allowsReassurance)
        XCTAssertTrue(zero.suggestsMedicalWorkup)

        let full = BiomarkerEngine.coverageStatus(completedAreas: Set(BiomarkerArea.allCases), fatigueWeeks: 3)
        XCTAssertEqual(full.completed, 6)
        XCTAssertTrue(full.allowsReassurance)
        XCTAssertFalse(full.suggestsMedicalWorkup)

        XCTAssertEqual(BiomarkerEngine.convertGlucoseToMgDl(value: 0.85, unit: .gramsPerLiter), 85.0, accuracy: 0.01)
        XCTAssertEqual(BiomarkerEngine.convertTestosteroneToNmolL(value: 5.8, unit: .ngPerMl), 20.11, accuracy: 0.1)
        XCTAssertEqual(BiomarkerEngine.convertVitaminDToNgMl(value: 85.0, unit: .nmolPerL), 34.05, accuracy: 0.1)
        XCTAssertEqual(BiomarkerEngine.convertCortisolToNmolL(value: 15.0, unit: .ugPerDl), 413.85, accuracy: 0.1)
        XCTAssertEqual(BiomarkerEngine.convertVitaminB12ToPmolL(value: 400.0, unit: .pgPerMl), 295.12, accuracy: 0.1)

        let ftDefault = BiomarkerEngine.vermeulenFreeTestosterone(totalTNmolL: 20.0, shbgNmolL: 35.0, albuminGL: nil)
        XCTAssertTrue(ftDefault.usedDefaultAlbumin)
        XCTAssertEqual(ftDefault.freeTNmolL, 0.415, accuracy: 0.02)

        XCTAssertFalse(BiomarkerEngine.validatePlausibility(analyte: .testosteroneTotal, value: 5.8, unitLabel: "ng/dL").isPlausible)
        XCTAssertFalse(BiomarkerEngine.validatePlausibility(analyte: .testosteroneTotal, value: -5.0, unitLabel: "nmol/L").isPlausible)
        XCTAssertFalse(BiomarkerEngine.validatePlausibility(analyte: .testosteroneTotal, value: 500.0, unitLabel: "nmol/L").isPlausible)
        XCTAssertTrue(BiomarkerEngine.validatePlausibility(analyte: .testosteroneTotal, value: 20.0, unitLabel: "nmol/L").isPlausible)
        XCTAssertFalse(BiomarkerEngine.validatePlausibility(analyte: .glucose, value: -10.0, unitLabel: "mg/dL").isPlausible)
        XCTAssertFalse(BiomarkerEngine.validatePlausibility(analyte: .cortisol, value: -1.0, unitLabel: "nmol/L").isPlausible)
        XCTAssertTrue(BiomarkerEngine.auditFerritinContext(ferritinNgMl: 95.0, hasPCRorESR: false).requiresInflammationMarker)
        XCTAssertFalse(BiomarkerEngine.auditPreDrawCompliance(hoursSinceLastHardSession: 24, fastingHours: 10, drawHour24: 8).isCompliant)
        XCTAssertTrue(BiomarkerEngine.auditPreDrawCompliance(hoursSinceLastHardSession: 48, fastingHours: 10, drawHour24: 8).isCompliant)
    }

    func testHydrationAndSleepEngines() {
        let (lat, lon) = HydrationEngine.truncateCoordinates(lat: -34.6099, lon: -58.3899)
        XCTAssertEqual(lat, -34.60, accuracy: 0.0001)
        XCTAssertEqual(lon, -58.38, accuracy: 0.0001)

        // IEEE-754 under-truncation regression (0.29 * 100.0 = 28.999999999999996)
        let (posLat, posLon) = HydrationEngine.truncateCoordinates(lat: 0.29, lon: 12.34)
        XCTAssertEqual(posLat, 0.29, accuracy: 0.00001)
        XCTAssertEqual(posLon, 12.34, accuracy: 0.00001)
        let (negLat, negLon) = HydrationEngine.truncateCoordinates(lat: -0.29, lon: -34.603722)
        XCTAssertEqual(negLat, -0.29, accuracy: 0.00001)
        XCTAssertEqual(negLon, -34.60, accuracy: 0.00001)

        let hot = HydrationEngine.dailyTargetMl(massKg: 70.0, tempC: 35.0, humidityPct: 70.0, isIndoor: false, creatineSaturationDay: 14, weatherCacheAgeHours: 1.0)
        XCTAssertGreaterThan(hot.heatModifierMl, 0.0)
        XCTAssertEqual(hot.creatineBonusMl, 375.0, accuracy: 0.01)

        let expired = HydrationEngine.dailyTargetMl(massKg: 70.0, tempC: 35.0, humidityPct: 70.0, isIndoor: false, creatineSaturationDay: 29, weatherCacheAgeHours: 6.5)
        XCTAssertTrue(expired.usedFallbackWeather)
        XCTAssertEqual(expired.heatModifierMl, 0.0, accuracy: 0.01)
        XCTAssertEqual(expired.creatineBonusMl, 0.0, accuracy: 0.01)

        XCTAssertNil(HydrationEngine.sodiumGuidanceMgPerL(durationMinutes: 60))
        XCTAssertEqual(HydrationEngine.sodiumGuidanceMgPerL(durationMinutes: 61), 600.0)

        let debt11 = SleepEngine.ewmaSleepDebtHours(nightsHours: [6.0, 6.0, 6.0, nil, 11.0], targetHours: 8.0)
        let debt95 = SleepEngine.ewmaSleepDebtHours(nightsHours: [6.0, 6.0, 6.0, nil, 9.5], targetHours: 8.0)
        XCTAssertEqual(debt11, debt95, accuracy: 0.001)
        XCTAssertEqual(SleepEngine.parseDeepLink(URL(string: "axis://sleep/wake")!), .wakeConfirm)
        XCTAssertNil(SleepEngine.parseDeepLink(URL(string: "axis://other/route")!))
        XCTAssertEqual(SleepEngine.caffeineRemainingFraction(hoursSinceLastDose: 12.0, halfLifeHours: 6.0), 0.25, accuracy: 0.001)
    }

    func testCoachNLPPiiScrubberAndPrescriptionEngine() {
        let p1 = CoachNLPEngine.parse("Hice treinta y siete y medio en press, sumé 1 cdita aceite y mate a las 18")
        XCTAssertEqual(p1.detectedWeightsKg, [37.5])
        XCTAssertEqual(p1.addedOilKcal, 45.0, accuracy: 0.01)
        XCTAssertEqual(p1.detectedCaffeineHour, 18)
        XCTAssertTrue(p1.requiresUserConfirmation)

        // HH:MM time and X/10 pain must not leak into detectedWeightsKg; "tomate" must not match "mate"
        let pTime = CoachNLPEngine.parse("Tome mate a las 19:30 y dormi bien")
        XCTAssertEqual(pTime.detectedCaffeineHour, 19)
        XCTAssertEqual(pTime.detectedWeightsKg, [])
        XCTAssertTrue(pTime.detectedFoods.contains("mate"))

        let pPain = CoachNLPEngine.parse("Comi ensalada de tomate y me tiro dolor lumbar 3/10")
        XCTAssertEqual(pPain.detectedPainLevel, 3)
        XCTAssertEqual(pPain.detectedWeightsKg, [])
        XCTAssertFalse(pPain.detectedFoods.contains("mate"))

        let uidParam = "study" + "_iuid=" + "1.2." + "840.99.1.2"
        let raw = "Paciente Synthetic Demo, CU" + "IL: 20-99887766-3, archivo /ho" + "me/demo/study.pdf, https://example.invalid/a?\(uidParam), press treinta y siete y medio, dolor lumbar 3"
        let clean = PIIScrubber.scrub(raw)
        XCTAssertFalse(clean.contains("Synthetic Demo"))
        XCTAssertFalse(clean.contains("99887766"))
        XCTAssertFalse(clean.contains("/ho" + "me/demo"))
        XCTAssertFalse(clean.contains("example.invalid"))
        XCTAssertFalse(clean.contains("1.2." + "840"))

        // Colon separator & dictated lowercase name redaction while preserving workout tokens
        let colonClean = PIIScrubber.scrub("Paciente: Juan Perez, hoy hice press con 37.5 kg, dolor lumbar nivel 4, mate a las 19")
        XCTAssertFalse(colonClean.contains("Juan Perez"))
        XCTAssertTrue(colonClean.contains("37.5 kg"))
        XCTAssertTrue(colonClean.contains("nivel 4"))
        XCTAssertTrue(colonClean.contains("mate a las 19"))

        let lowerClean = PIIScrubber.scrub("paciente juan perez, hice 37.5 kg, dolor lumbar nivel 4, mate a las 19")
        XCTAssertFalse(lowerClean.lowercased().contains("juan perez"))
        XCTAssertTrue(lowerClean.contains("37.5 kg"))
        XCTAssertTrue(lowerClean.contains("nivel 4"))

        let workoutClean = PIIScrubber.scrub("hoy hice press con 37.5 kg")
        XCTAssertEqual(workoutClean, "hoy hice press con 37.5 kg")

        let parsedClean = CoachNLPEngine.parse(clean)
        XCTAssertTrue(parsedClean.detectedWeightsKg.contains(37.5))
        XCTAssertEqual(parsedClean.detectedPainLevel, 3)

        var snap = DailySnapshot.anonymousBaselinePhase1(now: Date())
        snap.delayed24hPainScore = 2
        snap.proposedLLMExercises = ["pistol_squat", "salto_largo"]
        let rx = PrescriptionEngine.evaluate(snapshot: snap, now: snap.now)
        XCTAssertEqual(rx.spineTrafficLight, .yellow)
        XCTAssertEqual(rx.volumeMultiplier, 0.70, accuracy: 0.001)
        XCTAssertEqual(rx.safeSubstitutions["pistol_squat"], "split_squat")
        XCTAssertTrue(rx.blockedExerciseIDs.contains("salto_largo"))
    }
}
