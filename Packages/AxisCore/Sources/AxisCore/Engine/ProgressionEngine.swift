import Foundation

// MARK: - Auto-Progression, PR Detection, Weekly Volume Zones & Deload Engine

public enum ProgressionActionKind: String, Codable, Sendable, Equatable {
    case increaseLoad = "subir_carga"
    case addReps = "sumar_reps"
    case maintain = "mantener"
    case autoregulateDown = "autoregular"
    case deload = "descarga"
    case baseline = "linea_base"
}

public struct ProgressionSuggestion: Codable, Sendable, Equatable {
    public var action: ProgressionActionKind
    public var suggestedWeightKg: Double
    public var suggestedReps: Int
    public var targetRIR: Int
    public var previousWeightKg: Double?
    public var previousReps: Int?
    public var previousRIR: Int?
    public var previousE1RMKg: Double?
    public var headline: String
    public var detail: String

    public init(
        action: ProgressionActionKind,
        suggestedWeightKg: Double,
        suggestedReps: Int,
        targetRIR: Int,
        previousWeightKg: Double? = nil,
        previousReps: Int? = nil,
        previousRIR: Int? = nil,
        previousE1RMKg: Double? = nil,
        headline: String,
        detail: String
    ) {
        self.action = action
        self.suggestedWeightKg = suggestedWeightKg
        self.suggestedReps = suggestedReps
        self.targetRIR = targetRIR
        self.previousWeightKg = previousWeightKg
        self.previousReps = previousReps
        self.previousRIR = previousRIR
        self.previousE1RMKg = previousE1RMKg
        self.headline = headline
        self.detail = detail
    }
}

public enum PersonalRecordKind: String, Codable, Sendable, Equatable {
    case weight = "PR de Carga"
    case e1RM = "PR de e1RM"
    case setVolume = "PR de Volumen"
}

public struct PersonalRecordHit: Codable, Sendable, Equatable, Identifiable {
    public var id: String { kind.rawValue }
    public var kind: PersonalRecordKind
    public var newValue: Double
    public var previousBest: Double?
    public var label: String

    public init(kind: PersonalRecordKind, newValue: Double, previousBest: Double?, label: String) {
        self.kind = kind
        self.newValue = newValue
        self.previousBest = previousBest
        self.label = label
    }
}

public enum WeeklyVolumeZone: String, Codable, Sendable, Equatable {
    case belowMEV = "Bajo MEV"
    case optimal = "Óptimo"
    case high = "Alto"
    case overMRV = "Sobre MRV"
}

public struct MuscleWeeklyVolumeStatus: Codable, Sendable, Equatable, Identifiable {
    public var id: String { group.rawValue }
    public var group: AnatomicalMuscleGroup
    public var effectiveSets: Double
    public var mev: Double
    public var mav: Double
    public var mrv: Double
    public var zone: WeeklyVolumeZone

    public init(
        group: AnatomicalMuscleGroup,
        effectiveSets: Double,
        mev: Double,
        mav: Double,
        mrv: Double,
        zone: WeeklyVolumeZone
    ) {
        self.group = group
        self.effectiveSets = effectiveSets
        self.mev = mev
        self.mav = mav
        self.mrv = mrv
        self.zone = zone
    }
}

public struct DeloadAssessment: Codable, Sendable, Equatable {
    public var shouldDeload: Bool
    public var consecutiveHardWeeks: Int
    public var musclesOverMRV: [AnatomicalMuscleGroup]
    public var headline: String
    public var detail: String
    public var recommendedVolumeMultiplier: Double
    public var recommendedLoadMultiplier: Double

    public init(
        shouldDeload: Bool,
        consecutiveHardWeeks: Int,
        musclesOverMRV: [AnatomicalMuscleGroup],
        headline: String,
        detail: String,
        recommendedVolumeMultiplier: Double = 0.65,
        recommendedLoadMultiplier: Double = 0.90
    ) {
        self.shouldDeload = shouldDeload
        self.consecutiveHardWeeks = consecutiveHardWeeks
        self.musclesOverMRV = musclesOverMRV
        self.headline = headline
        self.detail = detail
        self.recommendedVolumeMultiplier = recommendedVolumeMultiplier
        self.recommendedLoadMultiplier = recommendedLoadMultiplier
    }
}

/// Symmetry-inspired deterministic Auto-Progression, PR Detection, Smart Rest,
/// Equipment Swap, Weekly MEV/MAV/MRV Volume, and Deload Engine.
public enum ProgressionEngine: Sendable {
    /// Suggests optimal rest seconds based on exercise biomechanics (compound heavy vs accessory/core).
    public static func recommendedRestSeconds(for exercise: ExerciseDefinition?) -> Int {
        guard let ex = exercise else { return 90 }
        let isHeavyCompound = (ex.preferredLoadMode == .barbell && ex.vectors.axial >= 2)
            || ex.primaryMuscles.contains("quads") && !ex.isUnilateral
            || ex.primaryMuscles.contains("hamstrings") && ex.preferredLoadMode == .barbell
        if isHeavyCompound {
            return 150
        }
        let isModerateCompound = ex.primaryMuscles.count >= 2 || ex.synergistMuscles.count >= 2
        if isModerateCompound {
            return 120
        }
        let isSmallOrCore = ex.primaryMuscles.allSatisfy {
            let g = MuscleFatigueEngine.mapCatalogMuscleKey($0)
            return g == .calves || g == .forearms || g == .core || g == .biceps || g == .triceps
        }
        return isSmallOrCore ? 75 : 90
    }

    /// Double-progression + RIR-autoregulated next-session target (Symmetry-inspired, gated by PlateLoader & SpineEngine).
    public static func suggestNextTarget(
        exercise: ExerciseDefinition,
        historySets: [WorkoutSetLog],
        repRange: ClosedRange<Int> = 8...12,
        readinessScore: Double,
        spineTrafficLight: SpineTrafficLight,
        muscleStates: [AnatomicalMuscleGroup: MuscleGroupStatus],
        equipmentProfile: EquipmentProfile,
        deloadActive: Bool = false
    ) -> ProgressionSuggestion {
        let workingHistory = historySets
            .filter { $0.exerciseId == exercise.id && $0.isWorkingSet && $0.reps > 0 }
            .sorted { $0.loggedAtUnixMs < $1.loggedAtUnixMs }

        let reachable = PlateLoader.reachableLoads(mode: exercise.preferredLoadMode, profile: equipmentProfile)

        guard let lastSet = workingHistory.last else {
            let starter = reachable.first(where: { $0 > 0 }) ?? 0.0
            return ProgressionSuggestion(
                action: .baseline,
                suggestedWeightKg: starter,
                suggestedReps: repRange.lowerBound,
                targetRIR: 2,
                headline: starter > 0
                    ? String(format: "Base sugerida: %.1f kg × %d (RIR 2)", starter, repRange.lowerBound)
                    : "Base sugerida: \(repRange.lowerBound) reps (RIR 2)",
                detail: "Primera sesión registrada de este ejercicio. Arrancá controlado con técnica limpia."
            )
        }

        // Group sets from the most recent session of this exercise
        let lastSessionSets = workingHistory.filter { $0.sessionId == lastSet.sessionId }
        let topSet = lastSessionSets.max { lhs, rhs in
            let lScore = lhs.weightKg * (1.0 + Double(lhs.reps) / 30.0)
            let rScore = rhs.weightKg * (1.0 + Double(rhs.reps) / 30.0)
            return lScore < rScore
        } ?? lastSet

        let prevW = topSet.weightKg
        let prevReps = topSet.reps
        let prevRIR = topSet.rir
        let prevE1RM = StrengthEngine.estimate1RMRIRAdjusted(weightKg: prevW, reps: prevReps, rir: prevRIR)

        // Check local muscle fatigue on primary groups
        let worstPrimaryFatigue = exercise.primaryMuscles
            .compactMap { MuscleFatigueEngine.mapCatalogMuscleKey($0) }
            .compactMap { muscleStates[$0]?.combined.fatiguePct }
            .max() ?? 0.0

        // 1. Deload or low readiness / yellow spine autoregulation
        if deloadActive {
            let deloadW = prevW > 0
                ? PlateLoader.nearestReachable(targetKg: prevW * 0.88, mode: exercise.preferredLoadMode, profile: equipmentProfile)
                : 0.0
            let targetW = deloadW > 0 ? deloadW : prevW
            return ProgressionSuggestion(
                action: .deload,
                suggestedWeightKg: targetW,
                suggestedReps: max(repRange.lowerBound, prevReps - 1),
                targetRIR: 3,
                previousWeightKg: prevW,
                previousReps: prevReps,
                previousRIR: prevRIR,
                previousE1RMKg: prevE1RM,
                headline: String(format: "Descarga: %.1f kg × %d (RIR 3)", targetW, max(repRange.lowerBound, prevReps - 1)),
                detail: "Modo descarga activo: reducimos carga ~10–12% y mantenemos RIR 3 para disipar fatiga acumulada."
            )
        }

        if spineTrafficLight == .yellow || readinessScore < 60.0 || worstPrimaryFatigue >= 45.0 {
            let reducedW = prevW > 0
                ? PlateLoader.nearestReachable(targetKg: prevW * 0.92, mode: exercise.preferredLoadMode, profile: equipmentProfile)
                : 0.0
            let targetW = reducedW > 0 ? reducedW : prevW
            return ProgressionSuggestion(
                action: .autoregulateDown,
                suggestedWeightKg: targetW,
                suggestedReps: prevReps,
                targetRIR: 3,
                previousWeightKg: prevW,
                previousReps: prevReps,
                previousRIR: prevRIR,
                previousE1RMKg: prevE1RM,
                headline: String(format: "Autoregulado: %.1f kg × %d (RIR 3)", targetW, prevReps),
                detail: "Preparación o fatiga local moderada: sostené calidad técnica con carga conservadora."
            )
        }

        // 2. Ready to progress load (hit top of rep range with >= 2 RIR, or exceeded range with >= 1 RIR)
        let readyToIncreaseLoad = (prevReps >= repRange.upperBound && prevRIR >= 2)
            || (prevReps >= repRange.upperBound + 1 && prevRIR >= 1)

        if readyToIncreaseLoad, prevW > 0, let nextReachable = reachable.first(where: { $0 > prevW + 0.01 }) {
            let gateE1RM = prevE1RM ?? (prevW * (1.0 + Double(prevReps) / 30.0))
            let gate = PlateLoader.canAdvanceBarbellLoad(
                from: prevW,
                to: nextReachable,
                e1RM: gateE1RM,
                lumbarCompensating: false
            )
            if gate.allowed {
                let delta = nextReachable - prevW
                return ProgressionSuggestion(
                    action: .increaseLoad,
                    suggestedWeightKg: nextReachable,
                    suggestedReps: repRange.lowerBound,
                    targetRIR: 2,
                    previousWeightKg: prevW,
                    previousReps: prevReps,
                    previousRIR: prevRIR,
                    previousE1RMKg: prevE1RM,
                    headline: String(format: "Subir carga: %.1f kg × %d (+%.1f kg)", nextReachable, repRange.lowerBound, delta),
                    detail: "Superaste el techo de \(repRange.upperBound) reps con margen (RIR \(prevRIR)). Subí carga y volvé a \(repRange.lowerBound) reps."
                )
            }
        }

        // 3. Double progression: add +1 rep when RIR >= 1 and below upper cap
        if prevRIR >= 1 && prevReps < repRange.upperBound {
            let nextReps = min(repRange.upperBound, prevReps + 1)
            return ProgressionSuggestion(
                action: .addReps,
                suggestedWeightKg: prevW,
                suggestedReps: nextReps,
                targetRIR: 2,
                previousWeightKg: prevW,
                previousReps: prevReps,
                previousRIR: prevRIR,
                previousE1RMKg: prevE1RM,
                headline: prevW > 0
                    ? String(format: "Progresar reps: %.1f kg × %d (+1 rep)", prevW, nextReps)
                    : "Progresar reps: \(nextReps) reps (+1 rep)",
                detail: "Doble progresión: mantené \(String(format: "%.1f", prevW)) kg y buscá +1 rep limpia antes de subir carga."
            )
        }

        // 4. Maintain load & reps to consolidate technique / reduce RIR strain
        return ProgressionSuggestion(
            action: .maintain,
            suggestedWeightKg: prevW,
            suggestedReps: prevReps,
            targetRIR: 2,
            previousWeightKg: prevW,
            previousReps: prevReps,
            previousRIR: prevRIR,
            previousE1RMKg: prevE1RM,
            headline: prevW > 0
                ? String(format: "Consolidar: %.1f kg × %d (RIR 2)", prevW, prevReps)
                : "Consolidar: \(prevReps) reps (RIR 2)",
            detail: "Última serie muy cerca del fallo (RIR \(prevRIR)). Consolidá la misma carga con mejor control."
        )
    }

    /// Detects real-time Personal Records (Weight, RIR-adjusted e1RM, Set Volume) against prior working sets.
    public static func detectPRs(
        candidateSet: WorkoutSetLog,
        priorSets: [WorkoutSetLog]
    ) -> [PersonalRecordHit] {
        guard candidateSet.isWorkingSet, candidateSet.reps > 0 else { return [] }
        let history = priorSets.filter {
            $0.exerciseId == candidateSet.exerciseId
                && $0.id != candidateSet.id
                && $0.isWorkingSet
                && $0.reps > 0
        }
        guard !history.isEmpty else { return [] }

        var hits: [PersonalRecordHit] = []

        if candidateSet.weightKg > 0 {
            let bestWeight = history.map(\.weightKg).max() ?? 0.0
            if candidateSet.weightKg > bestWeight + 0.01 {
                hits.append(PersonalRecordHit(
                    kind: .weight,
                    newValue: candidateSet.weightKg,
                    previousBest: bestWeight,
                    label: String(format: "PR Carga: %.1f kg (antes %.1f)", candidateSet.weightKg, bestWeight)
                ))
            }
        }

        if let candE1RM = StrengthEngine.estimate1RMRIRAdjusted(
            weightKg: candidateSet.weightKg,
            reps: candidateSet.reps,
            rir: candidateSet.rir
        ) {
            let bestE1RM = history.compactMap {
                StrengthEngine.estimate1RMRIRAdjusted(weightKg: $0.weightKg, reps: $0.reps, rir: $0.rir)
            }.max() ?? 0.0
            if candE1RM > bestE1RM + 0.25 {
                hits.append(PersonalRecordHit(
                    kind: .e1RM,
                    newValue: candE1RM,
                    previousBest: bestE1RM,
                    label: String(format: "PR e1RM: %.1f kg (antes %.1f)", candE1RM, bestE1RM)
                ))
            }
        }

        let candVol = candidateSet.weightKg * Double(candidateSet.reps)
        if candVol > 0 {
            let bestVol = history.map { $0.weightKg * Double($0.reps) }.max() ?? 0.0
            if candVol > bestVol + 0.5 {
                hits.append(PersonalRecordHit(
                    kind: .setVolume,
                    newValue: candVol,
                    previousBest: bestVol,
                    label: String(format: "PR Serie: %.0f kg·reps", candVol)
                ))
            }
        }

        return hits
    }

    /// Computes effective weekly hypertrophy sets (primary 1.0, synergist 0.5, RIR <= 4, working sets only)
    /// against MEV / MAV / MRV landmarks (with running-discounted lower-body MRV).
    public static func weeklyMuscleVolumeStatuses(
        workoutSets: [WorkoutSetLog],
        weeklyRunningKm: Double = 0.0,
        now: Date = Date()
    ) -> [MuscleWeeklyVolumeStatus] {
        let cutoffMs = Int64(now.addingTimeInterval(-7.0 * 86_400.0).timeIntervalSince1970 * 1000.0)
        let catalogById = Dictionary(uniqueKeysWithValues: ExerciseCatalog.allExercises.map { ($0.id, $0) })

        var contributions: [AnatomicalMuscleGroup: [WorkingSetContribution]] = [:]
        for set in workoutSets where set.isWorkingSet && set.loggedAtUnixMs >= cutoffMs {
            guard let def = catalogById[set.exerciseId] else { continue }
            var seen = Set<AnatomicalMuscleGroup>()
            for raw in def.primaryMuscles {
                if let g = MuscleFatigueEngine.mapCatalogMuscleKey(raw), seen.insert(g).inserted {
                    contributions[g, default: []].append(WorkingSetContribution(role: .primary, rir: set.rir))
                }
            }
            for raw in def.synergistMuscles {
                if let g = MuscleFatigueEngine.mapCatalogMuscleKey(raw), seen.insert(g).inserted {
                    contributions[g, default: []].append(WorkingSetContribution(role: .synergist, rir: set.rir))
                }
            }
        }

        let lowerBodyGroups: Set<AnatomicalMuscleGroup> = [.quads, .hamstrings, .glutes, .calves]
        return AnatomicalMuscleGroup.allCases.map { group in
            let effSets = HypertrophyEngine.effectiveHypertrophySets(sets: contributions[group] ?? [])
            let lm = group.weeklyVolumeLandmarks
            let adjMRV = lowerBodyGroups.contains(group)
                ? HypertrophyEngine.adjustedLowerBodyMRV(baseMRV: lm.mrv, weeklyRunningKm: weeklyRunningKm)
                : lm.mrv
            let adjMAV = min(lm.mav, adjMRV * 0.80)

            let zone: WeeklyVolumeZone
            if effSets > adjMRV {
                zone = .overMRV
            } else if effSets >= adjMAV {
                zone = .high
            } else if effSets >= lm.mev {
                zone = .optimal
            } else {
                zone = .belowMEV
            }

            return MuscleWeeklyVolumeStatus(
                group: group,
                effectiveSets: effSets,
                mev: lm.mev,
                mav: adjMAV,
                mrv: adjMRV,
                zone: zone
            )
        }
    }

    /// Evaluates whether a planned deload week is warranted based on sustained high-effort training weeks,
    /// muscles exceeding MRV, or persistent low readiness.
    public static func evaluateDeloadNeed(
        workoutSets: [WorkoutSetLog],
        weeklyRunningKm: Double = 0.0,
        readinessScore: Double,
        now: Date = Date()
    ) -> DeloadAssessment {
        let volumeStatuses = weeklyMuscleVolumeStatuses(
            workoutSets: workoutSets,
            weeklyRunningKm: weeklyRunningKm,
            now: now
        )
        let overMRV = volumeStatuses.filter { $0.zone == .overMRV }.map(\.group)

        // Count consecutive active training weeks (last 6 weeks) with >= 12 working sets/week
        let nowMs = now.timeIntervalSince1970 * 1000.0
        var consecutiveWeeks = 0
        for weekIdx in 0..<6 {
            let startMs = nowMs - Double((weekIdx + 1) * 7) * 86_400_000.0
            let endMs = nowMs - Double(weekIdx * 7) * 86_400_000.0
            let count = workoutSets.filter {
                $0.isWorkingSet && Double($0.loggedAtUnixMs) >= startMs && Double($0.loggedAtUnixMs) < endMs
            }.count
            if count >= 12 {
                consecutiveWeeks += 1
            } else {
                break
            }
        }

        let shouldDeload = overMRV.count >= 2
            || (consecutiveWeeks >= 5 && readinessScore < 75.0)
            || consecutiveWeeks >= 6

        if shouldDeload {
            let reason: String
            if overMRV.count >= 2 {
                let names = overMRV.prefix(3).map(\.displayNameEs).joined(separator: ", ")
                reason = "\(names) superaron el MRV semanal. Bajá ~35% el volumen esta semana para supercompensar."
            } else {
                reason = "Llevás \(consecutiveWeeks) semanas seguidas de sobrecarga. Una descarga corta (−35% series, −10% carga) potencia tu próximo pico."
            }
            return DeloadAssessment(
                shouldDeload: true,
                consecutiveHardWeeks: consecutiveWeeks,
                musclesOverMRV: overMRV,
                headline: "Semana de descarga sugerida",
                detail: reason
            )
        }

        return DeloadAssessment(
            shouldDeload: false,
            consecutiveHardWeeks: consecutiveWeeks,
            musclesOverMRV: overMRV,
            headline: "Carga sostenible",
            detail: "Volumen y recuperación dentro de rangos productivos."
        )
    }

    /// Suggests biomechanically equivalent exercise swaps (e.g., when a gym machine/bench is occupied),
    /// sorted by primary/synergist muscle overlap and filtered by SpineEngine + 3D fatigue safety.
    public static func suggestEquipmentAlternatives(
        for exercise: ExerciseDefinition,
        muscleStates: [AnatomicalMuscleGroup: MuscleGroupStatus],
        spinePhase: TrainingPhase,
        clearance: SpineClearance,
        trafficLight: SpineTrafficLight = .green,
        equipmentProfile: EquipmentProfile = .gymStandard,
        limit: Int = 5
    ) -> [ExerciseDefinition] {
        let targetPrimary = Set(exercise.primaryMuscles.compactMap { MuscleFatigueEngine.mapCatalogMuscleKey($0) })
        let targetSynergist = Set(exercise.synergistMuscles.compactMap { MuscleFatigueEngine.mapCatalogMuscleKey($0) })
        guard !targetPrimary.isEmpty else { return [] }

        let scored: [(ex: ExerciseDefinition, score: Double)] = ExerciseCatalog.allExercises.compactMap { cand in
            guard cand.id != exercise.id, !cand.isSprint, !cand.primaryMuscles.isEmpty else { return nil }
            let audit = SpineEngine.auditExercise(
                cand.id,
                phase: spinePhase,
                clearance: clearance,
                trafficLight: trafficLight,
                hasBearings: equipmentProfile.hasBearings,
                hasRack: equipmentProfile.hasRack
            )
            guard case .allowed = audit else { return nil }
            guard !MuscleFatigueEngine.isExerciseBlockedByFatigue(exercise: cand, states: muscleStates).blocked else {
                return nil
            }

            let candPrimary = Set(cand.primaryMuscles.compactMap { MuscleFatigueEngine.mapCatalogMuscleKey($0) })
            let primaryOverlap = targetPrimary.intersection(candPrimary).count
            guard primaryOverlap > 0 else { return nil }

            let leadPrimary = exercise.primaryMuscles.first.flatMap { MuscleFatigueEngine.mapCatalogMuscleKey($0) }
            let leadBonus = (leadPrimary != nil && candPrimary.contains(leadPrimary!)) ? 1.0 : 0.0
            let candSynergist = Set(cand.synergistMuscles.compactMap { MuscleFatigueEngine.mapCatalogMuscleKey($0) })
            let synOverlap = targetSynergist.intersection(candSynergist).count
            let unionCount = max(1, targetPrimary.union(candPrimary).count)
            let jaccard = Double(primaryOverlap) / Double(unionCount)
            let diffEquipmentBonus = (cand.preferredLoadMode != exercise.preferredLoadMode) ? 0.15 : 0.0
            let score = jaccard * 2.0 + leadBonus + Double(synOverlap) * 0.25 + diffEquipmentBonus
            return (cand, score)
        }

        return scored
            .sorted { $0.score > $1.score }
            .prefix(max(1, limit))
            .map(\.ex)
    }
}
