import Foundation
import XCTest
@testable import AxisCore

final class PlateLoaderAndStrengthTests: XCTestCase {
    func testCasaEquipmentReachableSetsAllModes() {
        XCTAssertEqual(PlateLoader.reachableLoads(mode: .barbell, profile: .casaDefault), [7.5, 17.5, 27.5, 37.5, 47.5, 57.5, 67.5])
        XCTAssertEqual(PlateLoader.reachableLoads(mode: .twoDumbbells, profile: .casaDefault), [2.0, 12.0, 22.0, 32.0])
        XCTAssertEqual(PlateLoader.reachableLoads(mode: .oneDumbbell, profile: .casaDefault), [2.0, 12.0, 22.0, 32.0, 42.0])
        XCTAssertEqual(PlateLoader.reachableLoads(mode: .loosePlate, profile: .casaDefault), [5.0, 10.0])
        XCTAssertEqual(PlateLoader.reachableLoads(mode: .barbell, profile: .parqueDefault), [])
        XCTAssertGreaterThan(
            PlateLoader.reachableLoads(mode: .barbell, profile: .gymStandard).count,
            PlateLoader.reachableLoads(mode: .barbell, profile: .casaDefault).count
        )
    }

    func testNearestReachableAndSafe10KgGate() {
        XCTAssertEqual(PlateLoader.nearestReachable(targetKg: 21.0, mode: .barbell, profile: .casaDefault), 17.5)
        XCTAssertEqual(PlateLoader.nearestReachable(targetKg: 24.0, mode: .barbell, profile: .casaDefault), 27.5)

        let blockedLow = PlateLoader.canAdvanceBarbellLoad(from: 27.5, to: 37.5, e1RM: 43.1, lumbarCompensating: false)
        XCTAssertFalse(blockedLow.allowed)
        XCTAssertEqual(blockedLow.recommendedMicroplatesKg, [1.25, 2.5])
        XCTAssertFalse(blockedLow.progressionAlternatives.isEmpty)

        let blockedPain = PlateLoader.canAdvanceBarbellLoad(from: 27.5, to: 37.5, e1RM: 60.0, lumbarCompensating: true)
        XCTAssertFalse(blockedPain.allowed)

        let allowed = PlateLoader.canAdvanceBarbellLoad(from: 27.5, to: 37.5, e1RM: 43.125, lumbarCompensating: false)
        XCTAssertTrue(allowed.allowed)
    }

    func testStrength1RMRangeAndBodyweightEffectiveLoad() {
        let single = StrengthEngine.estimate1RM(weightKg: 67.5, reps: 1, rir: 0)
        XCTAssertTrue(single.isValid)
        XCTAssertEqual(single.epleyKg ?? 0, 67.5, accuracy: 0.001)
        XCTAssertEqual(single.brzyckiKg ?? 0, 67.5, accuracy: 0.001)

        let valid10 = StrengthEngine.estimate1RM(weightKg: 37.5, reps: 10, rir: 3)
        XCTAssertTrue(valid10.isValid)
        XCTAssertEqual(valid10.epleyKg ?? 0, 50.0, accuracy: 0.01)

        XCTAssertFalse(StrengthEngine.estimate1RM(weightKg: 37.5, reps: 11, rir: 1).isValid)
        XCTAssertFalse(StrengthEngine.estimate1RM(weightKg: 27.5, reps: 37, rir: 0).isValid)
        XCTAssertFalse(StrengthEngine.estimate1RM(weightKg: 37.5, reps: 5, rir: 4).isValid)
        XCTAssertFalse(StrengthEngine.estimate1RM(weightKg: 0.0, reps: 5, rir: 1).isValid)

        XCTAssertEqual(StrengthEngine.effectiveBodyweightLoad(bodyweightKg: 70.0, fraction: 0.65, addedLoadKg: 10.0), 55.5, accuracy: 0.01)
        XCTAssertEqual(StrengthEngine.unilateralSymmetryPct(leftLoad: 18.0, rightLoad: 20.0), 90.0, accuracy: 0.01)
    }
}
