import Foundation

public enum CardioActivityKind: String, Codable, Sendable, CaseIterable, Identifiable {
    case running = "correr"
    case walking = "caminar"
    case cycling = "bici"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .running: return "Correr"
        case .walking: return "Caminar"
        case .cycling: return "Bici"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .running: return "figure.run"
        case .walking: return "figure.walk"
        case .cycling: return "figure.outdoor.cycle"
        }
    }

    public var maxSpeedMps: Double {
        switch self {
        case .running: return 11.5
        case .walking: return 3.8
        case .cycling: return 28.0
        }
    }

    public var maxAccuracyM: Double {
        switch self {
        case .running: return 22.0
        case .walking: return 25.0
        case .cycling: return 28.0
        }
    }

    public var usesSpeedKmhPrimary: Bool {
        self == .cycling
    }
}

public enum GPSSignalQuality: String, Codable, Sendable, Equatable {
    case searching = "Buscando GPS…"
    case excellent = "GPS Óptimo"
    case good = "GPS Bueno"
    case weak = "GPS Débil"
    case denied = "Sin permiso GPS"
}

public struct CardioSplit: Codable, Sendable, Equatable, Identifiable {
    public var id: Int
    public var distanceMeters: Double
    public var durationSeconds: Double
    public var paceSecPerKm: Double
    public var speedKmh: Double
    public var elevationDeltaM: Double

    public init(
        id: Int,
        distanceMeters: Double,
        durationSeconds: Double,
        paceSecPerKm: Double,
        speedKmh: Double,
        elevationDeltaM: Double
    ) {
        self.id = id
        self.distanceMeters = distanceMeters
        self.durationSeconds = durationSeconds
        self.paceSecPerKm = paceSecPerKm
        self.speedKmh = speedKmh
        self.elevationDeltaM = elevationDeltaM
    }
}

public struct CardioSessionRecord: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var logicalDate: String
    public var startedAtMs: Int64
    public var finishedAtMs: Int64
    public var activity: CardioActivityKind
    public var distanceKm: Double
    public var movingSeconds: Double
    public var elapsedSeconds: Double
    public var avgPaceSecPerKm: Double?
    public var avgSpeedKmh: Double
    public var maxSpeedKmh: Double
    public var elevationGainM: Double
    public var elevationLossM: Double
    public var caloriesKcal: Double
    public var avgCadenceSpm: Double?
    public var surface: String
    public var heelLiftWorn: Bool
    public var splits: [CardioSplit]
    public var routeSegments: [[RunGPSPoint]]
    public var photoFilename: String?

    public init(
        id: String,
        logicalDate: String,
        startedAtMs: Int64,
        finishedAtMs: Int64,
        activity: CardioActivityKind,
        distanceKm: Double,
        movingSeconds: Double,
        elapsedSeconds: Double,
        avgPaceSecPerKm: Double?,
        avgSpeedKmh: Double,
        maxSpeedKmh: Double,
        elevationGainM: Double,
        elevationLossM: Double,
        caloriesKcal: Double,
        avgCadenceSpm: Double?,
        surface: String,
        heelLiftWorn: Bool,
        splits: [CardioSplit],
        routeSegments: [[RunGPSPoint]],
        photoFilename: String? = nil
    ) {
        self.id = id
        self.logicalDate = logicalDate
        self.startedAtMs = startedAtMs
        self.finishedAtMs = finishedAtMs
        self.activity = activity
        self.distanceKm = distanceKm
        self.movingSeconds = movingSeconds
        self.elapsedSeconds = elapsedSeconds
        self.avgPaceSecPerKm = avgPaceSecPerKm
        self.avgSpeedKmh = avgSpeedKmh
        self.maxSpeedKmh = maxSpeedKmh
        self.elevationGainM = elevationGainM
        self.elevationLossM = elevationLossM
        self.caloriesKcal = caloriesKcal
        self.avgCadenceSpm = avgCadenceSpm
        self.surface = surface
        self.heelLiftWorn = heelLiftWorn
        self.splits = splits
        self.routeSegments = routeSegments
        self.photoFilename = photoFilename
    }
}

/// Deadband hysteresis tracker eliminating barometric/GPS micro-noise on flat streets.
public struct ElevationHysteresisTracker: Sendable, Equatable {
    public let thresholdM: Double
    public private(set) var pivotAltitudeM: Double?
    public private(set) var gainM: Double = 0.0
    public private(set) var lossM: Double = 0.0

    public init(thresholdM: Double = 2.5) {
        self.thresholdM = max(0.5, thresholdM)
    }

    public mutating func update(altitudeM: Double) {
        guard altitudeM.isFinite else { return }
        guard let pivot = pivotAltitudeM else {
            pivotAltitudeM = altitudeM
            return
        }
        let delta = altitudeM - pivot
        if delta >= thresholdM {
            gainM += delta
            pivotAltitudeM = altitudeM
        } else if delta <= -thresholdM {
            lossM += abs(delta)
            pivotAltitudeM = altitudeM
        }
    }

    public mutating func reset() {
        pivotAltitudeM = nil
        gainM = 0.0
        lossM = 0.0
    }
}

public struct EvaluatedGPSPoint: Sendable, Equatable {
    public let point: RunGPSPoint
    public let deltaMeters: Double
    public let impliedSpeedMps: Double
}

/// Offline-first multi-sport GPS, elevation, split, calorie, and GPX 1.1 engine.
public enum CardioEngine: Sendable {
    /// Evaluates a single incoming GPS sample against the previous accepted point in the active segment.
    /// Returns `nil` when the point is noisy, stale, stationary drift, or a teleportation glitch.
    public static func evaluateNextPoint(
        _ candidate: RunGPSPoint,
        previousAccepted: RunGPSPoint?,
        activity: CardioActivityKind
    ) -> EvaluatedGPSPoint? {
        guard candidate.horizontalAccuracyM > 0.0,
              candidate.horizontalAccuracyM <= activity.maxAccuracyM,
              candidate.lat.isFinite,
              candidate.lon.isFinite else {
            return nil
        }

        guard let prev = previousAccepted else {
            let clampedSpeed = (candidate.speedMps >= 0.0 && candidate.speedMps <= activity.maxSpeedMps) ? candidate.speedMps : 0.0
            let first = RunGPSPoint(
                timestampMs: candidate.timestampMs,
                lat: candidate.lat,
                lon: candidate.lon,
                horizontalAccuracyM: candidate.horizontalAccuracyM,
                speedMps: clampedSpeed,
                altitudeM: candidate.altitudeM
            )
            return EvaluatedGPSPoint(point: first, deltaMeters: 0.0, impliedSpeedMps: clampedSpeed)
        }

        let dtSec = Double(candidate.timestampMs - prev.timestampMs) / 1000.0
        guard dtSec > 0.0 else { return nil }

        let rawDistM = SpeedEngine.haversineMeters(prev, candidate)
        let impliedSpeed = rawDistM / dtSec

        // Stationary drift deadband (ignore GPS jitter while stopped at a corner)
        let driftFloorM = max(2.5, candidate.horizontalAccuracyM * 0.35)
        if rawDistM < driftFloorM && candidate.speedMps < 0.6 {
            return nil
        }

        // Anti-teleport & anti-acceleration spike
        if impliedSpeed > activity.maxSpeedMps {
            return nil
        }
        let maxAccel = activity == .cycling ? 10.0 : 6.5
        let prevSpeed = max(0.0, prev.speedMps)
        if abs(impliedSpeed - prevSpeed) / dtSec > maxAccel && dtSec < 5.0 {
            return nil
        }

        // Light 1D EMA smoothing for clean corner traces without cutting turns
        let smoothedLat: Double
        let smoothedLon: Double
        if dtSec <= 4.0 {
            let alpha = max(0.35, min(0.85, 1.0 - candidate.horizontalAccuracyM / 35.0))
            smoothedLat = prev.lat + alpha * (candidate.lat - prev.lat)
            smoothedLon = prev.lon + alpha * (candidate.lon - prev.lon)
        } else {
            smoothedLat = candidate.lat
            smoothedLon = candidate.lon
        }

        let resolvedSpeed = (candidate.speedMps > 0.2 && candidate.speedMps <= activity.maxSpeedMps)
            ? candidate.speedMps
            : impliedSpeed

        let accepted = RunGPSPoint(
            timestampMs: candidate.timestampMs,
            lat: smoothedLat,
            lon: smoothedLon,
            horizontalAccuracyM: candidate.horizontalAccuracyM,
            speedMps: resolvedSpeed,
            altitudeM: candidate.altitudeM
        )
        let finalDistM = SpeedEngine.haversineMeters(prev, accepted)
        return EvaluatedGPSPoint(point: accepted, deltaMeters: finalDistM, impliedSpeedMps: resolvedSpeed)
    }

    /// Filters a list of raw GPS segments (preserving pause boundaries) into clean smoothed segments.
    public static func filterSegments(
        _ rawSegments: [[RunGPSPoint]],
        activity: CardioActivityKind
    ) -> [[RunGPSPoint]] {
        rawSegments.compactMap { seg in
            var clean: [RunGPSPoint] = []
            clean.reserveCapacity(seg.count)
            for pt in seg {
                if let eval = evaluateNextPoint(pt, previousAccepted: clean.last, activity: activity) {
                    clean.append(eval.point)
                }
            }
            return clean.isEmpty ? nil : clean
        }
    }

    /// Computes per-kilometer splits across pause-separated segments.
    public static func computeKilometerSplits(segments: [[RunGPSPoint]]) -> [CardioSplit] {
        var splits: [CardioSplit] = []
        var kmIdx = 1
        var accDistM = 0.0
        var accTimeSec = 0.0
        var accElevDeltaM = 0.0

        for seg in segments where seg.count >= 2 {
            for i in 1..<seg.count {
                let a = seg[i - 1]
                let b = seg[i]
                let dM = SpeedEngine.haversineMeters(a, b)
                let dtSec = max(0.0, Double(b.timestampMs - a.timestampMs) / 1000.0)
                let dAlt = b.altitudeM - a.altitudeM

                accDistM += dM
                accTimeSec += dtSec
                accElevDeltaM += dAlt

                while accDistM >= 1000.0 {
                    let ratio = 1000.0 / max(1.0, accDistM)
                    let splitSec = accTimeSec * ratio
                    let splitElev = accElevDeltaM * ratio
                    let spdKmh = splitSec > 0 ? (3600.0 / splitSec) : 0.0
                    splits.append(CardioSplit(
                        id: kmIdx,
                        distanceMeters: 1000.0,
                        durationSeconds: splitSec,
                        paceSecPerKm: splitSec,
                        speedKmh: spdKmh,
                        elevationDeltaM: splitElev
                    ))
                    kmIdx += 1
                    accDistM -= 1000.0
                    accTimeSec -= splitSec
                    accElevDeltaM -= splitElev
                }
            }
        }

        if accDistM >= 100.0 && accTimeSec > 0.0 {
            let pace = accTimeSec / (accDistM / 1000.0)
            let spdKmh = (accDistM / 1000.0) / (accTimeSec / 3600.0)
            splits.append(CardioSplit(
                id: kmIdx,
                distanceMeters: accDistM,
                durationSeconds: accTimeSec,
                paceSecPerKm: pace,
                speedKmh: spdKmh,
                elevationDeltaM: accElevDeltaM
            ))
        }
        return splits
    }

    /// Estimates net metabolic expenditure (kcal) by sport using Minetti polynomials for running/walking
    /// and aerodynamic + rolling + climbing mechanical power (`eta = 0.24`) for cycling.
    public static func estimateCaloriesKcal(
        activity: CardioActivityKind,
        massKg: Double,
        distanceKm: Double,
        movingSeconds: Double,
        elevationGainM: Double,
        elevationLossM: Double,
        slopeSegments: [RunSlopeSegment] = []
    ) -> Double {
        let m = max(35.0, massKg)
        let dKm = max(0.0, distanceKm)
        guard dKm > 0.0 || movingSeconds > 0.0 else { return 0.0 }

        switch activity {
        case .running:
            if !slopeSegments.isEmpty {
                let cost = EnergyEngine.minettiNetRunningCost(massKg: m, segments: slopeSegments)
                if cost > 0 { return cost }
            }
            let netElev = elevationGainM - elevationLossM * 0.35
            return EnergyEngine.minettiNetRunningCost(
                massKg: m,
                segments: [RunSlopeSegment(distanceKm: dKm, elevationDeltaM: netElev)]
            )

        case .walking:
            let segs = slopeSegments.isEmpty
                ? [RunSlopeSegment(distanceKm: dKm, elevationDeltaM: elevationGainM - elevationLossM * 0.3)]
                : slopeSegments
            var total = 0.0
            for seg in segs where seg.distanceKm > 0 {
                let i = min(0.35, max(-0.35, seg.elevationDeltaM / (seg.distanceKm * 1000.0)))
                let i2 = i * i, i3 = i2 * i, i4 = i3 * i, i5 = i4 * i
                // Minetti (2002) walking net energy cost J/(kg*m)
                let crJ = max(1.2, 280.5 * i5 - 58.7 * i4 - 76.8 * i3 + 51.9 * i2 + 19.6 * i + 2.5)
                let crKcalPerKgKm = crJ * (1000.0 / 4184.0)
                total += m * seg.distanceKm * crKcalPerKgKm
            }
            return total

        case .cycling:
            let tSec = max(1.0, movingSeconds)
            let v = max(1.5, (dKm * 1000.0) / tSec)
            let totalMass = m + 10.0 // rider + bike
            let grade = dKm > 0.05 ? max(0.0, elevationGainM / (dKm * 1000.0)) : 0.0
            let aeroW = 0.5 * 1.225 * 0.35 * v * v * v
            let rollingW = 0.005 * totalMass * 9.81 * v
            let climbW = totalMass * 9.81 * v * grade
            let mechW = aeroW + rollingW + climbW
            // Metabolic efficiency ~24%, 1 kcal = 4184 J
            let kcal = (mechW / 0.24) * tSec / 4184.0
            let minAerobicFloor = (tSec / 60.0) * (m * 0.075)
            return max(minAerobicFloor, kcal)
        }
    }

    /// Downsamples route segments uniformly to keep persisted JSON compact (<= maxPointsTotal).
    public static func downsampleRoute(_ segments: [[RunGPSPoint]], maxPointsTotal: Int = 300) -> [[RunGPSPoint]] {
        let total = segments.reduce(0) { $0 + $1.count }
        guard total > maxPointsTotal, maxPointsTotal >= 10 else { return segments }
        let strideStep = max(2, Int(ceil(Double(total) / Double(maxPointsTotal))))
        return segments.map { seg in
            guard seg.count > 2 else { return seg }
            var out: [RunGPSPoint] = []
            for (idx, pt) in seg.enumerated() {
                if idx == 0 || idx == seg.count - 1 || idx % strideStep == 0 {
                    out.append(pt)
                }
            }
            return out
        }
    }

    /// Exports a standard GPX 1.1 document preserving multi-segment pauses and optional 200 m privacy trim.
    public static func exportGPX(session: CardioSessionRecord, privacyTrimMeters: Double = 200.0) -> String {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        let segmentsToExport: [[RunGPSPoint]]
        if privacyTrimMeters > 0.0 {
            let flattened = session.routeSegments.flatMap { $0 }
            let trimmed = SpeedEngine.trimExportRoute(flattened, trimMeters: privacyTrimMeters)
            if trimmed.isEmpty {
                segmentsToExport = []
            } else {
                let allowedTs = Set(trimmed.map(\.timestampMs))
                segmentsToExport = session.routeSegments.compactMap { seg in
                    let kept = seg.filter { allowedTs.contains($0.timestampMs) }
                    return kept.isEmpty ? nil : kept
                }
            }
        } else {
            segmentsToExport = session.routeSegments
        }

        var lines: [String] = [
            "<?xml version=\"1.0\" encoding=\"UTF-8\"?>",
            "<gpx version=\"1.1\" creator=\"Guzzfit\" xmlns=\"http://www.topografix.com/GPX/1/1\">",
            "  <metadata>",
            "    <name>Guzzfit \(session.activity.displayName) · \(session.logicalDate)</name>",
            "    <time>\(iso.string(from: Date(timeIntervalSince1970: Double(session.startedAtMs) / 1000.0)))</time>",
            "  </metadata>",
            "  <trk>",
            "    <name>\(session.activity.displayName) (\(String(format: "%.2f", session.distanceKm)) km)</name>",
            "    <type>\(session.activity.rawValue)</type>",
        ]

        for seg in segmentsToExport where !seg.isEmpty {
            lines.append("    <trkseg>")
            for pt in seg {
                let ts = iso.string(from: Date(timeIntervalSince1970: Double(pt.timestampMs) / 1000.0))
                lines.append("      <trkpt lat=\"\(String(format: "%.6f", pt.lat))\" lon=\"\(String(format: "%.6f", pt.lon))\"><ele>\(String(format: "%.1f", pt.altitudeM))</ele><time>\(ts)</time></trkpt>")
            }
            lines.append("    </trkseg>")
        }

        lines.append("  </trk>")
        lines.append("</gpx>")
        return lines.joined(separator: "\n")
    }
}
