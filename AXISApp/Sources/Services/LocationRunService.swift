import Foundation
import CoreLocation
import Observation
import AxisCore

private struct LocationSample: Sendable {
    let timestampMs: Int64
    let lat: Double
    let lon: Double
    let horizontalAccuracyM: Double
    let speedMps: Double
    let altitudeM: Double
}

public struct RunTelemetrySnapshot: Sendable, Equatable {
    public let sessionId: String?
    public let isRunning: Bool
    public let isPaused: Bool
    public let isLowPowerModeEnabled: Bool
    public let distanceMeters: Double
    public let currentPaceSecPerKm: Double?
    public let currentSpeedMps: Double
    public let elevationGainMeters: Double
    public let acceptedPointsCount: Int
    public let lastHorizontalAccuracyM: Double?
}

/// Background-capable GPS running tracker configured with `.fitness` activity and
/// `pausesLocationUpdatesAutomatically = false` (`FM-ARCH-03`).
/// Batches raw GPS points directly into `DatabaseManager` (`UserDatabase.appendRunGPSBatch`)
/// without creating circular dependencies to UI stores (`FM-STRUCT-01`).
@MainActor
@Observable
public final class LocationRunService: NSObject {
    public private(set) var authorizationStatus: CLAuthorizationStatus = .notDetermined
    public private(set) var isLowPowerModeEnabled: Bool = ProcessInfo.processInfo.isLowPowerModeEnabled
    public private(set) var isTracking: Bool = false
    public private(set) var isAutoPaused: Bool = false
    public private(set) var currentSessionId: String?
    public private(set) var rawPoints: [RunGPSPoint] = []
    public private(set) var filteredPoints: [RunGPSPoint] = []
    public private(set) var totalDistanceMeters: Double = 0.0
    public private(set) var currentSpeedMps: Double = 0.0
    public private(set) var lastHorizontalAccuracyM: Double?
    public private(set) var latestAltitudeM: Double = 0.0
    public private(set) var cumulativeElevationGainM: Double = 0.0

    public var onTelemetryUpdate: (@MainActor @Sendable (RunTelemetrySnapshot) -> Void)?

    private let locationManager: CLLocationManager
    private let databaseManager: DatabaseManager
    private var pendingBatch: [RunGPSPoint] = []
    private var lastFlushDate: Date = Date()
    private var powerObserver: NSObjectProtocol?
    private var previousBarometricAltitudeM: Double?

    private static let flushBatchThreshold = 5
    private static let flushIntervalSeconds: TimeInterval = 10.0

    public init(databaseManager: DatabaseManager) {
        self.databaseManager = databaseManager
        self.locationManager = CLLocationManager()
        super.init()

        locationManager.delegate = self
        locationManager.activityType = .fitness
        locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        locationManager.distanceFilter = kCLDistanceFilterNone
        locationManager.pausesLocationUpdatesAutomatically = false
        locationManager.showsBackgroundLocationIndicator = true
        authorizationStatus = locationManager.authorizationStatus

        powerObserver = NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isLowPowerModeEnabled = ProcessInfo.processInfo.isLowPowerModeEnabled
                self.emitTelemetry()
            }
        }
    }

    deinit {
        if let powerObserver {
            NotificationCenter.default.removeObserver(powerObserver)
        }
    }

    public func requestAuthorization() {
        switch locationManager.authorizationStatus {
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse:
            locationManager.requestAlwaysAuthorization()
        default:
            break
        }
    }

    public func validateSprintGate(distanceMeters: Double, source: SprintSource = .gps) -> SprintMeasurementValidation {
        SpeedEngine.validateSprintMeasurement(distanceMeters: distanceMeters, source: source)
    }

    public func startRun(sessionId: String = UUID().uuidString) {
        requestAuthorization()
        currentSessionId = sessionId
        rawPoints = []
        filteredPoints = []
        pendingBatch = []
        totalDistanceMeters = 0.0
        currentSpeedMps = 0.0
        latestAltitudeM = 0.0
        cumulativeElevationGainM = 0.0
        previousBarometricAltitudeM = 0.0
        isAutoPaused = false
        isTracking = true
        lastFlushDate = Date()

        locationManager.allowsBackgroundLocationUpdates = true
        locationManager.pausesLocationUpdatesAutomatically = false
        locationManager.startUpdatingLocation()
        emitTelemetry()
    }

    public func restoreRecoveredSession(_ session: ActiveRunSession) {
        currentSessionId = session.sessionId
        rawPoints = session.points
        latestAltitudeM = 0.0
        cumulativeElevationGainM = 0.0
        previousBarometricAltitudeM = nil
        recomputeFilteredMetrics()
        isTracking = session.isActive
        if session.isActive {
            locationManager.allowsBackgroundLocationUpdates = true
            locationManager.pausesLocationUpdatesAutomatically = false
            locationManager.startUpdatingLocation()
        }
        emitTelemetry()
    }

    public func setMotionAutoPaused(_ paused: Bool) {
        guard isTracking, isAutoPaused != paused else { return }
        isAutoPaused = paused
        if paused {
            flushPendingBatch()
        }
        emitTelemetry()
    }

    public func updateExternalBarometricAltitude(_ altitudeM: Double) {
        if let prev = previousBarometricAltitudeM, !isAutoPaused {
            let delta = altitudeM - prev
            if delta > 0.0 {
                cumulativeElevationGainM += delta
            }
        }
        previousBarometricAltitudeM = altitudeM
        latestAltitudeM = altitudeM
    }

    @discardableResult
    public func stopRun() -> [RunGPSPoint] {
        locationManager.stopUpdatingLocation()
        locationManager.allowsBackgroundLocationUpdates = false
        flushPendingBatch()
        if let sessionId = currentSessionId {
            try? databaseManager.userDatabase?.finishRunSession(sessionId: sessionId)
        }
        isTracking = false
        isAutoPaused = false
        let exported = filteredPoints
        emitTelemetry()
        return exported
    }

    public func exportPrivacyTrimmedRoute(trimMeters: Double = 200.0) -> [RunGPSPoint] {
        SpeedEngine.trimExportRoute(filteredPoints, trimMeters: trimMeters)
    }

    public func flushPendingBatch() {
        guard let sessionId = currentSessionId, !pendingBatch.isEmpty else { return }
        let batch = pendingBatch
        pendingBatch.removeAll(keepingCapacity: true)
        lastFlushDate = Date()
        try? databaseManager.userDatabase?.appendRunGPSBatch(sessionId: sessionId, points: batch)
    }

    private func handleIncomingLocationSamples(_ samples: [LocationSample]) {
        guard isTracking else { return }

        for sample in samples {
            lastHorizontalAccuracyM = sample.horizontalAccuracyM
            guard !isAutoPaused else { continue }
            let point = RunGPSPoint(
                timestampMs: sample.timestampMs,
                lat: sample.lat,
                lon: sample.lon,
                horizontalAccuracyM: sample.horizontalAccuracyM,
                speedMps: sample.speedMps,
                altitudeM: sample.altitudeM
            )
            rawPoints.append(point)
            pendingBatch.append(point)
        }

        recomputeFilteredMetrics()

        let elapsedSinceFlush = Date().timeIntervalSince(lastFlushDate)
        if pendingBatch.count >= Self.flushBatchThreshold || elapsedSinceFlush >= Self.flushIntervalSeconds {
            flushPendingBatch()
        }
        emitTelemetry()
    }

    private func recomputeFilteredMetrics() {
        let filtered = SpeedEngine.filterGPSPoints(rawPoints)
        filteredPoints = filtered

        var distance = 0.0
        if filtered.count >= 2 {
            for idx in 1..<filtered.count {
                distance += SpeedEngine.haversineMeters(filtered[idx - 1], filtered[idx])
            }
        }
        totalDistanceMeters = distance

        let recentWindow = filtered.suffix(5)
        if !recentWindow.isEmpty {
            currentSpeedMps = recentWindow.reduce(0.0) { $0 + $1.speedMps } / Double(recentWindow.count)
        } else {
            currentSpeedMps = 0.0
        }
    }

    private func emitTelemetry() {
        let paceSecPerKm: Double? = currentSpeedMps > 0.3 ? (1000.0 / currentSpeedMps) : nil
        let snapshot = RunTelemetrySnapshot(
            sessionId: currentSessionId,
            isRunning: isTracking,
            isPaused: isAutoPaused,
            isLowPowerModeEnabled: isLowPowerModeEnabled,
            distanceMeters: totalDistanceMeters,
            currentPaceSecPerKm: paceSecPerKm,
            currentSpeedMps: currentSpeedMps,
            elevationGainMeters: cumulativeElevationGainM,
            acceptedPointsCount: filteredPoints.count,
            lastHorizontalAccuracyM: lastHorizontalAccuracyM
        )
        onTelemetryUpdate?(snapshot)
    }
}

extension LocationRunService: CLLocationManagerDelegate {
    nonisolated public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            self?.authorizationStatus = status
        }
    }

    nonisolated public func locationManager(
        _ manager: CLLocationManager,
        didUpdateLocations locations: [CLLocation]
    ) {
        let samples = locations.map { loc in
            LocationSample(
                timestampMs: Int64(loc.timestamp.timeIntervalSince1970 * 1000.0),
                lat: loc.coordinate.latitude,
                lon: loc.coordinate.longitude,
                horizontalAccuracyM: loc.horizontalAccuracy,
                speedMps: max(0.0, loc.speed),
                altitudeM: loc.altitude
            )
        }
        Task { @MainActor [weak self] in
            self?.handleIncomingLocationSamples(samples)
        }
    }

    nonisolated public func locationManager(
        _ manager: CLLocationManager,
        didFailWithError error: Error
    ) {
        Task { @MainActor [weak self] in
            self?.emitTelemetry()
        }
    }
}
