import Foundation
import CoreMotion
import AxisCore

public struct DailyStepDeduplicationSummary: Sendable, Equatable {
    public let logicalDate: String
    public let totalPedometerSteps: Int
    public let runStepsDuringIntervals: Int
    public let netNeatSteps: Int
}

/// CoreMotion sensor coordinator:
/// - `CMPedometer` 7-day backfill + running interval deduplication via `EnergyEngine`
/// - Live running cadence monitoring (`< 165 spm` cue trigger)
/// - `CMAltimeter` relative elevation smoothed in 30–50 m horizontal segments -> `EnergyEngine.minettiNetRunningCost`
/// - `CMMotionActivityManager` stationary auto-pause detection
public final class MotionPedometerService: @unchecked Sendable {
    public static let maxBackfillDays = 7
    public static let lowCadenceThresholdSpm = 165.0
    public static let altimeterSegmentMeters = 40.0

    private let pedometer = CMPedometer()
    private let altimeter = CMAltimeter()
    private let activityManager = CMMotionActivityManager()
    private let motionManager = CMMotionManager()
    private let queue: OperationQueue
    private let lock = NSLock()

    private var _latestCadenceSpm: Double?
    private var _relativeAltitudeM: Double = 0.0
    private var _slopeSegments: [RunSlopeSegment] = []
    private var lastSegmentDistanceM: Double = 0.0
    private var lastSegmentAltitudeM: Double = 0.0
    private var stationarySince: Date?

    public var onCadenceSample: (@Sendable (Double) -> Void)?
    public var onStationaryStateChanged: (@Sendable (Bool) -> Void)?
    public var onElevationChanged: (@Sendable (Double) -> Void)?

    public init() {
        let opQueue = OperationQueue()
        opQueue.name = "com.guzzfit.app.coremotion"
        opQueue.maxConcurrentOperationCount = 1
        self.queue = opQueue
    }

    public var latestCadenceSpm: Double? {
        lock.withLock { _latestCadenceSpm }
    }

    public var currentRelativeAltitudeM: Double {
        lock.withLock { _relativeAltitudeM }
    }

    public var accumulatedSlopeSegments: [RunSlopeSegment] {
        lock.withLock { _slopeSegments }
    }

    // MARK: - 7-Day CMPedometer Backfill & Run Deduplication

    public func backfillLast7Days(
        now: Date = Date(),
        cutoffHour: Int = 4,
        runIntervals: [(start: Date, end: Date)] = []
    ) async -> [DailyStepDeduplicationSummary] {
        guard CMPedometer.isStepCountingAvailable() else { return [] }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = LogicalClock.buenosAiresTimeZone

        let clampedCutoff = min(23, max(0, cutoffHour))
        let currentHour = calendar.component(.hour, from: now)
        let todayMidnight = calendar.startOfDay(for: now)
        let baseMidnight: Date
        if currentHour < clampedCutoff,
           let previousMidnight = calendar.date(byAdding: .day, value: -1, to: todayMidnight) {
            baseMidnight = previousMidnight
        } else {
            baseMidnight = todayMidnight
        }
        let currentLogicalDayStart = calendar.date(byAdding: .hour, value: clampedCutoff, to: baseMidnight) ?? baseMidnight

        var results: [DailyStepDeduplicationSummary] = []
        let daysToFetch = min(Self.maxBackfillDays, 7)

        for offset in (0..<daysToFetch).reversed() {
            guard let dayStart = calendar.date(byAdding: .day, value: -offset, to: currentLogicalDayStart),
                  let nextDayStart = calendar.date(byAdding: .day, value: 1, to: dayStart) else {
                continue
            }
            let dayEnd = min(now, nextDayStart)
            guard dayEnd > dayStart else { continue }

            let totalSteps = await querySteps(from: dayStart, to: dayEnd)
            var runSteps = 0
            for interval in runIntervals {
                let overlapStart = max(dayStart, interval.start)
                let overlapEnd = min(dayEnd, interval.end)
                if overlapEnd > overlapStart {
                    runSteps += await querySteps(from: overlapStart, to: overlapEnd)
                }
            }

            let netNeat = EnergyEngine.deduplicatePedometerSteps(
                totalDailySteps: totalSteps,
                runStepsDuringIntervals: runSteps
            )
            results.append(
                DailyStepDeduplicationSummary(
                    logicalDate: LogicalClock.logicalDay(for: dayStart, cutoffHour: clampedCutoff),
                    totalPedometerSteps: totalSteps,
                    runStepsDuringIntervals: runSteps,
                    netNeatSteps: netNeat
                )
            )
        }
        return results
    }

    private func querySteps(from start: Date, to end: Date) async -> Int {
        await withCheckedContinuation { continuation in
            pedometer.queryPedometerData(from: start, to: end) { data, _ in
                continuation.resume(returning: data?.numberOfSteps.intValue ?? 0)
            }
        }
    }

    // MARK: - Active Run Telemetry (Cadence + CMAltimeter + CMMotionActivityManager)

    public func startActiveRunTelemetry(from runStartDate: Date = Date()) {
        lock.withLock {
            _latestCadenceSpm = nil
            _relativeAltitudeM = 0.0
            _slopeSegments = []
            lastSegmentDistanceM = 0.0
            lastSegmentAltitudeM = 0.0
            stationarySince = nil
        }

        if CMPedometer.isCadenceAvailable() {
            pedometer.startUpdates(from: runStartDate) { [weak self] data, _ in
                guard let self, let rawCadencePerSec = data?.currentCadence?.doubleValue else { return }
                let spm = rawCadencePerSec * 60.0
                self.lock.withLock {
                    self._latestCadenceSpm = spm
                }
                self.onCadenceSample?(spm)
            }
        }

        if CMAltimeter.isRelativeAltitudeAvailable() {
            altimeter.startRelativeAltitudeUpdates(to: queue) { [weak self] altitudeData, _ in
                guard let self, let relAlt = altitudeData?.relativeAltitude.doubleValue else { return }
                self.lock.withLock {
                    self._relativeAltitudeM = relAlt
                }
                self.onElevationChanged?(relAlt)
            }
        }

        if CMMotionActivityManager.isActivityAvailable() {
            activityManager.startActivityUpdates(to: queue) { [weak self] activity in
                guard let self, let activity else { return }
                self.handleMotionActivity(activity)
            }
        }
    }

    public func stopActiveRunTelemetry() {
        pedometer.stopUpdates()
        altimeter.stopRelativeAltitudeUpdates()
        activityManager.stopActivityUpdates()
        motionManager.stopDeviceMotionUpdates()
    }

    /// Emits a `RunSlopeSegment` every 30–50 m of horizontal GPS distance for Minetti energy calculation.
    public func recordHorizontalDistanceProgress(totalDistanceMeters: Double) {
        let segment: RunSlopeSegment? = lock.withLock {
            let deltaD = totalDistanceMeters - lastSegmentDistanceM
            guard deltaD >= Self.altimeterSegmentMeters else { return nil }
            let deltaH = _relativeAltitudeM - lastSegmentAltitudeM
            lastSegmentDistanceM = totalDistanceMeters
            lastSegmentAltitudeM = _relativeAltitudeM
            let seg = RunSlopeSegment(distanceKm: deltaD / 1000.0, elevationDeltaM: deltaH)
            _slopeSegments.append(seg)
            return seg
        }
        _ = segment
    }

    public func computeMinettiRunningKcal(massKg: Double) -> Double {
        let segments = lock.withLock { _slopeSegments }
        return EnergyEngine.minettiNetRunningCost(massKg: massKg, segments: segments)
    }

    public func computeCardioKcal(
        activity: CardioActivityKind,
        massKg: Double,
        distanceKm: Double,
        movingSeconds: Double,
        elevationGainM: Double,
        elevationLossM: Double
    ) -> Double {
        let segments = lock.withLock { _slopeSegments }
        return CardioEngine.estimateCaloriesKcal(
            activity: activity,
            massKg: massKg,
            distanceKm: distanceKm,
            movingSeconds: movingSeconds,
            elevationGainM: elevationGainM,
            elevationLossM: elevationLossM,
            slopeSegments: segments
        )
    }

    public func startSprintReactionMonitor(onMovementDetected: @escaping @Sendable (TimeInterval) -> Void) {
        guard motionManager.isDeviceMotionAvailable else { return }
        motionManager.deviceMotionUpdateInterval = 0.01 // 100 Hz
        let startedAt = Date()
        motionManager.startDeviceMotionUpdates(to: queue) { [weak self] motion, _ in
            guard let motion else { return }
            let acc = motion.userAcceleration
            let magnitude = sqrt(acc.x * acc.x + acc.y * acc.y + acc.z * acc.z)
            if magnitude > 0.35 {
                let reaction = Date().timeIntervalSince(startedAt)
                self?.motionManager.stopDeviceMotionUpdates()
                onMovementDetected(reaction)
            }
        }
    }

    private func handleMotionActivity(_ activity: CMMotionActivity) {
        let now = Date()
        if activity.stationary && activity.confidence != .low {
            let shouldAutoPause: Bool = lock.withLock {
                if stationarySince == nil {
                    stationarySince = now
                    return false
                }
                return now.timeIntervalSince(stationarySince ?? now) >= 4.0
            }
            if shouldAutoPause {
                onStationaryStateChanged?(true)
            }
        } else if activity.running || activity.walking || activity.cycling {
            let wasPaused: Bool = lock.withLock {
                let paused = stationarySince != nil
                stationarySince = nil
                return paused
            }
            if wasPaused {
                onStationaryStateChanged?(false)
            }
        }
    }
}
