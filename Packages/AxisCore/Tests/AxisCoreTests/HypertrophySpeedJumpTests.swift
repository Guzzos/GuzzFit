import Foundation
import XCTest
@testable import AxisCore

final class HypertrophySpeedJumpTests: XCTestCase {
    func testHypertrophyMetricsAndDecoupledVolume() {
        let navy = HypertrophyEngine.normalizedFFMI(weightKg: 70.0, heightM: 1.71, bodyFatPct: 14.0, method: .usNavy)
        let dexa = HypertrophyEngine.normalizedFFMI(weightKg: 70.0, heightM: 1.71, bodyFatPct: 14.0, method: .dexa)
        XCTAssertEqual(navy.uncertaintyBand, 0.9, accuracy: 0.01)
        XCTAssertLessThan(dexa.uncertaintyBand, navy.uncertaintyBand)
        XCTAssertEqual(navy.ffmiNormalized, 21.154, accuracy: 0.05)

        let ceiling = HypertrophyEngine.caseyButtCeiling(heightCm: 171.0, wristCm: 16.5, ankleCm: 21.5, bodyFatPct: 10.0)
        XCTAssertGreaterThan(ceiling.maxBodyweightKg, ceiling.maxLbmKg)
        XCTAssertGreaterThan(ceiling.armCm, 30.0)

        XCTAssertEqual(HypertrophyEngine.whtr(waistCm: 76.0, heightCm: 171.0), 76.0 / 171.0, accuracy: 0.0001)

        let sets = [
            WorkingSetContribution(role: .primary, rir: 2),
            WorkingSetContribution(role: .synergist, rir: 4),
            WorkingSetContribution(role: .primary, rir: 5),
            WorkingSetContribution(role: .stabilizer, rir: 1),
        ]
        XCTAssertEqual(HypertrophyEngine.effectiveHypertrophySets(sets: sets), 1.5, accuracy: 0.001)
        XCTAssertGreaterThan(HypertrophyEngine.fatigueSetLoad(sets: sets), 2.5)

        XCTAssertEqual(HypertrophyEngine.adjustedLowerBodyMRV(baseMRV: 20.0, weeklyRunningKm: 20.0), 14.0, accuracy: 0.01)
        XCTAssertEqual(HypertrophyEngine.adjustedLowerBodyMRV(baseMRV: 20.0, weeklyRunningKm: 80.0), 11.0, accuracy: 0.01)

        let ema = HypertrophyEngine.waistEMA14d(measurementsCm: Array(repeating: 76.0, count: 13) + [77.5])
        XCTAssertLessThan(ema, 76.5)
    }

    func testSpeedGPSBanFilterAnd200mTrim() {
        XCTAssertFalse(SpeedEngine.validateSprintMeasurement(distanceMeters: 40.0, source: .gps).allowed)
        XCTAssertFalse(SpeedEngine.validateSprintMeasurement(distanceMeters: 99.9, source: .gps).allowed)
        XCTAssertTrue(SpeedEngine.validateSprintMeasurement(distanceMeters: 40.0, source: .video240fps).allowed)
        XCTAssertTrue(SpeedEngine.validateSprintMeasurement(distanceMeters: 60.0, source: .manualStopwatch).allowed)

        let sprint = SpeedEngine.compute240fpsSprint(distanceMeters: 20.0, startFrame: 50, endFrame: 698)
        XCTAssertTrue(sprint.isValid)
        XCTAssertEqual(sprint.timeSeconds, 2.7, accuracy: 0.001)
        XCTAssertEqual(sprint.velocityMps, 20.0 / 2.7, accuracy: 0.01)

        let pts = [
            RunGPSPoint(timestampMs: 1000, lat: -34.60, lon: -58.38, horizontalAccuracyM: 4.0, speedMps: 3.0, altitudeM: 20.0),
            RunGPSPoint(timestampMs: 2000, lat: -34.60, lon: -58.38, horizontalAccuracyM: 9.0, speedMps: 3.1, altitudeM: 20.0),
            RunGPSPoint(timestampMs: 3000, lat: -34.60, lon: -58.38, horizontalAccuracyM: 4.0, speedMps: 13.0, altitudeM: 20.0),
            RunGPSPoint(timestampMs: 23000, lat: -34.60, lon: -58.38, horizontalAccuracyM: 4.0, speedMps: 3.2, altitudeM: 20.0),
        ]
        let filtered = SpeedEngine.filterGPSPoints(pts)
        XCTAssertEqual(filtered.count, 2)

        let route = (0..<20).map { i in
            RunGPSPoint(timestampMs: Int64(i * 10_000), lat: -34.60 + Double(i) * 0.0009, lon: -58.38, horizontalAccuracyM: 4.0, speedMps: 3.0, altitudeM: 20.0)
        }
        let trimmed = SpeedEngine.trimExportRoute(route, trimMeters: 200.0)
        XCTAssertEqual(trimmed.count, 16)

        // Post-glitch GPS recovery: rejected t=2s glitch must not poison valid t=3s point
        let glitchAndRecover = [
            RunGPSPoint(timestampMs: 1000, lat: -34.60, lon: -58.38, horizontalAccuracyM: 4.0, speedMps: 3.0, altitudeM: 20.0),
            RunGPSPoint(timestampMs: 2000, lat: -34.60, lon: -58.38, horizontalAccuracyM: 50.0, speedMps: 25.0, altitudeM: 20.0),
            RunGPSPoint(timestampMs: 3000, lat: -34.60, lon: -58.38, horizontalAccuracyM: 4.0, speedMps: 3.1, altitudeM: 20.0),
        ]
        XCTAssertEqual(SpeedEngine.filterGPSPoints(glitchAndRecover).count, 2)

        // High-accuracy acceleration glitch followed by valid point also recovers cleanly
        let accelGlitchAndRecover = [
            RunGPSPoint(timestampMs: 1000, lat: -34.60, lon: -58.38, horizontalAccuracyM: 4.0, speedMps: 3.0, altitudeM: 20.0),
            RunGPSPoint(timestampMs: 2000, lat: -34.60, lon: -58.38, horizontalAccuracyM: 4.0, speedMps: 12.0, altitudeM: 20.0),
            RunGPSPoint(timestampMs: 3000, lat: -34.60, lon: -58.38, horizontalAccuracyM: 4.0, speedMps: 3.1, altitudeM: 20.0),
        ]
        XCTAssertEqual(SpeedEngine.filterGPSPoints(accelGlitchAndRecover).count, 2)

        // Duplicate or non-monotonic timestamps must be rejected
        let nonMonotonic = [
            RunGPSPoint(timestampMs: 1000, lat: -34.60, lon: -58.38, horizontalAccuracyM: 4.0, speedMps: 3.0, altitudeM: 20.0),
            RunGPSPoint(timestampMs: 1000, lat: -34.60, lon: -58.38, horizontalAccuracyM: 4.0, speedMps: 9.0, altitudeM: 20.0),
            RunGPSPoint(timestampMs: 500, lat: -34.60, lon: -58.38, horizontalAccuracyM: 4.0, speedMps: 3.0, altitudeM: 20.0),
        ]
        XCTAssertEqual(SpeedEngine.filterGPSPoints(nonMonotonic).count, 1)
    }

    func testJumpPowerPhysicsAndPhaseGating() {
        let flexed = JumpPowerEngine.compute240fpsJump(takeoffFrame: 100, landingFrame: 245, extendedLandingConfirmed: false)
        XCTAssertFalse(flexed.isValid)
        XCTAssertNil(flexed.heightCm)

        let valid = JumpPowerEngine.compute240fpsJump(takeoffFrame: 100, landingFrame: 245, extendedLandingConfirmed: true)
        XCTAssertTrue(valid.isValid)
        XCTAssertEqual(valid.heightCm ?? 0, 44.76, accuracy: 0.2)

        XCTAssertEqual(JumpPowerEngine.sargentHeight(touchCm: 268.0, standingReachCm: 223.0), 45.0, accuracy: 0.01)

        let cmj = JumpPowerEngine.sayersPower(heightCm: 45.0, massKg: 70.0, jumpType: .cmj)
        let sj = JumpPowerEngine.sayersPower(heightCm: 45.0, massKg: 70.0, jumpType: .sj)
        XCTAssertEqual(cmj.watts, 3751.5, accuracy: 0.1)
        XCTAssertEqual(sj.watts, 3847.5, accuracy: 0.1)
        XCTAssertEqual(cmj.seeBandWatts, 300.0, accuracy: 0.01)

        let samozino = JumpPowerEngine.samozinoMeanPower(massKg: 70.0, heightM: 0.45, pushOffHeightM: 0.40)
        XCTAssertGreaterThan(samozino, 2000.0)
        XCTAssertEqual(JumpPowerEngine.elasticUtilizationRatio(cmjCm: 44.0, sjCm: 40.0), 1.10, accuracy: 0.001)

        let clear = SpineClearance()
        let cleared = SpineClearance(plyometricsCleared: true, sprintsCleared: true, medicalFollowUpCleared: true)
        XCTAssertTrue(JumpPowerEngine.auditJumpTest(.sargent, phase: .phase1, clearance: clear).allowed)
        XCTAssertFalse(JumpPowerEngine.auditJumpTest(.cmj, phase: .phase1, clearance: clear).allowed)
        XCTAssertFalse(JumpPowerEngine.auditJumpTest(.dropJumpRSI, phase: .phase2, clearance: cleared).allowed)
        XCTAssertTrue(JumpPowerEngine.auditJumpTest(.dropJumpRSI, phase: .phase3, clearance: cleared).allowed)
        XCTAssertTrue(JumpPowerEngine.auditJumpTest(.samozinoFVProfile, phase: .phase4, clearance: cleared).allowed)
    }
}
