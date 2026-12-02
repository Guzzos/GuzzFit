import Foundation
import CoreLocation
import Observation
import AxisCore

private struct LocationSample: Sendable {
    let timestampMs: Int64
    let lat: Double
    let lon: Double
    let horizontalAccuracyM: Double
    let verticalAccuracyM: Double
    let speedMps: Double
    let altitudeM: Double
}

public struct RunTelemetrySnapshot: Sendable, Equatable {
    public let sessionId: String?
    public let activityKind: CardioActivityKind
    public let isRunning: Bool
    public let isPaused: Bool
    public let isManuallyPaused: Bool
    public let isLowPowerModeEnabled: Bool
    public let distanceMeters: Double
    public let movingSeconds: Double
    public let elapsedSeconds: Double
    public let currentPaceSecPerKm: Double?
    public let currentSpeedMps: Double
    public let maxSpeedKmh: Double
    public let elevationGainMeters: Double
    public let elevationLossMeters: Double
    public let acceptedPointsCount: Int
    public let lastHorizontalAccuracyM: Double?
    public let gpsSignalQuality: GPSSignalQuality
    public let routeSegments: [[RunGPSPoint]]
}

/// Background-capable multi-sport GPS Cardio tracker (`Correr` · `Caminar` · `Bici`).
/// Filters GPS offline in O(1) per sample via `CardioEngine.evaluateNextPoint`,
/// separates pause boundaries into clean `routeSegments`, applies `ElevationHysteresisTracker`
/// (barometer primary + GPS vertical fallback), and batches points into `UserDatabase`.
@MainActor
@Observable
public final class LocationRunService: NSObject {
    public private(set) var authorizationStatus: CLAuthorizationStatus = .notDetermined
    public private(set) var isLowPowerModeEnabled: Bool = ProcessInfo.processInfo.isLowPowerModeEnabled
    public private(set) var isTracking: Bool = false
    public private(set) var isAutoPaused: Bool = false
    public private(set) var isManuallyPaused: Bool = false
    public private(set) var activityKind: CardioActivityKind = .running
    public private(set) var currentSessionId: String?
    public private(set) var rawPoints: [RunGPSPoint] = []
    public private(set) var filteredPoints: [RunGPSPoint] = []
    public private(set) var routeSegments: [[RunGPSPoint]] = []
    public private(set) var totalDistanceMeters: Double = 0.0
    public private(set) var currentSpeedMps: Double = 0.0
    public private(set) var maxSpeedMps: Double = 0.0
    public private(set) var lastHorizontalAccuracyM: Double?
    public private(set) var latestAltitudeM: Double = 0.0
    public private(set) var cumulativeElevationGainM: Double = 0.0
    public private(set) var cumulativeElevationLossM: Double = 0.0

    public var onTelemetryUpdate: (@MainActor @Sendable (RunTelemetrySnapshot) -> Void)?

    private let locationManager: CLLocationManager
    private let databaseManager: DatabaseManager
    private var pendingBatch: [RunGPSPoint] = []
    private var lastFlushDate: Date = Date()
    nonisolated(unsafe) private var powerObserver: NSObjectProtocol?

    private var baroHysteresis = ElevationHysteresisTracker(thresholdM: 2.5)
    private var gpsAltHysteresis = ElevationHysteresisTracker(thresholdM: 4.0)
    private var hasBarometerUpdate: Bool = false

    private var sessionStartedAt: Date?
    private var activeSegmentStartedAt: Date?
    private var accumulatedMovingSeconds: Double = 0.0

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
        locationManager.showsBackgroundLocationUpdatesIfAvailable()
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

    public var effectivePaused: Bool {
        isManuallyPaused || isAutoPaused
    }

    public var currentMovingSeconds: Double {
        guard isTracking else { return accumulatedMovingSeconds }
        if !effectivePaused, let segStart = activeSegmentStartedAt {
            return accumulatedMovingSeconds + max(0.0, Date().timeIntervalSince(segStart))
        }
        return accumulatedMovingSeconds
    }

    public var currentElapsedSeconds: Double {
        guard let start = sessionStartedAt else { return 0.0 }
        return max(currentMovingSeconds, Date().timeIntervalSince(start))
    }

    public var gpsSignalQuality: GPSSignalQuality {
        if authorizationStatus == .denied || authorizationStatus == .restricted {
            return .denied
        }
        guard let acc = lastHorizontalAccuracyM, acc > 0 else { return .searching }
        if acc <= 8.0 { return .excellent }
        if acc <= 18.0 { return .good }
        return .weak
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

    public func startRun(
        sessionId: String = UUID().uuidString,
        activity: CardioActivityKind = .running
    ) {
        requestAuthorization()
        currentSessionId = sessionId
        activityKind = activity
        rawPoints = []
        filteredPoints = []
        routeSegments = [[]]
        pendingBatch = []
        totalDistanceMeters = 0.0
        currentSpeedMps = 0.0
        maxSpeedMps = 0.0
        latestAltitudeM = 0.0
        cumulativeElevationGainM = 0.0
        cumulativeElevationLossM = 0.0
        lastHorizontalAccuracyM = nil
        baroHysteresis.reset()
        gpsAltHysteresis.reset()
        hasBarometerUpdate = false

        isAutoPaused = false
        isManuallyPaused = false
        isTracking = true
        let now = Date()
        sessionStartedAt = now
        activeSegmentStartedAt = now
        accumulatedMovingSeconds = 0.0
        lastFlushDate = now

        locationManager.activityType = (activity == .cycling) ? .otherNavigation : .fitness
        if authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways {
            locationManager.allowsBackgroundLocationUpdates = true
        }
        locationManager.pausesLocationUpdatesAutomatically = false
        locationManager.startUpdatingLocation()
        emitTelemetry()
    }

    public func restoreRecoveredSession(_ session: ActiveRunSession) {
        currentSessionId = session.sessionId
        rawPoints = session.points
        latestAltitudeM = 0.0
        baroHysteresis.reset()
        gpsAltHysteresis.reset()
        hasBarometerUpdate = false
        recomputeAllFromRawPoints()
        isTracking = session.isActive
        isManuallyPaused = false
        isAutoPaused = false
        sessionStartedAt = Date(timeIntervalSince1970: Double(session.startedAtMs) / 1000.0)
        activeSegmentStartedAt = Date()
        if session.isActive {
            if authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways {
                locationManager.allowsBackgroundLocationUpdates = true
            }
            locationManager.pausesLocationUpdatesAutomatically = false
            locationManager.startUpdatingLocation()
        }
        emitTelemetry()
    }

    public func pauseManually() {
        guard isTracking, !isManuallyPaused else { return }
        closeActiveMovingSegment()
        isManuallyPaused = true
        flushPendingBatch()
        emitTelemetry()
    }

    public func resumeManually() {
        guard isTracking, isManuallyPaused else { return }
        isManuallyPaused = false
        isAutoPaused = false
        startNewRouteSegmentIfNeeded()
        activeSegmentStartedAt = Date()
        emitTelemetry()
    }

    public func setMotionAutoPaused(_ paused: Bool) {
        guard isTracking, !isManuallyPaused, isAutoPaused != paused else { return }
        if paused {
            closeActiveMovingSegment()
            isAutoPaused = true
            flushPendingBatch()
        } else {
            isAutoPaused = false
            startNewRouteSegmentIfNeeded()
            activeSegmentStartedAt = Date()
        }
        emitTelemetry()
    }

    public func updateExternalBarometricAltitude(_ altitudeM: Double) {
        hasBarometerUpdate = true
        latestAltitudeM = altitudeM
        guard !effectivePaused else { return }
        baroHysteresis.update(altitudeM: altitudeM)
        cumulativeElevationGainM = baroHysteresis.gainM
        cumulativeElevationLossM = baroHysteresis.lossM
    }

    @discardableResult
    public func stopRun() -> [RunGPSPoint] {
        closeActiveMovingSegment()
        locationManager.stopUpdatingLocation()
        locationManager.allowsBackgroundLocationUpdates = false
        flushPendingBatch()
        if let sessionId = currentSessionId {
            try? databaseManager.userDatabase?.finishRunSession(sessionId: sessionId)
        }
        isTracking = false
        isAutoPaused = false
        isManuallyPaused = false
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

    private func closeActiveMovingSegment() {
        if !effectivePaused, let segStart = activeSegmentStartedAt {
            accumulatedMovingSeconds += max(0.0, Date().timeIntervalSince(segStart))
            activeSegmentStartedAt = nil
        }
    }

    private func startNewRouteSegmentIfNeeded() {
        if let lastSeg = routeSegments.last, !lastSeg.isEmpty {
            routeSegments.append([])
        } else if routeSegments.isEmpty {
            routeSegments.append([])
        }
    }

    private func handleIncomingLocationSamples(_ samples: [LocationSample]) {
        guard isTracking else { return }

        for sample in samples {
            lastHorizontalAccuracyM = sample.horizontalAccuracyM
            guard !effectivePaused else { continue }

            let rawPt = RunGPSPoint(
                timestampMs: sample.timestampMs,
                lat: sample.lat,
                lon: sample.lon,
                horizontalAccuracyM: sample.horizontalAccuracyM,
                speedMps: sample.speedMps,
                altitudeM: sample.altitudeM
            )
            rawPoints.append(rawPt)

            if routeSegments.isEmpty { routeSegments.append([]) }
            let lastIdx = routeSegments.count - 1
            let prevAccepted = routeSegments[lastIdx].last

            if let eval = CardioEngine.evaluateNextPoint(rawPt, previousAccepted: prevAccepted, activity: activityKind) {
                routeSegments[lastIdx].append(eval.point)
                filteredPoints.append(eval.point)
                pendingBatch.append(eval.point)
                totalDistanceMeters += eval.deltaMeters
                if eval.impliedSpeedMps > maxSpeedMps {
                    maxSpeedMps = eval.impliedSpeedMps
                }

                // Smooth speed over last 5 points in active segment
                let recent = routeSegments[lastIdx].suffix(5)
                currentSpeedMps = recent.reduce(0.0) { $0 + $1.speedMps } / Double(recent.count)

                // Fallback elevation tracking via GPS when device barometer is absent
                if !hasBarometerUpdate && sample.verticalAccuracyM > 0 && sample.verticalAccuracyM <= 15.0 {
                    gpsAltHysteresis.update(altitudeM: sample.altitudeM)
                    cumulativeElevationGainM = gpsAltHysteresis.gainM
                    cumulativeElevationLossM = gpsAltHysteresis.lossM
                }
            }
        }

        let elapsedSinceFlush = Date().timeIntervalSince(lastFlushDate)
        if pendingBatch.count >= Self.flushBatchThreshold || elapsedSinceFlush >= Self.flushIntervalSeconds {
            flushPendingBatch()
        }
        emitTelemetry()
    }

    private func recomputeAllFromRawPoints() {
        let segs = CardioEngine.filterSegments([rawPoints], activity: activityKind)
        routeSegments = segs.isEmpty ? [[]] : segs
        filteredPoints = segs.flatMap { $0 }
        var dist = 0.0
        var peak = 0.0
        for seg in segs where seg.count >= 2 {
            for i in 1..<seg.count {
                dist += SpeedEngine.haversineMeters(seg[i - 1], seg[i])
                peak = max(peak, seg[i].speedMps)
            }
        }
        totalDistanceMeters = dist
        maxSpeedMps = peak
        if let first = filteredPoints.first, let last = filteredPoints.last {
            accumulatedMovingSeconds = max(0.0, Double(last.timestampMs - first.timestampMs) / 1000.0)
        }
    }

    private func emitTelemetry() {
        let movSec = currentMovingSeconds
        let elapSec = currentElapsedSeconds
        let paceSecPerKm: Double? = currentSpeedMps > 0.3 ? (1000.0 / currentSpeedMps) : nil
        let nonEmptySegments = routeSegments.filter { !$0.isEmpty }
        let snapshot = RunTelemetrySnapshot(
            sessionId: currentSessionId,
            activityKind: activityKind,
            isRunning: isTracking,
            isPaused: effectivePaused,
            isManuallyPaused: isManuallyPaused,
            isLowPowerModeEnabled: isLowPowerModeEnabled,
            distanceMeters: totalDistanceMeters,
            movingSeconds: movSec,
            elapsedSeconds: elapSec,
            currentPaceSecPerKm: paceSecPerKm,
            currentSpeedMps: currentSpeedMps,
            maxSpeedKmh: maxSpeedMps * 3.6,
            elevationGainMeters: cumulativeElevationGainM,
            elevationLossMeters: cumulativeElevationLossM,
            acceptedPointsCount: filteredPoints.count,
            lastHorizontalAccuracyM: lastHorizontalAccuracyM,
            gpsSignalQuality: gpsSignalQuality,
            routeSegments: nonEmptySegments
        )
        onTelemetryUpdate?(snapshot)
    }
}

private extension CLLocationManager {
    func showsBackgroundLocationUpdatesIfAvailable() {
        showsBackgroundLocationIndicator = true
    }
}

extension LocationRunService: CLLocationManagerDelegate {
    nonisolated public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.authorizationStatus = status
            if self.isTracking && (status == .authorizedWhenInUse || status == .authorizedAlways) {
                self.locationManager.allowsBackgroundLocationUpdates = true
                self.locationManager.startUpdatingLocation()
            }
            self.emitTelemetry()
        }
    }

    nonisolated public func locationManager(
        _ manager: CLLocationManager,
        didUpdateLocations locations: [CLLocation]
    ) {
        let now = Date()
        let fresh = locations.filter { abs($0.timestamp.timeIntervalSince(now)) <= 10.0 }
        guard !fresh.isEmpty else { return }

        let samples = fresh.map { loc in
            LocationSample(
                timestampMs: Int64(loc.timestamp.timeIntervalSince1970 * 1000.0),
                lat: loc.coordinate.latitude,
                lon: loc.coordinate.longitude,
                horizontalAccuracyM: loc.horizontalAccuracy,
                verticalAccuracyM: loc.verticalAccuracy,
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
