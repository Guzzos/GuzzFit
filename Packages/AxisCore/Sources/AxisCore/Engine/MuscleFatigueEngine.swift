import Foundation

/// Canonical 14 front/back anatomical muscle groups for the 3D Body Heatmap.
public enum AnatomicalMuscleGroup: String, Codable, Sendable, CaseIterable, Identifiable {
    case chest = "chest"
    case shoulders = "shoulders"
    case biceps = "biceps"
    case triceps = "triceps"
    case forearms = "forearms"
    case traps = "traps"
    case lats = "lats"
    case lowerBack = "lower_back"
    case core = "core"
    case glutes = "glutes"
    case quads = "quads"
    case hamstrings = "hamstrings"
    case adductors = "adductors"
    case calves = "calves"

    public var id: String { rawValue }

    public var displayNameEs: String {
        switch self {
        case .chest: return "Pecho"
        case .shoulders: return "Hombros"
        case .biceps: return "Bíceps"
        case .triceps: return "Tríceps"
        case .forearms: return "Antebrazos"
        case .traps: return "Trapecio y Espalda Alta"
        case .lats: return "Dorsales"
        case .lowerBack: return "Lumbares"
        case .core: return "Abdomen y Core"
        case .glutes: return "Glúteos"
        case .quads: return "Cuádriceps"
        case .hamstrings: return "Isquiotibiales"
        case .adductors: return "Aductores"
        case .calves: return "Gemelos"
        }
    }

    /// Time to 90% local recovery (hours) differentiated by muscle fiber composition,
    /// cross-sectional area, and typical eccentric/axial tissue demand.
    public var t90Hours: Double {
        switch self {
        case .forearms, .calves, .core: return 36.0
        case .biceps, .triceps, .shoulders: return 46.0
        case .chest, .lats, .traps, .adductors: return 56.0
        case .glutes, .lowerBack: return 64.0
        case .quads: return 68.0
        case .hamstrings: return 72.0
        }
    }

    /// Delayed eccentric / DOMS wave peak (hours) differentiated by muscle architecture.
    public var eccentricPeakHours: Double {
        switch self {
        case .forearms, .calves, .core: return 20.0
        case .biceps, .triceps, .shoulders: return 24.0
        case .chest, .lats, .traps, .adductors: return 28.0
        case .glutes, .lowerBack, .quads: return 32.0
        case .hamstrings: return 36.0
        }
    }

    /// Evidence-based weekly effective hypertrophy set landmarks (MEV / MAV / MRV).
    public var weeklyVolumeLandmarks: (mev: Double, mav: Double, mrv: Double) {
        switch self {
        case .chest: return (8, 14, 20)
        case .lats: return (8, 14, 20)
        case .traps: return (6, 12, 18)
        case .shoulders: return (8, 14, 20)
        case .biceps: return (6, 12, 18)
        case .triceps: return (6, 10, 16)
        case .forearms: return (4, 8, 14)
        case .core: return (6, 12, 18)
        case .lowerBack: return (4, 8, 12)
        case .glutes: return (6, 12, 18)
        case .quads: return (8, 14, 20)
        case .hamstrings: return (6, 10, 16)
        case .adductors: return (4, 8, 14)
        case .calves: return (8, 12, 18)
        }
    }
}

public enum MuscleRecoveryVisualState: String, Codable, Sendable, Equatable {
    case neutral = "neutral"             // Blanco base (100% recuperado basal)
    case justRecovered = "just_recovered" // Verde (ventana de 18 h recién recuperado)
    case mild = "mild"                   // Amarillo (desgaste leve)
    case moderate = "moderate"           // Naranja (desgaste moderado)
    case restRequired = "rest_required"  // Rojo (reposo sí o sí)

    public var labelEs: String {
        switch self {
        case .neutral: return "Recuperado"
        case .justRecovered: return "Recién recuperado"
        case .mild: return "Desgaste leve"
        case .moderate: return "Desgaste moderado"
        case .restRequired: return "Reposo sí o sí"
        }
    }
}

public struct MuscleSideState: Codable, Sendable, Equatable {
    public var fatiguePct: Double
    public var recoveryPct: Double
    public var visualState: MuscleRecoveryVisualState
    public var greenWindowHoursRemaining: Double?
    public var greenFade: Double
    public var hoursUntilReady: Double
    public var hoursUntilNotRed: Double
    public var lastStimulusLabel: String?
    public var lastStimulusHoursAgo: Double?
}

public struct MuscleGroupStatus: Codable, Sendable, Equatable, Identifiable {
    public var id: String { group.rawValue }
    public var group: AnatomicalMuscleGroup
    public var left: MuscleSideState
    public var right: MuscleSideState
    public var combined: MuscleSideState
    public var isAsymmetric: Bool
    public var activeModifiers: [String]
}

public struct MuscleFatigueInput: Sendable {
    public var workoutSets: [WorkoutSetLog]
    public var cardioSessions: [CardioSessionRecord]
    public var sleepDebtHours: Double
    public var proteinRatio: Double
    public var hasMealsLogged: Bool
    public var isDeficit: Bool
    public var hydrationRatio: Double
    public var lowMagnesium: Bool
    public var ageYears: Int
    public var spinePain: Int
    public var now: Date

    public init(
        workoutSets: [WorkoutSetLog] = [],
        cardioSessions: [CardioSessionRecord] = [],
        sleepDebtHours: Double = 0.0,
        proteinRatio: Double = 1.0,
        hasMealsLogged: Bool = false,
        isDeficit: Bool = false,
        hydrationRatio: Double = 1.0,
        lowMagnesium: Bool = false,
        ageYears: Int = 18,
        spinePain: Int = 0,
        now: Date = Date()
    ) {
        self.workoutSets = workoutSets
        self.cardioSessions = cardioSessions
        self.sleepDebtHours = sleepDebtHours
        self.proteinRatio = proteinRatio
        self.hasMealsLogged = hasMealsLogged
        self.isDeficit = isDeficit
        self.hydrationRatio = hydrationRatio
        self.lowMagnesium = lowMagnesium
        self.ageYears = ageYears
        self.spinePain = spinePain
        self.now = now
    }
}

/// Evaluates local 14-group (L/R) muscular fatigue, DOMS waves, 18 h green supercompensation,
/// cardio + strength load, sleep/nutrition/hydration/lumbar modifiers, and 3D mesh classification.
public enum MuscleFatigueEngine: Sendable {
    public static let greenWindowHours: Double = 18.0
    public static let lookbackHours: Double = 240.0 // 10 days

    public static func mapCatalogMuscleKey(_ raw: String) -> AnatomicalMuscleGroup? {
        switch raw.lowercased() {
        case "chest", "pectorals", "upper_chest": return .chest
        case "shoulders", "delts", "front_delts", "mid_delts", "rear_delts", "shoulder_stabilizers": return .shoulders
        case "biceps", "brachialis", "arms": return .biceps
        case "triceps": return .triceps
        case "forearms": return .forearms
        case "traps", "upper_traps", "upper_back", "mid_back", "thoracic_extensors": return .traps
        case "lats", "back": return .lats
        case "lower_back", "spinal_erectors", "spinal_stabilizers", "spine_mobility": return .lowerBack
        case "core", "core_transverse", "abs", "rectus_abdominis", "obliques", "hip_flexors", "iliopsoas": return .core
        case "glutes", "glute_med": return .glutes
        case "quads": return .quads
        case "hamstrings": return .hamstrings
        case "adductors": return .adductors
        case "calves", "foot_intrinsics": return .calves
        default: return nil
        }
    }

    public static func computeRecoveryModifiers(_ input: MuscleFatigueInput) -> (multiplier: Double, tags: [String]) {
        var mod = 1.0
        var tags: [String] = []

        if input.sleepDebtHours < 0.5 {
            mod += 0.06
            tags.append("Sueño óptimo (+6%)")
        } else if input.sleepDebtHours >= 3.0 {
            mod -= 0.18
            tags.append("Deuda de sueño alta (−18%)")
        } else if input.sleepDebtHours >= 1.5 {
            mod -= 0.10
            tags.append("Deuda de sueño (−10%)")
        }

        if input.hasMealsLogged {
            if input.proteinRatio >= 0.85 {
                mod += 0.05
                tags.append("Proteína alta (+5%)")
            } else if input.proteinRatio < 0.55 {
                mod -= 0.08
                tags.append("Proteína baja (−8%)")
            }
        }
        if input.isDeficit {
            mod -= 0.05
            tags.append("Déficit calórico (−5%)")
        }

        if input.hydrationRatio >= 0.80 {
            mod += 0.03
            tags.append("Buena hidratación (+3%)")
        }
        if input.lowMagnesium {
            mod -= 0.05
            tags.append("Magnesio bajo (−5%)")
        }

        if input.ageYears < 20 {
            mod += 0.05
            tags.append("Edad <20 (+5%)")
        } else if input.ageYears > 35 {
            mod -= 0.04
            tags.append("Edad >35 (−4%)")
        }

        return (min(1.25, max(0.75, mod)), tags)
    }

    private struct StimulusEvent {
        let hoursAgo: Double
        let load: Double
        let eccentric: Double
        let label: String
    }

    public static func evaluate(_ input: MuscleFatigueInput) -> [AnatomicalMuscleGroup: MuscleGroupStatus] {
        let nowMs = Double(input.now.timeIntervalSince1970) * 1000.0
        let (readinessMult, modifiers) = computeRecoveryModifiers(input)
        let catalogById = Dictionary(uniqueKeysWithValues: ExerciseCatalog.allExercises.map { ($0.id, $0) })

        var leftEvents: [AnatomicalMuscleGroup: [StimulusEvent]] = [:]
        var rightEvents: [AnatomicalMuscleGroup: [StimulusEvent]] = [:]

        func appendStimulus(group: AnatomicalMuscleGroup, side: BodySide, event: StimulusEvent) {
            if side == .left || side == .bilateral {
                leftEvents[group, default: []].append(event)
            }
            if side == .right || side == .bilateral {
                rightEvents[group, default: []].append(event)
            }
        }

        // 1. Strength sets (last 10 days)
        for set in input.workoutSets where set.isWorkingSet {
            let hrsAgo = (nowMs - Double(set.loggedAtUnixMs)) / 3_600_000.0
            guard hrsAgo >= -0.05, hrsAgo <= lookbackHours else { continue }
            let effHrs = max(0.0, hrsAgo)
            guard let def = catalogById[set.exerciseId] else { continue }

            // Proximity to failure (Refalo et al. 2023): RIR 0 adds extra neuromuscular/local fatigue
            let failureExtra = set.rir == 0 ? 1.15 : 1.0
            let noteLower = (set.notes ?? "").lowercased()
            let techniqueBoost: Double = (noteLower.contains("dropset") || noteLower.contains("rest-pause") || noteLower.contains("rest_pause")) ? 1.30 : 1.0
            let intensityBoost = (1.0 + min(0.5, Double(max(0, 4 - set.rir)) * 0.12)) * failureExtra * techniqueBoost
            let repScale = min(1.35, max(0.75, Double(set.reps) / 10.0))
            let baseLoad = 16.0 * intensityBoost * repScale

            var seen = Set<AnatomicalMuscleGroup>()
            for raw in def.primaryMuscles {
                if let g = mapCatalogMuscleKey(raw), seen.insert(g).inserted {
                    appendStimulus(
                        group: g,
                        side: set.side,
                        event: StimulusEvent(hoursAgo: effHrs, load: baseLoad, eccentric: baseLoad * 0.42, label: set.exerciseName)
                    )
                }
            }
            for raw in def.synergistMuscles {
                if let g = mapCatalogMuscleKey(raw), seen.insert(g).inserted {
                    appendStimulus(
                        group: g,
                        side: set.side,
                        event: StimulusEvent(hoursAgo: effHrs, load: baseLoad * 0.50, eccentric: baseLoad * 0.20, label: set.exerciseName)
                    )
                }
            }
            for raw in def.stabilizerMuscles {
                if let g = mapCatalogMuscleKey(raw), seen.insert(g).inserted {
                    appendStimulus(
                        group: g,
                        side: set.side,
                        event: StimulusEvent(hoursAgo: effHrs, load: baseLoad * 0.20, eccentric: baseLoad * 0.05, label: set.exerciseName)
                    )
                }
            }
        }

        // 2. Cardio sessions (last 7 days)
        // Running has high eccentric impact (~0.40); cycling is predominantly concentric (~0.10).
        for session in input.cardioSessions {
            let hrsAgo = (nowMs - Double(session.finishedAtMs)) / 3_600_000.0
            guard hrsAgo >= -0.05, hrsAgo <= 168.0 else { continue }
            let effHrs = max(0.0, hrsAgo)
            let mins = max(1.0, session.movingSeconds / 60.0)
            let elevBoost = 1.0 + min(0.45, session.elevationGainM / 250.0)
            let baseCardioLoad = min(75.0, (mins / 25.0) * 34.0 * elevBoost)

            let eccentricRatio: Double = switch session.activity {
            case .running: 0.40
            case .cycling: 0.10
            case .walking: 0.12
            }

            let weights: [(AnatomicalMuscleGroup, Double)] = switch session.activity {
            case .running:
                [(.quads, 1.0), (.calves, 1.0), (.hamstrings, 0.80), (.glutes, 0.75), (.lowerBack, 0.25)]
            case .cycling:
                [(.quads, 1.0), (.glutes, 0.70), (.calves, 0.55), (.hamstrings, 0.45)]
            case .walking:
                [(.calves, 0.40), (.quads, 0.30), (.glutes, 0.25)]
            }
            for (g, w) in weights {
                let load = baseCardioLoad * w
                appendStimulus(
                    group: g,
                    side: .bilateral,
                    event: StimulusEvent(hoursAgo: effHrs, load: load, eccentric: load * eccentricRatio, label: session.activity.displayName)
                )
            }
        }

        func computeSide(group: AnatomicalMuscleGroup, events: [StimulusEvent]) -> MuscleSideState {
            func fatigueAt(offsetFutureHours: Double) -> Double {
                var sum = 0.0
                for ev in events {
                    sum += FatigueEngine.localRecoveryRemaining(
                        initialFatigue: ev.load,
                        hoursElapsed: ev.hoursAgo + offsetFutureHours,
                        t90Hours: group.t90Hours,
                        eccentricAmplitude: ev.eccentric,
                        eccentricPeakHours: group.eccentricPeakHours,
                        isWeeks1To3: false,
                        readinessMultiplier: readinessMult
                    )
                }
                if group == .lowerBack {
                    if input.spinePain >= 4 {
                        sum = max(sum, 78.0)
                    } else if input.spinePain >= 2 {
                        sum = max(sum, 40.0)
                    }
                }
                return min(100.0, max(0.0, sum))
            }

            let curFatigue = fatigueAt(offsetFutureHours: 0.0)
            let recoveryPct = max(0.0, min(100.0, 100.0 - curFatigue))
            let latest = events.min(by: { $0.hoursAgo < $1.hoursAgo })

            var greenRem: Double? = nil
            var greenFade = 0.0
            let visualState: MuscleRecoveryVisualState
            if curFatigue >= 65.0 {
                visualState = .restRequired
            } else if curFatigue >= 35.0 {
                visualState = .moderate
            } else if curFatigue >= 5.0 {
                visualState = .mild
            } else if let latest, latest.hoursAgo <= lookbackHours {
                // Search backwards up to 18h to see when fatigue dropped below 5%
                var hrsSinceRecovered = 0.0
                var step = 0.5
                while step <= greenWindowHours {
                    let pastFatigue = fatigueAt(offsetFutureHours: -step)
                    if pastFatigue >= 5.0 {
                        break
                    }
                    hrsSinceRecovered = step
                    step += 0.5
                }
                if hrsSinceRecovered < greenWindowHours {
                    visualState = .justRecovered
                    greenRem = max(0.0, greenWindowHours - hrsSinceRecovered)
                    greenFade = max(0.15, 1.0 - (hrsSinceRecovered / greenWindowHours))
                } else {
                    visualState = .neutral
                }
            } else {
                visualState = .neutral
            }

            var hrsReady = 0.0
            if curFatigue >= 5.0 {
                var h = 1.0
                while h <= 168.0 {
                    if fatigueAt(offsetFutureHours: h) < 5.0 {
                        hrsReady = h
                        break
                    }
                    h += 1.0
                }
                if hrsReady == 0.0 { hrsReady = 168.0 }
            }

            var hrsNotRed = 0.0
            if curFatigue >= 65.0 {
                var h = 1.0
                while h <= 120.0 {
                    if fatigueAt(offsetFutureHours: h) < 65.0 {
                        hrsNotRed = h
                        break
                    }
                    h += 1.0
                }
                if hrsNotRed == 0.0 { hrsNotRed = 72.0 }
            }

            return MuscleSideState(
                fatiguePct: curFatigue,
                recoveryPct: recoveryPct,
                visualState: visualState,
                greenWindowHoursRemaining: greenRem,
                greenFade: greenFade,
                hoursUntilReady: hrsReady,
                hoursUntilNotRed: hrsNotRed,
                lastStimulusLabel: latest?.label,
                lastStimulusHoursAgo: latest?.hoursAgo
            )
        }

        var result: [AnatomicalMuscleGroup: MuscleGroupStatus] = [:]
        for group in AnatomicalMuscleGroup.allCases {
            let lState = computeSide(group: group, events: leftEvents[group] ?? [])
            let rState = computeSide(group: group, events: rightEvents[group] ?? [])
            let combined = lState.fatiguePct >= rState.fatiguePct ? lState : rState
            let asymmetric = abs(lState.fatiguePct - rState.fatiguePct) >= 12.0
            result[group] = MuscleGroupStatus(
                group: group,
                left: lState,
                right: rState,
                combined: combined,
                isAsymmetric: asymmetric,
                activeModifiers: modifiers
            )
        }
        return result
    }

    public static func isExerciseBlockedByFatigue(
        exercise: ExerciseDefinition,
        states: [AnatomicalMuscleGroup: MuscleGroupStatus]
    ) -> (blocked: Bool, muscleName: String?, hoursUntilNotRed: Double) {
        var worstHours = 0.0
        var worstMuscle: String?
        for raw in exercise.primaryMuscles {
            if let g = mapCatalogMuscleKey(raw), let st = states[g], st.combined.visualState == .restRequired {
                if st.combined.hoursUntilNotRed >= worstHours {
                    worstHours = st.combined.hoursUntilNotRed
                    worstMuscle = g.displayNameEs
                }
            }
        }
        return (worstMuscle != nil, worstMuscle, worstHours)
    }

    public static func suggestedFreshSubstitute(
        for exercise: ExerciseDefinition,
        states: [AnatomicalMuscleGroup: MuscleGroupStatus],
        spinePhase: TrainingPhase,
        clearance: SpineClearance,
        excluding: Set<ExerciseID> = []
    ) -> ExerciseDefinition? {
        ExerciseCatalog.allExercises.first { cand in
            guard cand.id != exercise.id, !excluding.contains(cand.id), !cand.primaryMuscles.isEmpty else { return false }
            let audit = SpineEngine.auditExercise(cand.id, phase: spinePhase, clearance: clearance, trafficLight: .green)
            guard case .allowed = audit else { return false }
            return !isExerciseBlockedByFatigue(exercise: cand, states: states).blocked
        }
    }

    /// Classifies normalized MakeHuman A-pose coordinates (`nx = x/H`, `ny = y/H`, `normZ = normal.z`)
    /// into the 14 anatomical muscle groups + side (`left` for `nx >= 0`, `right` for `nx < 0`).
    public static func classifyVertex3D(
        nx: Double,
        ny: Double,
        nz: Double,
        normZ: Double
    ) -> (group: AnatomicalMuscleGroup?, side: BodySide) {
        let side: BodySide = nx >= 0.0 ? .left : .right
        let ax = abs(nx)
        if ny > 0.865 || ny < 0.055 { return (nil, side) }
        if ny >= 0.45 && ny <= 0.59 && ax > 0.23 { return (nil, side) }

        let armThresh = 0.105 + max(0.0, (0.76 - ny) * 0.35)
        if ny >= 0.52 && ny <= 0.855 && ax > armThresh {
            if ny >= 0.76 { return (.shoulders, side) }
            if ny >= 0.63 { return (normZ >= -0.05 ? .biceps : .triceps, side) }
            return (.forearms, side)
        }

        if ny >= 0.53 {
            if ny >= 0.79 && (normZ < 0.35 || ny > 0.82) { return (.traps, side) }
            if ny >= 0.675 && ny < 0.795 && normZ > 0.05 { return (.chest, side) }
            if ny >= 0.625 && ny < 0.79 && normZ <= 0.05 { return (.lats, side) }
            if normZ > -0.05 { return (.core, side) }
            return (.lowerBack, side)
        }

        if ny >= 0.43 && normZ < 0.05 { return (.glutes, side) }
        if ny >= 0.33 && ny < 0.47 && ax <= 0.055 { return (.adductors, side) }
        if ny >= 0.27 { return (normZ >= -0.05 ? .quads : .hamstrings, side) }
        if ny >= 0.075 && ny < 0.265 { return (.calves, side) }
        return (nil, side)
    }
}
