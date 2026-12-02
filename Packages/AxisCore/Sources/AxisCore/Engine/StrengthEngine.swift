import Foundation

/// Relative strength engine enforcing bounded Epley/Brzycki e1RM (1..10 reps, RIR <= 3)
/// and effective bodyweight leverage loads.
public enum StrengthEngine: Sendable {
    public static func estimate1RM(
        weightKg: Double,
        reps: Int,
        rir: Int
    ) -> OneRMEstimate {
        guard weightKg > 0 else {
            return OneRMEstimate(
                isValid: false,
                epleyKg: nil,
                brzyckiKg: nil,
                classification: "Carga inválida (<= 0 kg)"
            )
        }
        guard (1...10).contains(reps) else {
            return OneRMEstimate(
                isValid: false,
                epleyKg: nil,
                brzyckiKg: nil,
                classification: reps > 10
                    ? "Resistencia-Fuerza (e1RM no calculable para > 10 reps)"
                    : "Repeticiones inválidas (< 1)"
            )
        }
        guard (0...3).contains(rir) else {
            return OneRMEstimate(
                isValid: false,
                epleyKg: nil,
                brzyckiKg: nil,
                classification: "Fuera de rango de fuerza máxima (requiere RIR 0–3)"
            )
        }

        if reps == 1 {
            return OneRMEstimate(
                isValid: true,
                epleyKg: weightKg,
                brzyckiKg: weightKg,
                classification: "1RM directo"
            )
        }

        let epley = weightKg * (1.0 + Double(reps) / 30.0)
        let brzycki = weightKg * (36.0 / Double(37 - reps))
        return OneRMEstimate(
            isValid: true,
            epleyKg: epley,
            brzyckiKg: brzycki,
            classification: "e1RM válido (1–10 reps, RIR <= 3)"
        )
    }

    public static func effectiveBodyweightLoad(
        bodyweightKg: Double,
        fraction: Double,
        addedLoadKg: Double = 0.0
    ) -> Double {
        max(0.0, max(0.0, bodyweightKg) * max(0.0, fraction) + addedLoadKg)
    }

    public static func unilateralSymmetryPct(leftLoad: Double, rightLoad: Double) -> Double {
        let hi = max(leftLoad, rightLoad)
        let lo = min(leftLoad, rightLoad)
        guard hi > 0 else { return 100.0 }
        return max(0.0, min(100.0, (lo / hi) * 100.0))
    }

    /// Estimates %1RM from completed reps + RIR using the Helms / Tuchscherer RPE-to-%1RM relationship
    /// (`effectiveRepsToFailure = reps + rir`, bounded to 1...15).
    public static func estimatedPercent1RM(reps: Int, rir: Int) -> Double? {
        guard reps >= 1, (0...5).contains(rir) else { return nil }
        let totalReps = reps + rir
        guard (1...15).contains(totalReps) else { return nil }
        if totalReps == 1 { return 1.0 }
        // Blend Epley and Brzycki implied %1RM (minimizes high-rep Epley drift and low-rep Brzycki skew)
        let epleyPct = 1.0 / (1.0 + Double(totalReps) / 30.0)
        let brzyckiPct = Double(37 - totalReps) / 36.0
        return max(0.55, min(1.0, 0.5 * (epleyPct + brzyckiPct)))
    }

    /// RIR-adjusted estimated 1RM (Helms/Tuchscherer blended Epley/Brzycki).
    /// Accounts for reps in reserve so submaximal RIR 2–3 work is not systematically underestimated.
    public static func estimate1RMRIRAdjusted(
        weightKg: Double,
        reps: Int,
        rir: Int
    ) -> Double? {
        guard weightKg > 0, let pct = estimatedPercent1RM(reps: reps, rir: rir), pct > 0 else {
            return nil
        }
        return weightKg / pct
    }
}
