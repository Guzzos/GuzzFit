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
