import Foundation
import AxisCore

public enum WeekdayKey: String, CaseIterable, Codable, Sendable, Identifiable {
    case mon = "mon"
    case tue = "tue"
    case wed = "wed"
    case thu = "thu"
    case fri = "fri"
    case sat = "sat"
    case sun = "sun"

    public var id: String { rawValue }

    public var shortEs: String {
        switch self {
        case .mon: return "Lun"
        case .tue: return "Mar"
        case .wed: return "Mié"
        case .thu: return "Jue"
        case .fri: return "Vie"
        case .sat: return "Sáb"
        case .sun: return "Dom"
        }
    }

    public var fullEs: String {
        switch self {
        case .mon: return "Lunes"
        case .tue: return "Martes"
        case .wed: return "Miércoles"
        case .thu: return "Jueves"
        case .fri: return "Viernes"
        case .sat: return "Sábado"
        case .sun: return "Domingo"
        }
    }

    public var calendarWeekdayNumber: Int {
        switch self {
        case .sun: return 1
        case .mon: return 2
        case .tue: return 3
        case .wed: return 4
        case .thu: return 5
        case .fri: return 6
        case .sat: return 7
        }
    }

    public static func today(now: Date = Date()) -> WeekdayKey {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = LogicalClock.buenosAiresTimeZone
        let num = cal.component(.weekday, from: now)
        return allCases.first(where: { $0.calendarWeekdayNumber == num }) ?? .mon
    }
}

public enum DayTrainingType: String, CaseIterable, Codable, Sendable, Identifiable {
    case strength = "Fuerza"
    case cardio = "Cardio"
    case cycling = "Bici"
    case rest = "Descanso"

    public var id: String { rawValue }
}

public struct WeeklyDayPlan: Codable, Sendable, Equatable {
    public var dayType: DayTrainingType
    public var exerciseIds: [ExerciseID]

    public init(dayType: DayTrainingType, exerciseIds: [ExerciseID] = []) {
        self.dayType = dayType
        self.exerciseIds = exerciseIds
    }

    public static func defaultSchedule() -> [String: WeeklyDayPlan] {
        [
            WeekdayKey.mon.rawValue: WeeklyDayPlan(
                dayType: .strength,
                exerciseIds: [
                    "press_banca_barra", "press_inclinado_mancuernas", "aperturas_polea",
                    "press_militar_mancuernas", "elevaciones_laterales_polea", "extension_triceps_polea"
                ]
            ),
            WeekdayKey.tue.rawValue: WeeklyDayPlan(dayType: .cardio),
            WeekdayKey.wed.rawValue: WeeklyDayPlan(
                dayType: .strength,
                exerciseIds: [
                    "sentadilla_libre_barra", "prensa_45", "peso_muerto_rumano",
                    "extension_cuadriceps", "curl_femoral_maquina", "gemelos_maquina"
                ]
            ),
            WeekdayKey.thu.rawValue: WeeklyDayPlan(dayType: .cardio),
            WeekdayKey.fri.rawValue: WeeklyDayPlan(
                dayType: .strength,
                exerciseIds: [
                    "jalon_pecho_polea", "remo_polea_baja", "remo_maquina_pecho_apoyado",
                    "face_pull_polea", "curl_barra_z", "curl_martillo"
                ]
            ),
            WeekdayKey.sat.rawValue: WeeklyDayPlan(dayType: .cardio),
            WeekdayKey.sun.rawValue: WeeklyDayPlan(dayType: .cycling),
        ]
    }
}

public struct DailyExercisePerformance: Codable, Sendable, Equatable {
    public var exerciseId: ExerciseID
    public var exerciseName: String
    public var completedSets: Int
    public var totalReps: Int
    public var maxWeightKg: Double
    public var totalVolumeKg: Double

    public init(
        exerciseId: ExerciseID,
        exerciseName: String,
        completedSets: Int,
        totalReps: Int,
        maxWeightKg: Double,
        totalVolumeKg: Double
    ) {
        self.exerciseId = exerciseId
        self.exerciseName = exerciseName
        self.completedSets = completedSets
        self.totalReps = totalReps
        self.maxWeightKg = maxWeightKg
        self.totalVolumeKg = totalVolumeKg
    }
}

public struct DailyStrengthSessionRecord: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var logicalDate: String
    public var weekdayKey: String
    public var finishedAtMs: Int64
    public var exercises: [DailyExercisePerformance]

    public init(
        id: String = UUID().uuidString,
        logicalDate: String,
        weekdayKey: String,
        finishedAtMs: Int64,
        exercises: [DailyExercisePerformance]
    ) {
        self.id = id
        self.logicalDate = logicalDate
        self.weekdayKey = weekdayKey
        self.finishedAtMs = finishedAtMs
        self.exercises = exercises
    }
}

public struct BiomarkerLabValues: Codable, Sendable, Equatable {
    public var ferritinNgMl: Double?
    public var vitDNgMl: Double?
    public var hemoglobinGDl: Double?
    public var tshMiuL: Double?
    public var glucoseMgDl: Double?
    public var totalTestoNgDl: Double?
    public var updatedAtMs: Int64?

    public init(
        ferritinNgMl: Double? = nil,
        vitDNgMl: Double? = nil,
        hemoglobinGDl: Double? = nil,
        tshMiuL: Double? = nil,
        glucoseMgDl: Double? = nil,
        totalTestoNgDl: Double? = nil,
        updatedAtMs: Int64? = nil
    ) {
        self.ferritinNgMl = ferritinNgMl
        self.vitDNgMl = vitDNgMl
        self.hemoglobinGDl = hemoglobinGDl
        self.tshMiuL = tshMiuL
        self.glucoseMgDl = glucoseMgDl
        self.totalTestoNgDl = totalTestoNgDl
        self.updatedAtMs = updatedAtMs
    }
}

/// Persistent local daily & clinical profile state saved atomically to
/// `Application Support/GuzzFit/axis_daily_state.json` with
/// `NSFileProtectionCompleteUntilFirstUserAuthentication` (`FileProtectionType.completeUntilFirstUserAuthentication`)
/// so background GPS runs and morning shortcuts never hit lock-screen access errors (`FM-ARCH-01`).
public struct DailyPersistentState: Codable, Sendable, Equatable {
    public var snapshot: DailySnapshot
    public var lastSpineCheckInLogicalDate: String?
    public var waterByLogicalDate: [String: Double]
    public var fastedWeightsByLogicalDate: [String: Double]
    public var dailyIntakeKcalByLogicalDate: [String: Double]
    public var recentSleepNightsHours: [Double?]
    public var lastCaffeineHour: Int?
    public var minimalModeEnabled: Bool
    public var previousAdaptiveTDEE: Double?
    public var returnHoldOutStartDate: Date?
    public var baselineFingerTaps: Int
    public var latestFingerTapRatio: Double?
    public var birthDateISO: String?
    public var athleteGoal: AthleteGoalInput?
    public var userDisplayName: String?
    public var customRoutineIds: [ExerciseID]?
    public var selectedWeekRamp: Int?
    public var recentRunMinutesByLogicalDate: [String: Double]?
    public var cardioHistory: [CardioSessionRecord]?
    public var biomarkerLabs: BiomarkerLabValues?
    public var weeklyPlan: [String: WeeklyDayPlan]?
    public var activeUsageDates: [String]?
    public var dailyStrengthSessions: [DailyStrengthSessionRecord]?

    public init(
        snapshot: DailySnapshot,
        lastSpineCheckInLogicalDate: String? = nil,
        waterByLogicalDate: [String: Double] = [:],
        fastedWeightsByLogicalDate: [String: Double] = [:],
        dailyIntakeKcalByLogicalDate: [String: Double] = [:],
        recentSleepNightsHours: [Double?] = [],
        lastCaffeineHour: Int? = nil,
        minimalModeEnabled: Bool = false,
        previousAdaptiveTDEE: Double? = nil,
        returnHoldOutStartDate: Date? = nil,
        baselineFingerTaps: Int = 62,
        latestFingerTapRatio: Double? = nil,
        birthDateISO: String? = nil,
        athleteGoal: AthleteGoalInput? = nil,
        userDisplayName: String? = nil,
        customRoutineIds: [ExerciseID]? = nil,
        selectedWeekRamp: Int? = nil,
        recentRunMinutesByLogicalDate: [String: Double]? = nil,
        cardioHistory: [CardioSessionRecord]? = nil,
        biomarkerLabs: BiomarkerLabValues? = nil,
        weeklyPlan: [String: WeeklyDayPlan]? = nil,
        activeUsageDates: [String]? = nil,
        dailyStrengthSessions: [DailyStrengthSessionRecord]? = nil
    ) {
        self.snapshot = snapshot
        self.lastSpineCheckInLogicalDate = lastSpineCheckInLogicalDate
        self.waterByLogicalDate = waterByLogicalDate
        self.fastedWeightsByLogicalDate = fastedWeightsByLogicalDate
        self.dailyIntakeKcalByLogicalDate = dailyIntakeKcalByLogicalDate
        self.recentSleepNightsHours = recentSleepNightsHours
        self.lastCaffeineHour = lastCaffeineHour
        self.minimalModeEnabled = minimalModeEnabled
        self.previousAdaptiveTDEE = previousAdaptiveTDEE
        self.returnHoldOutStartDate = returnHoldOutStartDate
        self.baselineFingerTaps = baselineFingerTaps
        self.latestFingerTapRatio = latestFingerTapRatio
        self.birthDateISO = birthDateISO
        self.athleteGoal = athleteGoal
        self.userDisplayName = userDisplayName
        self.customRoutineIds = customRoutineIds
        self.selectedWeekRamp = selectedWeekRamp
        self.recentRunMinutesByLogicalDate = recentRunMinutesByLogicalDate
        self.cardioHistory = cardioHistory
        self.biomarkerLabs = biomarkerLabs
        self.weeklyPlan = weeklyPlan
        self.activeUsageDates = activeUsageDates
        self.dailyStrengthSessions = dailyStrengthSessions
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.snapshot = (try? c.decodeIfPresent(DailySnapshot.self, forKey: .snapshot)) ?? DailySnapshot.anonymousBaselinePhase1(now: Date())
        self.lastSpineCheckInLogicalDate = try? c.decodeIfPresent(String.self, forKey: .lastSpineCheckInLogicalDate)
        self.waterByLogicalDate = (try? c.decodeIfPresent([String: Double].self, forKey: .waterByLogicalDate)) ?? [:]
        self.fastedWeightsByLogicalDate = (try? c.decodeIfPresent([String: Double].self, forKey: .fastedWeightsByLogicalDate)) ?? [:]
        self.dailyIntakeKcalByLogicalDate = (try? c.decodeIfPresent([String: Double].self, forKey: .dailyIntakeKcalByLogicalDate)) ?? [:]
        self.recentSleepNightsHours = (try? c.decodeIfPresent([Double?].self, forKey: .recentSleepNightsHours)) ?? []
        self.lastCaffeineHour = try? c.decodeIfPresent(Int.self, forKey: .lastCaffeineHour)
        self.minimalModeEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .minimalModeEnabled)) ?? false
        self.previousAdaptiveTDEE = try? c.decodeIfPresent(Double.self, forKey: .previousAdaptiveTDEE)
        self.returnHoldOutStartDate = try? c.decodeIfPresent(Date.self, forKey: .returnHoldOutStartDate)
        self.baselineFingerTaps = (try? c.decodeIfPresent(Int.self, forKey: .baselineFingerTaps)) ?? 62
        self.latestFingerTapRatio = try? c.decodeIfPresent(Double.self, forKey: .latestFingerTapRatio)
        self.birthDateISO = try? c.decodeIfPresent(String.self, forKey: .birthDateISO)
        self.athleteGoal = try? c.decodeIfPresent(AthleteGoalInput.self, forKey: .athleteGoal)
        self.userDisplayName = try? c.decodeIfPresent(String.self, forKey: .userDisplayName)
        self.customRoutineIds = try? c.decodeIfPresent([ExerciseID].self, forKey: .customRoutineIds)
        self.selectedWeekRamp = try? c.decodeIfPresent(Int.self, forKey: .selectedWeekRamp)
        self.recentRunMinutesByLogicalDate = try? c.decodeIfPresent([String: Double].self, forKey: .recentRunMinutesByLogicalDate)
        self.cardioHistory = try? c.decodeIfPresent([CardioSessionRecord].self, forKey: .cardioHistory)
        self.biomarkerLabs = try? c.decodeIfPresent(BiomarkerLabValues.self, forKey: .biomarkerLabs)
        self.weeklyPlan = try? c.decodeIfPresent([String: WeeklyDayPlan].self, forKey: .weeklyPlan)
        self.activeUsageDates = try? c.decodeIfPresent([String].self, forKey: .activeUsageDates)
        self.dailyStrengthSessions = try? c.decodeIfPresent([DailyStrengthSessionRecord].self, forKey: .dailyStrengthSessions)
    }
}

/// Manages JSON persistence of `DailyPersistentState` inside `Application Support/GuzzFit/`.
/// Keeps `UserDefaults` restricted to non-clinical UI preferences while storing biometric,
/// spine, hydration, weight, and adaptive TDEE history safely in protected app support storage.
public struct LocalProfileStateStore: Sendable {
    public let fileURL: URL

    public init(directoryURL: URL? = nil) {
        let baseSupport = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? FileManager.default.temporaryDirectory
        let axisDir = directoryURL ?? baseSupport.appendingPathComponent("GuzzFit", isDirectory: true)
        self.fileURL = axisDir.appendingPathComponent("axis_daily_state.json", isDirectory: false)
    }

    public func load() -> DailyPersistentState? {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return nil
        }
        guard let data = try? Data(contentsOf: fileURL) else {
            return nil
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(DailyPersistentState.self, from: data)
    }

    public func save(_ state: DailyPersistentState) {
        let fm = FileManager.default
        let dirURL = fileURL.deletingLastPathComponent()
        try? fm.createDirectory(
            at: dirURL,
            withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication]
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(state) else { return }

        do {
            try data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            try? fm.setAttributes(
                [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                ofItemAtPath: fileURL.path
            )
        } catch {
            // Fallback atomic write on platforms where completeFileProtectionUntilFirstUserAuthentication
            // attribute is unsupported (e.g., unit test sandboxes).
            try? data.write(to: fileURL, options: [.atomic])
        }
    }
}
