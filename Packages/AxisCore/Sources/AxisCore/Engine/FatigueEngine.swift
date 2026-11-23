import Foundation

/// Local Muscular Recovery Engine ("Modelo Exponencial de Recuperación Local"):
/// - Mono-exponential recovery with tau = T_90% / 2.303
/// - Delayed eccentric / DOMS wave peaking at 24–48 h
/// - Repeated Bout Effect (1.5x during Weeks 1–3)
/// - Bounded ±20% readiness modulation without distorting tissue tau
public enum FatigueEngine: Sendable {
    public static func clampReadinessMultiplier(_ raw: Double) -> Double {
        min(1.20, max(0.80, raw))
    }

    public static func localRecoveryRemaining(
        initialFatigue: Double,
        hoursElapsed: Double,
        t90Hours: Double,
        eccentricAmplitude: Double = 0.0,
        eccentricPeakHours: Double = 24.0,
        isWeeks1To3: Bool = false,
        readinessMultiplier: Double = 1.0
    ) -> Double {
        let t = max(0.0, hoursElapsed)
        let tau = max(0.1, t90Hours) / 2.303
        let acute = max(0.0, initialFatigue) * exp(-t / tau)

        let tauPeak = min(48.0, max(12.0, eccentricPeakHours))
        let doms = max(0.0, eccentricAmplitude) * (t / tauPeak) * exp(1.0 - t / tauPeak)

        let rbeFactor = isWeeks1To3 ? 1.5 : 1.0
        let clampedReadiness = clampReadinessMultiplier(readinessMultiplier)
        let burdenScale = 2.0 - clampedReadiness

        return max(0.0, (acute + doms) * rbeFactor * burdenScale)
    }
}
