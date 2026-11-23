import Foundation

// MARK: - Strength & Hypertrophy Models (F13, F14)

public struct OneRMEstimate: Codable, Sendable, Equatable {
    public var isValid: Bool
    public var epleyKg: Double?
    public var brzyckiKg: Double?
    public var classification: String

    public init(
        isValid: Bool,
        epleyKg: Double?,
        brzyckiKg: Double?,
        classification: String
    ) {
        self.isValid = isValid
        self.epleyKg = epleyKg
        self.brzyckiKg = brzyckiKg
        self.classification = classification
    }
}

public typealias OneRMResult = OneRMEstimate

public enum BodyFatMethod: String, Codable, Sendable, CaseIterable {
    case usNavy
    case isakSkinfolds
    case dexa
}

public struct WorkingSetContribution: Codable, Sendable, Equatable {
    public var role: MuscleRole
    public var rir: Int

    public init(role: MuscleRole, rir: Int) {
        self.role = role
        self.rir = rir
    }
}

public struct FFMIResult: Codable, Sendable, Equatable {
    public var lbmKg: Double
    public var ffmi: Double
    public var ffmiNormalized: Double
    public var uncertaintyBand: Double
    public var method: BodyFatMethod

    public init(
        lbmKg: Double,
        ffmi: Double,
        ffmiNormalized: Double,
        uncertaintyBand: Double,
        method: BodyFatMethod
    ) {
        self.lbmKg = lbmKg
        self.ffmi = ffmi
        self.ffmiNormalized = ffmiNormalized
        self.uncertaintyBand = uncertaintyBand
        self.method = method
    }
}

public struct CaseyButtCeiling: Codable, Sendable, Equatable {
    public var maxLbmKg: Double
    public var maxBodyweightKg: Double
    public var chestCm: Double
    public var armCm: Double
    public var forearmCm: Double
    public var neckCm: Double
    public var thighCm: Double
    public var calfCm: Double

    public init(
        maxLbmKg: Double,
        maxBodyweightKg: Double,
        chestCm: Double,
        armCm: Double,
        forearmCm: Double,
        neckCm: Double,
        thighCm: Double,
        calfCm: Double
    ) {
        self.maxLbmKg = maxLbmKg
        self.maxBodyweightKg = maxBodyweightKg
        self.chestCm = chestCm
        self.armCm = armCm
        self.forearmCm = forearmCm
        self.neckCm = neckCm
        self.thighCm = thighCm
        self.calfCm = calfCm
    }
}

public typealias CaseyButtResult = CaseyButtCeiling

// MARK: - Speed & Jump Power Models (F15)

public enum SprintSource: String, Codable, Sendable, CaseIterable {
    case gps
    case video240fps
    case manualStopwatch
}

public typealias SpeedMeasurementSource = SprintSource

public struct SprintMeasurementValidation: Codable, Sendable, Equatable {
    public var allowed: Bool
    public var reason: String

    public init(allowed: Bool, reason: String) {
        self.allowed = allowed
        self.reason = reason
    }
}

public typealias SprintValidationResult = SprintMeasurementValidation

public struct Sprint240FPSResult: Codable, Sendable, Equatable {
    public var isValid: Bool
    public var frameCount: Int
    public var timeSeconds: Double
    public var velocityMps: Double
    public var speedKmh: Double

    public init(
        isValid: Bool,
        frameCount: Int,
        timeSeconds: Double,
        velocityMps: Double,
        speedKmh: Double
    ) {
        self.isValid = isValid
        self.frameCount = frameCount
        self.timeSeconds = timeSeconds
        self.velocityMps = velocityMps
        self.speedKmh = speedKmh
    }
}

public typealias Sprint240fpsResult = Sprint240FPSResult

public enum JumpType: String, Codable, Sendable, CaseIterable {
    case cmj
    case sj
}

public enum JumpTestKind: String, Codable, Sendable, CaseIterable {
    case cmj
    case sj
    case sargent
    case broadJump
    case dropJumpRSI
    case samozinoFVProfile
}

public typealias JumpTestType = JumpTestKind

public struct Jump240FPSResult: Codable, Sendable, Equatable {
    public var isValid: Bool
    public var flightTimeSeconds: Double?
    public var heightCm: Double?
    public var reason: String?

    public init(
        isValid: Bool,
        flightTimeSeconds: Double?,
        heightCm: Double?,
        reason: String?
    ) {
        self.isValid = isValid
        self.flightTimeSeconds = flightTimeSeconds
        self.heightCm = heightCm
        self.reason = reason
    }
}

public typealias Jump240fpsResult = Jump240FPSResult

public struct SayersPowerResult: Codable, Sendable, Equatable {
    public var watts: Double
    public var seeBandWatts: Double
    public var jumpType: JumpType

    public init(watts: Double, seeBandWatts: Double, jumpType: JumpType) {
        self.watts = watts
        self.seeBandWatts = seeBandWatts
        self.jumpType = jumpType
    }
}

public struct JumpAuditResult: Codable, Sendable, Equatable {
    public var allowed: Bool
    public var reason: String
    public var statusBadge: String

    public init(allowed: Bool, reason: String, statusBadge: String) {
        self.allowed = allowed
        self.reason = reason
        self.statusBadge = statusBadge
    }
}

// MARK: - Energy & Nutrition Models (F16)

public enum BiologicalSex: String, Codable, Sendable, CaseIterable {
    case male
    case female
}

public enum BMRMethod: String, Codable, Sendable, CaseIterable {
    case auto
    case schofieldHenry
    case mifflinStJeor
    case katchMcArdle
}

public struct BMRResult: Codable, Sendable, Equatable {
    public var kcalPerDay: Double
    public var equationUsed: BMRMethod
    public var uncertaintyBandPct: Double?

    public init(
        kcalPerDay: Double,
        equationUsed: BMRMethod,
        uncertaintyBandPct: Double? = nil
    ) {
        self.kcalPerDay = kcalPerDay
        self.equationUsed = equationUsed
        self.uncertaintyBandPct = uncertaintyBandPct
    }
}

public struct RunSlopeSegment: Codable, Sendable, Equatable {
    public var distanceKm: Double
    public var elevationDeltaM: Double

    public init(distanceKm: Double, elevationDeltaM: Double) {
        self.distanceKm = distanceKm
        self.elevationDeltaM = elevationDeltaM
    }
}

public struct AdaptiveTDEEResult: Codable, Sendable, Equatable {
    public var recommendedTDEE: Double?
    public var rawEstimatedTDEE: Double?
    public var isHoldOutPaused: Bool
    public var validIntakeDays: Int
    public var validWeighInDays: Int
    public var weightEMAKg: Double?
    public var reason: String

    public init(
        recommendedTDEE: Double?,
        rawEstimatedTDEE: Double?,
        isHoldOutPaused: Bool,
        validIntakeDays: Int,
        validWeighInDays: Int,
        weightEMAKg: Double?,
        reason: String
    ) {
        self.recommendedTDEE = recommendedTDEE
        self.rawEstimatedTDEE = rawEstimatedTDEE
        self.isHoldOutPaused = isHoldOutPaused
        self.validIntakeDays = validIntakeDays
        self.validWeighInDays = validWeighInDays
        self.weightEMAKg = weightEMAKg
        self.reason = reason
    }
}

public struct FoodValidationResult: Codable, Sendable, Equatable {
    public var isValid: Bool
    public var estimatedKcal: Double
    public var relativeErrorPct: Double
    public var warning: String?

    public init(
        isValid: Bool,
        estimatedKcal: Double,
        relativeErrorPct: Double,
        warning: String?
    ) {
        self.isValid = isValid
        self.estimatedKcal = estimatedKcal
        self.relativeErrorPct = relativeErrorPct
        self.warning = warning
    }
}

public typealias OFFValidationResult = FoodValidationResult

public struct MicronutrientCoverageResult: Codable, Sendable, Equatable {
    public var totalLoggedKcal: Double
    public var reportedKcal: Double
    public var coverageFraction: Double
    public var shouldWarnDeficiency: Bool

    public init(
        totalLoggedKcal: Double,
        reportedKcal: Double,
        coverageFraction: Double,
        shouldWarnDeficiency: Bool
    ) {
        self.totalLoggedKcal = totalLoggedKcal
        self.reportedKcal = reportedKcal
        self.coverageFraction = coverageFraction
        self.shouldWarnDeficiency = shouldWarnDeficiency
    }
}

// MARK: - Fatigue, Training Load & CNS Models (F17)

public struct DailyStreamLoad: Codable, Sendable, Equatable {
    public var running: Double
    public var strength: Double
    public var spinal: Double

    public init(running: Double, strength: Double, spinal: Double) {
        self.running = running
        self.strength = strength
        self.spinal = spinal
    }
}

public struct UncoupledEWMAACWRResult: Codable, Sendable, Equatable {
    public var runningACWR: Double?
    public var strengthACWR: Double?
    public var spinalACWR: Double?
    public var isCalibratingBaseline: Bool
    public var calibrationDay: Int

    public init(
        runningACWR: Double?,
        strengthACWR: Double?,
        spinalACWR: Double?,
        isCalibratingBaseline: Bool,
        calibrationDay: Int
    ) {
        self.runningACWR = runningACWR
        self.strengthACWR = strengthACWR
        self.spinalACWR = spinalACWR
        self.isCalibratingBaseline = isCalibratingBaseline
        self.calibrationDay = calibrationDay
    }
}

public typealias UncoupledEWMAStatus = UncoupledEWMAACWRResult

public struct FosterWeeklyStats: Codable, Sendable, Equatable {
    public var totalLoad: Double
    public var meanLoad: Double
    public var stdDev: Double
    public var monotony: Double
    public var strain: Double

    public init(
        totalLoad: Double,
        meanLoad: Double,
        stdDev: Double,
        monotony: Double,
        strain: Double
    ) {
        self.totalLoad = totalLoad
        self.meanLoad = meanLoad
        self.stdDev = stdDev
        self.monotony = monotony
        self.strain = strain
    }
}

public struct FingerTapResult: Codable, Sendable, Equatable {
    public var totalTaps: Int
    public var baselineTaps: Int
    public var cnsReadinessRatio: Double
    public var intervalCV: Double
    public var firstHalfTaps: Int
    public var secondHalfTaps: Int
    public var fatigueDropOffPct: Double

    public init(
        totalTaps: Int,
        baselineTaps: Int,
        cnsReadinessRatio: Double,
        intervalCV: Double,
        firstHalfTaps: Int,
        secondHalfTaps: Int,
        fatigueDropOffPct: Double
    ) {
        self.totalTaps = totalTaps
        self.baselineTaps = baselineTaps
        self.cnsReadinessRatio = cnsReadinessRatio
        self.intervalCV = intervalCV
        self.firstHalfTaps = firstHalfTaps
        self.secondHalfTaps = secondHalfTaps
        self.fatigueDropOffPct = fatigueDropOffPct
    }
}

// MARK: - Biomarker Models (F18)

public enum BiomarkerArea: String, Codable, Sendable, CaseIterable, Hashable {
    case hematologyIron
    case vitaminsMinerals
    case metabolicBone
    case endocrineHormonal
    case renalHepaticLipids
    case cardioSleep
}

public enum GlucoseUnit: String, Codable, Sendable, CaseIterable {
    case gramsPerLiter = "g/L"
    case mgPerDl = "mg/dL"
}

public enum TestosteroneUnit: String, Codable, Sendable, CaseIterable {
    case ngPerMl = "ng/mL"
    case ngPerDl = "ng/dL"
    case nmolPerL = "nmol/L"
}

public enum VitaminDUnit: String, Codable, Sendable, CaseIterable {
    case nmolPerL = "nmol/L"
    case ngPerMl = "ng/mL"
}

public enum CortisolUnit: String, Codable, Sendable, CaseIterable {
    case ugPerDl = "µg/dL"
    case nmolPerL = "nmol/L"
}

public enum VitaminB12Unit: String, Codable, Sendable, CaseIterable {
    case pgPerMl = "pg/mL"
    case pmolPerL = "pmol/L"
}

public enum BiomarkerAnalyte: String, Codable, Sendable, CaseIterable {
    case glucose
    case testosteroneTotal
    case cortisol
    case vitaminD
    case vitaminB12
    case ferritin
    case shbg
    case albumin
    case cpk
}

public struct BiomarkerCoverageStatus: Codable, Sendable, Equatable {
    public var completed: Int
    public var total: Int
    public var allowsReassurance: Bool
    public var suggestsMedicalWorkup: Bool
    public var bannerTitle: String

    public init(
        completed: Int,
        total: Int,
        allowsReassurance: Bool,
        suggestsMedicalWorkup: Bool,
        bannerTitle: String
    ) {
        self.completed = completed
        self.total = total
        self.allowsReassurance = allowsReassurance
        self.suggestsMedicalWorkup = suggestsMedicalWorkup
        self.bannerTitle = bannerTitle
    }
}

public struct VermeulenFreeTestosteroneResult: Codable, Sendable, Equatable {
    public var freeTNmolL: Double
    public var usedDefaultAlbumin: Bool
    public var albuminUsedGL: Double
    public var warning: String?

    public init(
        freeTNmolL: Double,
        usedDefaultAlbumin: Bool,
        albuminUsedGL: Double,
        warning: String?
    ) {
        self.freeTNmolL = freeTNmolL
        self.usedDefaultAlbumin = usedDefaultAlbumin
        self.albuminUsedGL = albuminUsedGL
        self.warning = warning
    }
}

public typealias VermeulenFreeTResult = VermeulenFreeTestosteroneResult

public struct MolarTCRatioResult: Codable, Sendable, Equatable {
    public var ratio: Double
    public var triggersAutoDeload: Bool
    public var note: String

    public init(ratio: Double, triggersAutoDeload: Bool, note: String) {
        self.ratio = ratio
        self.triggersAutoDeload = triggersAutoDeload
        self.note = note
    }
}

public struct BiomarkerPlausibilityResult: Codable, Sendable, Equatable {
    public var isPlausible: Bool
    public var reason: String?

    public init(isPlausible: Bool, reason: String?) {
        self.isPlausible = isPlausible
        self.reason = reason
    }
}

public typealias PlausibilityCheckResult = BiomarkerPlausibilityResult

public struct FerritinContextAudit: Codable, Sendable, Equatable {
    public var requiresInflammationMarker: Bool
    public var note: String

    public init(requiresInflammationMarker: Bool, note: String) {
        self.requiresInflammationMarker = requiresInflammationMarker
        self.note = note
    }
}

public struct PreDrawComplianceAudit: Codable, Sendable, Equatable {
    public var isCompliant: Bool
    public var violations: [String]

    public init(isCompliant: Bool, violations: [String]) {
        self.isCompliant = isCompliant
        self.violations = violations
    }
}

// MARK: - Hydration & Sleep Models (F19)

public struct HydrationTarget: Codable, Sendable, Equatable {
    public var baseMl: Double
    public var heatModifierMl: Double
    public var creatineBonusMl: Double
    public var totalMl: Double
    public var usedFallbackWeather: Bool

    public init(
        baseMl: Double,
        heatModifierMl: Double,
        creatineBonusMl: Double,
        totalMl: Double,
        usedFallbackWeather: Bool
    ) {
        self.baseMl = baseMl
        self.heatModifierMl = heatModifierMl
        self.creatineBonusMl = creatineBonusMl
        self.totalMl = totalMl
        self.usedFallbackWeather = usedFallbackWeather
    }
}

public typealias HydrationTargetResult = HydrationTarget

public enum SleepDeepLinkAction: String, Codable, Sendable, Equatable {
    case wakeConfirm
}

// MARK: - Coach NLP & Prescription Models (F20)

public struct CoachNLPParseResult: Codable, Sendable, Equatable {
    public var detectedWeightsKg: [Double]
    public var addedOilKcal: Double
    public var detectedPainLevel: Int?
    public var detectedFoods: [String]
    public var detectedCaffeineHour: Int?
    public var requiresUserConfirmation: Bool

    public init(
        detectedWeightsKg: [Double],
        addedOilKcal: Double,
        detectedPainLevel: Int?,
        detectedFoods: [String],
        detectedCaffeineHour: Int? = nil,
        requiresUserConfirmation: Bool = true
    ) {
        self.detectedWeightsKg = detectedWeightsKg
        self.addedOilKcal = addedOilKcal
        self.detectedPainLevel = detectedPainLevel
        self.detectedFoods = detectedFoods
        self.detectedCaffeineHour = detectedCaffeineHour
        self.requiresUserConfirmation = requiresUserConfirmation
    }
}

public struct DailySnapshot: Codable, Sendable, Equatable {
    public var now: Date
    public var ageYears: Int
    public var massKg: Double
    public var heightCm: Double
    public var sex: BiologicalSex
    public var phase: TrainingPhase
    public var clearance: SpineClearance
    public var latestPainScore: Int
    public var painContext: PainContext
    public var lumbarZone: LumbarZone
    public var latestRedFlags: RedFlagChecklist
    public var delayed24hPainScore: Int?
    public var wokeWithLumbarPain: Bool
    public var proposedLLMExercises: [ExerciseID]
    public var tempC: Double
    public var humidityPct: Double
    public var isIndoor: Bool
    public var creatineSaturationDay: Int?
    public var weatherCacheAgeHours: Double
    public var weeklyCompletedSessions: Int
    public var weeklyPlannedSessions: Int
    public var activityFactor: Double
    public var sleepDebtHours: Double
    public var cnsReadinessRatio: Double
    public var completedBiomarkerAreas: Set<BiomarkerArea>
    public var fatigueWeeks: Int
    public var equipmentProfile: EquipmentProfile
    public var weeklyRunningKm: Double
    public var expectedRunDurationMinutes: Int

    public init(
        now: Date = Date(),
        ageYears: Int = 17,
        massKg: Double = 70.0,
        heightCm: Double = 171.0,
        sex: BiologicalSex = .male,
        phase: TrainingPhase = .phase1,
        clearance: SpineClearance = SpineClearance(),
        latestPainScore: Int = 0,
        painContext: PainContext = .morningStiffness,
        lumbarZone: LumbarZone = .l5s1,
        latestRedFlags: RedFlagChecklist = RedFlagChecklist(),
        delayed24hPainScore: Int? = nil,
        wokeWithLumbarPain: Bool = false,
        proposedLLMExercises: [ExerciseID] = [],
        tempC: Double = 20.0,
        humidityPct: Double = 50.0,
        isIndoor: Bool = false,
        creatineSaturationDay: Int? = nil,
        weatherCacheAgeHours: Double = 0.0,
        weeklyCompletedSessions: Int = 4,
        weeklyPlannedSessions: Int = 5,
        activityFactor: Double = 1.55,
        sleepDebtHours: Double = 0.0,
        cnsReadinessRatio: Double = 1.0,
        completedBiomarkerAreas: Set<BiomarkerArea> = [],
        fatigueWeeks: Int = 0,
        equipmentProfile: EquipmentProfile = .casaDefault,
        weeklyRunningKm: Double = 0.0,
        expectedRunDurationMinutes: Int = 0
    ) {
        self.now = now
        self.ageYears = ageYears
        self.massKg = massKg
        self.heightCm = heightCm
        self.sex = sex
        self.phase = phase
        self.clearance = clearance
        self.latestPainScore = latestPainScore
        self.painContext = painContext
        self.lumbarZone = lumbarZone
        self.latestRedFlags = latestRedFlags
        self.delayed24hPainScore = delayed24hPainScore
        self.wokeWithLumbarPain = wokeWithLumbarPain
        self.proposedLLMExercises = proposedLLMExercises
        self.tempC = tempC
        self.humidityPct = humidityPct
        self.isIndoor = isIndoor
        self.creatineSaturationDay = creatineSaturationDay
        self.weatherCacheAgeHours = weatherCacheAgeHours
        self.weeklyCompletedSessions = weeklyCompletedSessions
        self.weeklyPlannedSessions = weeklyPlannedSessions
        self.activityFactor = activityFactor
        self.sleepDebtHours = sleepDebtHours
        self.cnsReadinessRatio = cnsReadinessRatio
        self.completedBiomarkerAreas = completedBiomarkerAreas
        self.fatigueWeeks = fatigueWeeks
        self.equipmentProfile = equipmentProfile
        self.weeklyRunningKm = weeklyRunningKm
        self.expectedRunDurationMinutes = expectedRunDurationMinutes
    }

    public static func anonymousBaselinePhase1(now: Date) -> DailySnapshot {
        DailySnapshot(
            now: now,
            ageYears: 17,
            massKg: 70.0,
            heightCm: 171.0,
            sex: .male,
            phase: .phase1,
            clearance: SpineClearance(
                plyometricsCleared: false,
                sprintsCleared: false,
                medicalFollowUpCleared: false
            ),
            latestPainScore: 0,
            painContext: .morningStiffness,
            lumbarZone: .l5s1,
            latestRedFlags: RedFlagChecklist(),
            delayed24hPainScore: nil,
            wokeWithLumbarPain: false,
            proposedLLMExercises: [],
            tempC: 20.0,
            humidityPct: 50.0,
            isIndoor: false,
            creatineSaturationDay: nil,
            weatherCacheAgeHours: 0.0,
            weeklyCompletedSessions: 4,
            weeklyPlannedSessions: 5,
            activityFactor: 1.55,
            sleepDebtHours: 0.0,
            cnsReadinessRatio: 1.0,
            completedBiomarkerAreas: [],
            fatigueWeeks: 0,
            equipmentProfile: .casaDefault,
            weeklyRunningKm: 0.0,
            expectedRunDurationMinutes: 0
        )
    }
}

public struct DailyPrescription: Codable, Sendable, Equatable {
    public var logicalDate: String
    public var spineTrafficLight: SpineTrafficLight
    public var blockedExerciseIDs: Set<ExerciseID>
    public var safeSubstitutions: [ExerciseID: ExerciseID]
    public var volumeMultiplier: Double
    public var plyometricsAllowed: Bool
    public var sprintsAllowed: Bool
    public var readinessScore: Double
    public var calorieTarget: Double
    public var proteinTargetG: Double
    public var carbsTargetG: Double
    public var fatTargetG: Double
    public var hydrationTargetMl: Double
    public var sodiumGuidanceMgPerL: Double?
    public var weeklyConsistencyTargetPct: Double
    public var weeklyConsistencyPct: Double
    public var clinicalFlags: [String]

    public init(
        logicalDate: String,
        spineTrafficLight: SpineTrafficLight,
        blockedExerciseIDs: Set<ExerciseID>,
        safeSubstitutions: [ExerciseID: ExerciseID],
        volumeMultiplier: Double,
        plyometricsAllowed: Bool,
        sprintsAllowed: Bool,
        readinessScore: Double,
        calorieTarget: Double,
        proteinTargetG: Double,
        carbsTargetG: Double,
        fatTargetG: Double,
        hydrationTargetMl: Double,
        sodiumGuidanceMgPerL: Double?,
        weeklyConsistencyTargetPct: Double = 80.0,
        weeklyConsistencyPct: Double,
        clinicalFlags: [String] = []
    ) {
        self.logicalDate = logicalDate
        self.spineTrafficLight = spineTrafficLight
        self.blockedExerciseIDs = blockedExerciseIDs
        self.safeSubstitutions = safeSubstitutions
        self.volumeMultiplier = volumeMultiplier
        self.plyometricsAllowed = plyometricsAllowed
        self.sprintsAllowed = sprintsAllowed
        self.readinessScore = readinessScore
        self.calorieTarget = calorieTarget
        self.proteinTargetG = proteinTargetG
        self.carbsTargetG = carbsTargetG
        self.fatTargetG = fatTargetG
        self.hydrationTargetMl = hydrationTargetMl
        self.sodiumGuidanceMgPerL = sodiumGuidanceMgPerL
        self.weeklyConsistencyTargetPct = weeklyConsistencyTargetPct
        self.weeklyConsistencyPct = weeklyConsistencyPct
        self.clinicalFlags = clinicalFlags
    }
}
