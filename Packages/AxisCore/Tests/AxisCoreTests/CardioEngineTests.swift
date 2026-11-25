import Foundation
import XCTest
@testable import AxisCore

final class CardioEngineTests: XCTestCase {
    func testOfflineGPSFilterAccepts15mAccuracyRejectsDriftAndAllowsCycling55Kmh() {
        let baseTs: Int64 = 1_795_600_000_000
        let p0 = RunGPSPoint(timestampMs: baseTs, lat: -33.30000, lon: -66.33000, horizontalAccuracyM: 15.0, speedMps: 3.0, altitudeM: 710.0)
        // Drift 0.8 m while stopped -> rejected
        let drift = RunGPSPoint(timestampMs: baseTs + 2000, lat: -33.300007, lon: -66.33000, horizontalAccuracyM: 15.0, speedMps: 0.1, altitudeM: 710.0)
        // Normal running step (~6.6 m in 2s = 3.3 m/s) at 15m offline accuracy -> accepted
        let p1 = RunGPSPoint(timestampMs: baseTs + 2000, lat: -33.29994, lon: -66.33000, horizontalAccuracyM: 15.0, speedMps: -1.0, altitudeM: 710.5)
        // Teleport 500 m in 2s -> rejected
        let teleport = RunGPSPoint(timestampMs: baseTs + 4000, lat: -33.29500, lon: -66.33000, horizontalAccuracyM: 10.0, speedMps: 3.0, altitudeM: 710.0)

        let segs = CardioEngine.filterSegments([[p0, drift, p1, teleport]], activity: .running)
        XCTAssertEqual(segs.count, 1)
        XCTAssertEqual(segs[0].count, 2)
        XCTAssertGreaterThan(segs[0][1].speedMps, 2.5)

        // Cycling at 55 km/h (~15.27 m/s, ~30.5 m in 2s) -> accepted for .cycling, rejected for .running
        let c0 = RunGPSPoint(timestampMs: baseTs, lat: -33.30000, lon: -66.33000, horizontalAccuracyM: 12.0, speedMps: 15.0, altitudeM: 710.0)
        let c1 = RunGPSPoint(timestampMs: baseTs + 2000, lat: -33.299725, lon: -66.33000, horizontalAccuracyM: 12.0, speedMps: 15.3, altitudeM: 709.0)
        XCTAssertEqual(CardioEngine.filterSegments([[c0, c1]], activity: .cycling)[0].count, 2)
        XCTAssertEqual(CardioEngine.filterSegments([[c0, c1]], activity: .running)[0].count, 1)
    }

    func testElevationHysteresisIgnoresMicroNoiseAndCapturesRealClimb() {
        var tracker = ElevationHysteresisTracker(thresholdM: 2.5)
        for i in 0..<500 {
            tracker.update(altitudeM: 700.0 + (i.isMultiple(of: 2) ? 0.15 : -0.15))
        }
        XCTAssertEqual(tracker.gainM, 0.0, accuracy: 0.001)
        XCTAssertEqual(tracker.lossM, 0.0, accuracy: 0.001)

        tracker.update(altitudeM: 712.0)
        XCTAssertEqual(tracker.gainM, 11.85, accuracy: 0.01)
    }

    func testCaloriesDifferentiateRunningWalkingAndCycling() {
        let runKcal = CardioEngine.estimateCaloriesKcal(activity: .running, massKg: 70.0, distanceKm: 5.0, movingSeconds: 1800, elevationGainM: 0, elevationLossM: 0)
        let walkKcal = CardioEngine.estimateCaloriesKcal(activity: .walking, massKg: 70.0, distanceKm: 5.0, movingSeconds: 3600, elevationGainM: 0, elevationLossM: 0)
        let bikeKcal = CardioEngine.estimateCaloriesKcal(activity: .cycling, massKg: 70.0, distanceKm: 5.0, movingSeconds: 750, elevationGainM: 0, elevationLossM: 0)

        XCTAssertGreaterThan(runKcal, walkKcal)
        XCTAssertGreaterThan(walkKcal, bikeKcal)
        XCTAssertGreaterThan(bikeKcal, 40.0)
    }

    func testKilometerSplitsAndGPXExportWithPrivacyTrim() {
        let baseTs: Int64 = 1_795_600_000_000
        // ~111.195 m per 0.001 deg lat; build ~3.05 km northbound route (31 steps of 0.0009 deg = ~100 m each)
        var pts: [RunGPSPoint] = []
        for i in 0...30 {
            pts.append(RunGPSPoint(
                timestampMs: baseTs + Int64(i) * 30_000,
                lat: -33.30 + Double(i) * 0.0009,
                lon: -66.33,
                horizontalAccuracyM: 5.0,
                speedMps: 3.33,
                altitudeM: 700.0 + Double(i) * 0.5
            ))
        }
        let splits = CardioEngine.computeKilometerSplits(segments: [pts])
        XCTAssertEqual(splits.count, 3)
        XCTAssertEqual(splits[0].id, 1)
        XCTAssertEqual(splits[2].id, 3)

        let session = CardioSessionRecord(
            id: "c1",
            logicalDate: "2026-11-25",
            startedAtMs: baseTs,
            finishedAtMs: baseTs + 900_000,
            activity: .running,
            distanceKm: 3.0,
            movingSeconds: 900,
            elapsedSeconds: 900,
            avgPaceSecPerKm: 300,
            avgSpeedKmh: 12.0,
            maxSpeedKmh: 13.5,
            elevationGainM: 15.0,
            elevationLossM: 0.0,
            caloriesKcal: 210,
            avgCadenceSpm: 174,
            surface: "Asfalto",
            heelLiftWorn: false,
            splits: splits,
            routeSegments: [pts]
        )
        let gpx = CardioEngine.exportGPX(session: session, privacyTrimMeters: 200.0)
        XCTAssertTrue(gpx.contains("<gpx version=\"1.1\""))
        XCTAssertTrue(gpx.contains("<trkseg>"))
        // First point (-33.3000) and last point should be trimmed by 200 m privacy gate
        XCTAssertFalse(gpx.contains("lat=\"-33.300000\""))
    }
}
