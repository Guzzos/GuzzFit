import Foundation

// MARK: - Spine & Clinical Models (F11, F12)

public typealias ExerciseID = String

public enum TrainingPhase: Int, Codable, Sendable, CaseIterable, Comparable {
    case phase1 = 1
    case phase2 = 2
    case phase3 = 3
    case phase4 = 4

    public static func < (lhs: TrainingPhase, rhs: TrainingPhase) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

public enum SpineTrafficLight: String, Codable, Sendable, CaseIterable {
    case green
    case yellow
    case redStop
}

public enum PainContext: String, Codable, Sendable, CaseIterable {
    case morningStiffness
    case movementPain
    case restingPain
}

public enum LumbarZone: String, Codable, Sendable, CaseIterable {
    case l1l2
    case l2
    case l3s1
    case l5s1
    case general
}

public struct SpineClearance: Codable, Sendable, Equatable {
    public var plyometricsCleared: Bool
    public var sprintsCleared: Bool
    public var medicalFollowUpCleared: Bool

    public init(
        plyometricsCleared: Bool = false,
        sprintsCleared: Bool = false,
        medicalFollowUpCleared: Bool = false
    ) {
        self.plyometricsCleared = plyometricsCleared
        self.sprintsCleared = sprintsCleared
        self.medicalFollowUpCleared = medicalFollowUpCleared
    }
}

public struct RedFlagChecklist: Codable, Sendable, Equatable {
    public var radiatingLegPain: Bool
    public var paresthesia: Bool
    public var motorWeakness: Bool
    public var nocturnalPain: Bool
    public var morningStiffnessOver30Min: Bool

    public var hasAnyRedFlag: Bool {
        radiatingLegPain
            || paresthesia
            || motorWeakness
            || nocturnalPain
            || morningStiffnessOver30Min
    }

    public init(
        radiatingLegPain: Bool = false,
        paresthesia: Bool = false,
        motorWeakness: Bool = false,
        nocturnalPain: Bool = false,
        morningStiffnessOver30Min: Bool = false
    ) {
        self.radiatingLegPain = radiatingLegPain
        self.paresthesia = paresthesia
        self.motorWeakness = motorWeakness
        self.nocturnalPain = nocturnalPain
        self.morningStiffnessOver30Min = morningStiffnessOver30Min
    }
}

public struct SpineVectorScores: Codable, Sendable, Equatable {
    public var axial: Int
    public var extensionFacet: Int
    public var psoasL2Traction: Int
    public var flexionTorsion: Int

    public var maxScore: Int {
        max(axial, extensionFacet, psoasL2Traction, flexionTorsion)
    }

    public init(
        axial: Int,
        extensionFacet: Int,
        psoasL2Traction: Int,
        flexionTorsion: Int
    ) {
        self.axial = min(3, max(0, axial))
        self.extensionFacet = min(3, max(0, extensionFacet))
        self.psoasL2Traction = min(3, max(0, psoasL2Traction))
        self.flexionTorsion = min(3, max(0, flexionTorsion))
    }
}

public enum ExerciseAuditResult: Codable, Sendable, Equatable {
    case allowed
    case blocked(reason: String)
    case substitute(safeId: ExerciseID, reason: String)
}

public struct Delayed24hCheckInResult: Codable, Sendable, Equatable {
    public var flareDetected: Bool
    public var trafficLight: SpineTrafficLight
    public var nextSessionVolumeMultiplier: Double
    public var message: String

    public init(
        flareDetected: Bool,
        trafficLight: SpineTrafficLight,
        nextSessionVolumeMultiplier: Double,
        message: String
    ) {
        self.flareDetected = flareDetected
        self.trafficLight = trafficLight
        self.nextSessionVolumeMultiplier = nextSessionVolumeMultiplier
        self.message = message
    }
}

public typealias DelayedCheckInResult = Delayed24hCheckInResult

public struct SpinalWarmupDrill: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public var durationSeconds: Int
    public var coachingCue: String

    public init(id: String, name: String, durationSeconds: Int, coachingCue: String) {
        self.id = id
        self.name = name
        self.durationSeconds = durationSeconds
        self.coachingCue = coachingCue
    }
}

public struct SpinalWarmupRoutine: Codable, Sendable, Equatable {
    public var drills: [SpinalWarmupDrill]
    public var totalDurationSeconds: Int
    public var hypertrophySetCredit: Double
    public var fatigueCredit: Double

    public init(
        drills: [SpinalWarmupDrill],
        totalDurationSeconds: Int,
        hypertrophySetCredit: Double = 0.0,
        fatigueCredit: Double = 0.0
    ) {
        self.drills = drills
        self.totalDurationSeconds = totalDurationSeconds
        self.hypertrophySetCredit = hypertrophySetCredit
        self.fatigueCredit = fatigueCredit
    }
}

public struct PelvicObliquityGuidance: Codable, Sendable, Equatable {
    public var leftDeltaMm: Double
    public var heelLiftWorn: Bool?
    public var clinicalNote: String
    public var autoCorrectiveAsymmetryPrescribed: Bool

    public init(
        leftDeltaMm: Double,
        heelLiftWorn: Bool?,
        clinicalNote: String,
        autoCorrectiveAsymmetryPrescribed: Bool = false
    ) {
        self.leftDeltaMm = leftDeltaMm
        self.heelLiftWorn = heelLiftWorn
        self.clinicalNote = clinicalNote
        self.autoCorrectiveAsymmetryPrescribed = autoCorrectiveAsymmetryPrescribed
    }
}

public enum MuscleRole: String, Codable, Sendable, CaseIterable {
    case primary
    case synergist
    case stabilizer
}

public enum LoadMode: String, Codable, Sendable, CaseIterable {
    case barbell
    case twoDumbbells
    case oneDumbbell
    case loosePlate
    case bodyweight
}

public struct ExerciseDefinition: Codable, Sendable, Equatable, Identifiable {
    public var id: ExerciseID
    public var displayName: String
    public var vectors: SpineVectorScores
    public var isPlyometric: Bool
    public var isSprint: Bool
    public var requiresBarbellBearings: Bool
    public var requiresSquatRack: Bool
    public var safeSubstituteId: ExerciseID?
    public var phase1RpeCap: Double
    public var bodyweightFraction: Double
    public var preferredLoadMode: LoadMode
    public var primaryMuscles: [String]
    public var synergistMuscles: [String]
    public var stabilizerMuscles: [String]
    public var isUnilateral: Bool
    public var aliases: [String]

    public init(
        id: ExerciseID,
        displayName: String,
        vectors: SpineVectorScores,
        isPlyometric: Bool = false,
        isSprint: Bool = false,
        requiresBarbellBearings: Bool = false,
        requiresSquatRack: Bool = false,
        safeSubstituteId: ExerciseID? = nil,
        phase1RpeCap: Double = 8.5,
        bodyweightFraction: Double = 0.0,
        preferredLoadMode: LoadMode = .bodyweight,
        primaryMuscles: [String] = [],
        synergistMuscles: [String] = [],
        stabilizerMuscles: [String] = [],
        isUnilateral: Bool = false,
        aliases: [String] = []
    ) {
        self.id = id
        self.displayName = displayName
        self.vectors = vectors
        self.isPlyometric = isPlyometric
        self.isSprint = isSprint
        self.requiresBarbellBearings = requiresBarbellBearings
        self.requiresSquatRack = requiresSquatRack
        self.safeSubstituteId = safeSubstituteId
        self.phase1RpeCap = phase1RpeCap
        self.bodyweightFraction = bodyweightFraction
        self.preferredLoadMode = preferredLoadMode
        self.primaryMuscles = primaryMuscles
        self.synergistMuscles = synergistMuscles
        self.stabilizerMuscles = stabilizerMuscles
        self.isUnilateral = isUnilateral
        self.aliases = aliases
    }
}

public typealias ExerciseSpineSpec = ExerciseDefinition

// MARK: - Equipment & Plate Loader Models (F13)

public struct EquipmentProfile: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public var barbellKg: Double
    public var dumbbellHandleKg: Double
    public var dumbbellCount: Int
    public var platesKg: [Double: Int]
    public var maxPlatesPerDumbbellSleeve: Int
    public var hasRack: Bool
    public var hasBearings: Bool

    public init(
        id: String,
        name: String,
        barbellKg: Double,
        dumbbellHandleKg: Double,
        dumbbellCount: Int,
        platesKg: [Double: Int],
        maxPlatesPerDumbbellSleeve: Int,
        hasRack: Bool,
        hasBearings: Bool
    ) {
        self.id = id
        self.name = name
        self.barbellKg = barbellKg
        self.dumbbellHandleKg = dumbbellHandleKg
        self.dumbbellCount = dumbbellCount
        self.platesKg = platesKg
        self.maxPlatesPerDumbbellSleeve = maxPlatesPerDumbbellSleeve
        self.hasRack = hasRack
        self.hasBearings = hasBearings
    }

    public static let casaDefault = EquipmentProfile(
        id: "casa",
        name: "Casa",
        barbellKg: 7.5,
        dumbbellHandleKg: 2.0,
        dumbbellCount: 2,
        platesKg: [10.0: 4, 5.0: 4],
        maxPlatesPerDumbbellSleeve: 2,
        hasRack: false,
        hasBearings: false
    )

    public static let gymStandard = EquipmentProfile(
        id: "gimnasio",
        name: "Gimnasio",
        barbellKg: 20.0,
        dumbbellHandleKg: 2.5,
        dumbbellCount: 2,
        platesKg: [20.0: 8, 10.0: 4, 5.0: 4, 2.5: 4, 1.25: 4],
        maxPlatesPerDumbbellSleeve: 3,
        hasRack: true,
        hasBearings: true
    )

    public static let parqueDefault = EquipmentProfile(
        id: "parque",
        name: "Parque",
        barbellKg: 0.0,
        dumbbellHandleKg: 0.0,
        dumbbellCount: 0,
        platesKg: [:],
        maxPlatesPerDumbbellSleeve: 0,
        hasRack: false,
        hasBearings: false
    )

    public static let parkBasic = parqueDefault
}

public struct LoadAdvanceDecision: Codable, Sendable, Equatable {
    public var allowed: Bool
    public var requiredE1RMKg: Double
    public var reason: String
    public var recommendedMicroplatesKg: [Double]
    public var progressionAlternatives: [String]

    public init(
        allowed: Bool,
        requiredE1RMKg: Double,
        reason: String,
        recommendedMicroplatesKg: [Double] = [],
        progressionAlternatives: [String] = []
    ) {
        self.allowed = allowed
        self.requiredE1RMKg = requiredE1RMKg
        self.reason = reason
        self.recommendedMicroplatesKg = recommendedMicroplatesKg
        self.progressionAlternatives = progressionAlternatives
    }
}
