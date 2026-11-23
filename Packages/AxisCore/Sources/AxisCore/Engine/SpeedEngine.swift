import Foundation

/// Speed Pillar Engine: prohibits GPS for sprints < 100 m / Vmax, computes 240 fps
/// MySprint velocities, filters GPS accuracy/acceleration noise, and trims 200 m route ends.
public enum SpeedEngine: Sendable {
    public static func validateSprintMeasurement(
        distanceMeters: Double,
        source: SprintSource
    ) -> SprintMeasurementValidation {
        switch source {
        case .gps:
            if distanceMeters < 100.0 {
                return SprintMeasurementValidation(
                    allowed: false,
                    reason: "GPS prohibido para sprints < 100 m o Vmax instantánea (error ±27–54%). Usar 240 fps."
                )
            }
            return SprintMeasurementValidation(
                allowed: true,
                reason: distanceMeters < 400.0
                    ? "Permitido con salvedad; preferir cronómetro medido hasta 400 m."
                    : "GPS habilitado para carrera aeróbica >= 400 m."
            )

        case .video240fps:
            let ok = distanceMeters > 0.0
            return SprintMeasurementValidation(
                allowed: ok,
                reason: ok
                    ? "MySprint 240 fps (4.17 ms/frame) habilitado."
                    : "La distancia debe ser > 0 m."
            )

        case .manualStopwatch:
            let ok = distanceMeters >= 40.0
            return SprintMeasurementValidation(
                allowed: ok,
                reason: ok
                    ? "Cronómetro en pista medida habilitado (>= 40 m)."
                    : "Para < 40 m usar video 240 fps."
            )
        }
    }

    public static func compute240fpsSprint(
        distanceMeters: Double,
        startFrame: Int,
        endFrame: Int,
        fps: Double = 240.0
    ) -> Sprint240FPSResult {
        let frameCount = endFrame - startFrame
        guard frameCount > 0, distanceMeters > 0.0, fps > 0.0 else {
            return Sprint240FPSResult(
                isValid: false,
                frameCount: max(0, frameCount),
                timeSeconds: 0.0,
                velocityMps: 0.0,
                speedKmh: 0.0
            )
        }
        let timeSec = Double(frameCount) / fps
        let velocity = distanceMeters / timeSec
        return Sprint240FPSResult(
            isValid: true,
            frameCount: frameCount,
            timeSeconds: timeSec,
            velocityMps: velocity,
            speedKmh: velocity * 3.6
        )
    }

    public static func filterGPSPoints(_ points: [RunGPSPoint]) -> [RunGPSPoint] {
        guard !points.isEmpty else { return [] }
        var accepted: [RunGPSPoint] = []
        accepted.reserveCapacity(points.count)

        for pt in points {
            guard pt.horizontalAccuracyM > 0.0,
                  pt.horizontalAccuracyM <= 8.0,
                  pt.speedMps >= 0.0,
                  pt.speedMps <= 12.5 else {
                continue
            }

            if let prevAccepted = accepted.last {
                let dtAcc = Double(pt.timestampMs - prevAccepted.timestampMs) / 1000.0
                if dtAcc <= 0.0 || abs(pt.speedMps - prevAccepted.speedMps) / dtAcc > 6.0 {
                    continue
                }
            }

            accepted.append(pt)
        }

        return accepted
    }

    public static func trimExportRoute(
        _ points: [RunGPSPoint],
        trimMeters: Double = 200.0
    ) -> [RunGPSPoint] {
        guard trimMeters > 0.0 else { return points }
        guard points.count >= 3 else { return [] }

        var distFromStart = Array(repeating: 0.0, count: points.count)
        for i in 1..<points.count {
            distFromStart[i] = distFromStart[i - 1] + haversineMeters(points[i - 1], points[i])
        }

        var distFromEnd = Array(repeating: 0.0, count: points.count)
        for i in stride(from: points.count - 2, through: 0, by: -1) {
            distFromEnd[i] = distFromEnd[i + 1] + haversineMeters(points[i], points[i + 1])
        }

        var result: [RunGPSPoint] = []
        result.reserveCapacity(points.count)
        for i in points.indices {
            if distFromStart[i] > trimMeters && distFromEnd[i] > trimMeters {
                result.append(points[i])
            }
        }
        return result
    }

    public static func haversineMeters(_ a: RunGPSPoint, _ b: RunGPSPoint) -> Double {
        let earthRadiusM = 6_371_000.0
        let degToRad = Double.pi / 180.0
        let dLat = (b.lat - a.lat) * degToRad
        let dLon = (b.lon - a.lon) * degToRad
        let lat1 = a.lat * degToRad
        let lat2 = b.lat * degToRad

        let sinHalfLat = sin(dLat / 2.0)
        let sinHalfLon = sin(dLon / 2.0)
        let h = sinHalfLat * sinHalfLat + cos(lat1) * cos(lat2) * sinHalfLon * sinHalfLon
        let c = 2.0 * atan2(sqrt(h), sqrt(max(0.0, 1.0 - h)))
        return earthRadiusM * c
    }
}
