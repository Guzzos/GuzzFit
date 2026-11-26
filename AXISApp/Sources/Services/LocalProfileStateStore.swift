import Foundation
import AxisCore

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
/// `Application Support/AXIS/axis_daily_state.json` with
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
        biomarkerLabs: BiomarkerLabValues? = nil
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
    }
}

/// Manages JSON persistence of `DailyPersistentState` inside `Application Support/AXIS/`.
/// Keeps `UserDefaults` restricted to non-clinical UI preferences while storing biometric,
/// spine, hydration, weight, and adaptive TDEE history safely in protected app support storage.
public struct LocalProfileStateStore: Sendable {
    public let fileURL: URL

    public init(directoryURL: URL? = nil) {
        let baseSupport = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? FileManager.default.temporaryDirectory
        let axisDir = directoryURL ?? baseSupport.appendingPathComponent("AXIS", isDirectory: true)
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
