import Foundation

/// Exact symmetric plate-loader calculator and safe +10 kg barbell progression gate.
public enum PlateLoader: Sendable {
    public static func reachableLoads(mode: LoadMode, profile: EquipmentProfile) -> [Double] {
        switch mode {
        case .barbell:
            guard profile.barbellKg > 0 else { return [] }
            let pairDenominations = profile.platesKg
                .filter { $0.key > 0 && $0.value >= 2 }
                .map { (weight: $0.key, maxPerSleeve: $0.value / 2) }
                .sorted { $0.weight < $1.weight }
            var sums: Set<Double> = [roundHalfKg(profile.barbellKg)]
            for item in pairDenominations {
                let current = sums
                for k in 1...item.maxPerSleeve {
                    let delta = Double(k) * 2.0 * item.weight
                    for base in current {
                        sums.insert(roundHalfKg(base + delta))
                    }
                }
            }
            return sums.sorted()

        case .twoDumbbells:
            guard profile.dumbbellCount >= 2, profile.dumbbellHandleKg > 0 else { return [] }
            let quadDenominations = profile.platesKg
                .filter { $0.key > 0 && $0.value >= 4 }
                .map { (weight: $0.key, maxPerSleeve: min(profile.maxPlatesPerDumbbellSleeve, $0.value / 4)) }
                .filter { $0.maxPerSleeve >= 1 }
                .sorted { $0.weight < $1.weight }
            return enumerateSleeveLoads(
                handleKg: profile.dumbbellHandleKg,
                denominations: quadDenominations,
                maxPlatesPerSleeve: profile.maxPlatesPerDumbbellSleeve
            )

        case .oneDumbbell:
            guard profile.dumbbellCount >= 1, profile.dumbbellHandleKg > 0 else { return [] }
            let pairDenominations = profile.platesKg
                .filter { $0.key > 0 && $0.value >= 2 }
                .map { (weight: $0.key, maxPerSleeve: min(profile.maxPlatesPerDumbbellSleeve, $0.value / 2)) }
                .filter { $0.maxPerSleeve >= 1 }
                .sorted { $0.weight < $1.weight }
            return enumerateSleeveLoads(
                handleKg: profile.dumbbellHandleKg,
                denominations: pairDenominations,
                maxPlatesPerSleeve: profile.maxPlatesPerDumbbellSleeve
            )

        case .loosePlate:
            return profile.platesKg
                .filter { $0.key > 0 && $0.value >= 1 }
                .map { roundHalfKg($0.key) }
                .sorted()

        case .bodyweight:
            return [0.0]
        }
    }

    public struct PlateBreakdownResult: Codable, Sendable, Equatable {
        public var targetKg: Double
        public var achievedKg: Double
        public var barOrHandleKg: Double
        public var platesPerSide: [Double]
        public var summaryText: String

        public init(
            targetKg: Double,
            achievedKg: Double,
            barOrHandleKg: Double,
            platesPerSide: [Double],
            summaryText: String
        ) {
            self.targetKg = targetKg
            self.achievedKg = achievedKg
            self.barOrHandleKg = barOrHandleKg
            self.platesPerSide = platesPerSide
            self.summaryText = summaryText
        }
    }

    /// Computes exact per-side plate breakdown respecting the active `EquipmentProfile` inventory.
    public static func plateBreakdown(
        targetKg: Double,
        mode: LoadMode,
        profile: EquipmentProfile
    ) -> PlateBreakdownResult {
        let achieved = nearestReachable(targetKg: targetKg, mode: mode, profile: profile)
        switch mode {
        case .bodyweight:
            return PlateBreakdownResult(
                targetKg: targetKg,
                achievedKg: 0.0,
                barOrHandleKg: 0.0,
                platesPerSide: [],
                summaryText: "Peso corporal"
            )
        case .loosePlate:
            let plate = achieved > 0 ? [achieved] : []
            return PlateBreakdownResult(
                targetKg: targetKg,
                achievedKg: achieved,
                barOrHandleKg: 0.0,
                platesPerSide: plate,
                summaryText: achieved > 0 ? String(format: "1 disco de %.2g kg", achieved) : "Sin disco"
            )
        case .barbell, .oneDumbbell, .twoDumbbells:
            let base = (mode == .barbell) ? profile.barbellKg : profile.dumbbellHandleKg
            let divisor = (mode == .twoDumbbells) ? 4 : 2
            let maxPerSleeveCap = (mode == .barbell) ? 12 : profile.maxPlatesPerDumbbellSleeve
            var remainingPerSide = max(0.0, (achieved - base) / 2.0)

            let sortedDenoms = profile.platesKg
                .filter { $0.key > 0 && $0.value >= divisor }
                .map { (weight: $0.key, maxCount: min(maxPerSleeveCap, $0.value / divisor)) }
                .sorted { $0.weight > $1.weight }

            var perSide: [Double] = []
            for item in sortedDenoms {
                var used = 0
                while used < item.maxCount && perSide.count < maxPerSleeveCap && remainingPerSide + 0.01 >= item.weight {
                    perSide.append(item.weight)
                    remainingPerSide -= item.weight
                    used += 1
                }
            }

            let groupedText: String
            if perSide.isEmpty {
                groupedText = mode == .barbell
                    ? String(format: "Solo barra (%.1f kg)", base)
                    : String(format: "Solo mancuerna (%.1f kg)", base)
            } else {
                var counts: [(Double, Int)] = []
                for p in perSide {
                    if let idx = counts.firstIndex(where: { abs($0.0 - p) < 0.01 }) {
                        counts[idx].1 += 1
                    } else {
                        counts.append((p, 1))
                    }
                }
                let parts = counts.map { item in
                    let wStr = item.0.truncatingRemainder(dividingBy: 1.0) == 0
                        ? String(format: "%.0f", item.0)
                        : String(format: "%.2g", item.0)
                    return "\(item.1)×\(wStr) kg"
                }
                groupedText = "Por lado: \(parts.joined(separator: " + "))"
            }

            return PlateBreakdownResult(
                targetKg: targetKg,
                achievedKg: achieved,
                barOrHandleKg: base,
                platesPerSide: perSide,
                summaryText: groupedText
            )
        }
    }

    public static func nearestReachable(
        targetKg: Double,
        mode: LoadMode,
        profile: EquipmentProfile
    ) -> Double {
        let loads = reachableLoads(mode: mode, profile: profile)
        guard let first = loads.first else { return 0.0 }
        return loads.min { abs($0 - targetKg) < abs($1 - targetKg) } ?? first
    }

    public static func canAdvanceBarbellLoad(
        from: Double,
        to: Double,
        e1RM: Double,
        lumbarCompensating: Bool
    ) -> LoadAdvanceDecision {
        let required = 1.15 * to
        let microplates = microplateRecommendations(from: from, to: to)
        let alternatives = [
            "Aumentar repeticiones objetivo (+1–2 reps por serie)",
            "Usar tempo excéntrico controlado (3–4 s) o pausa isométrica (2 s)",
            "Progresar con palanca unilateral (Split Squat / Búlgara / Remo apoyado)",
        ]

        if lumbarCompensating {
            return LoadAdvanceDecision(
                allowed: false,
                requiredE1RMKg: required,
                reason: "Bloqueado: compensación o molestia lumbar activa. Prohibido subir carga.",
                recommendedMicroplatesKg: microplates,
                progressionAlternatives: alternatives
            )
        }

        if to <= from {
            return LoadAdvanceDecision(
                allowed: true,
                requiredE1RMKg: required,
                reason: "Descarga o mantenimiento habilitado.",
                recommendedMicroplatesKg: [],
                progressionAlternatives: []
            )
        }

        if e1RM >= required {
            return LoadAdvanceDecision(
                allowed: true,
                requiredE1RMKg: required,
                reason: "Salto habilitado: e1RM >= 1.15x de la nueva carga y sin compensación lumbar.",
                recommendedMicroplatesKg: [],
                progressionAlternatives: []
            )
        }

        return LoadAdvanceDecision(
            allowed: false,
            requiredE1RMKg: required,
            reason: String(
                format: "Salto bloqueado: e1RM actual (%.1f kg) < 1.15x nueva carga (%.1f kg).",
                e1RM,
                required
            ),
            recommendedMicroplatesKg: microplates,
            progressionAlternatives: alternatives
        )
    }

    public static func microplateRecommendations(from: Double, to: Double) -> [Double] {
        guard from > 0, to > from else { return [] }
        let jumpRatio = (to - from) / from
        return jumpRatio > 0.10 ? [1.25, 2.5] : []
    }

    private static func enumerateSleeveLoads(
        handleKg: Double,
        denominations: [(weight: Double, maxPerSleeve: Int)],
        maxPlatesPerSleeve: Int
    ) -> [Double] {
        var states: [(weight: Double, plateCount: Int)] = [(roundHalfKg(handleKg), 0)]
        for item in denominations {
            let current = states
            for k in 1...item.maxPerSleeve {
                let delta = Double(k) * 2.0 * item.weight
                for state in current {
                    let nextCount = state.plateCount + k
                    if nextCount <= maxPlatesPerSleeve {
                        states.append((roundHalfKg(state.weight + delta), nextCount))
                    }
                }
            }
        }
        return Set(states.map(\.weight)).sorted()
    }

    private static func roundHalfKg(_ value: Double) -> Double {
        (value * 100.0).rounded() / 100.0
    }
}
