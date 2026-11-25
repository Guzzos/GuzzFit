import Foundation
import GRDB

// MARK: - Food & Nutrition Models

public enum FoodSource: String, Codable, Sendable, CaseIterable {
    case argenfoods = "argenfoods"
    case usdaCurated = "usda_curated"
    case offAR = "off_ar"
}

public enum FoodTrustBadge: String, Codable, Sendable, CaseIterable {
    case argenfoods = "argenfoods"
    case usdaCurated = "usda_curated"
    case offAR = "off_ar"
    case recipe = "recipe"
    case userCustom = "user_custom"

    public init(source: FoodSource) {
        switch source {
        case .argenfoods: self = .argenfoods
        case .usdaCurated: self = .usdaCurated
        case .offAR: self = .offAR
        }
    }
}

public enum FoodPreparationState: String, Codable, Sendable, CaseIterable {
    case raw
    case cooked
    case packaged
    case unknown
}

public struct FoodItem: Codable, Sendable, FetchableRecord, PersistableRecord, Equatable, Identifiable {
    public static let databaseTableName = "foods"

    public var id: Int64
    public var externalId: String
    public var barcode: String?
    public var source: FoodSource
    public var nameEs: String
    public var brand: String?
    public var category: String?
    public var synonymsEs: String?
    public var state: FoodPreparationState
    public var rawToCookedFactor: Double?
    public var servingName: String?
    public var servingGrams: Double?

    public var kcal100g: Double
    public var protein100g: Double
    public var carbs100g: Double
    public var fat100g: Double

    public var fiber100g: Double?
    public var satFat100g: Double?
    public var sodiumMg: Double?
    public var potassiumMg: Double?
    public var calciumMg: Double?
    public var ironMg: Double?
    public var zincMg: Double?
    public var phosphorusMg: Double?
    public var magnesiumMg: Double?
    public var vitCMg: Double?
    public var vitDUg: Double?
    public var vitB6Mg: Double?
    public var vitB12Ug: Double?
    public var folateUg: Double?
    public var omega3G: Double?
    public var cholesterolMg: Double?
    public var sugars100g: Double?
    public var sugarClass: String?
    public var monoFat100g: Double?
    public var polyFat100g: Double?
    public var qualityScore: Double

    public init(
        id: Int64,
        externalId: String,
        barcode: String? = nil,
        source: FoodSource,
        nameEs: String,
        brand: String? = nil,
        category: String? = nil,
        synonymsEs: String? = nil,
        state: FoodPreparationState = .unknown,
        rawToCookedFactor: Double? = nil,
        servingName: String? = nil,
        servingGrams: Double? = nil,
        kcal100g: Double,
        protein100g: Double,
        carbs100g: Double,
        fat100g: Double,
        fiber100g: Double? = nil,
        satFat100g: Double? = nil,
        sodiumMg: Double? = nil,
        potassiumMg: Double? = nil,
        calciumMg: Double? = nil,
        ironMg: Double? = nil,
        zincMg: Double? = nil,
        phosphorusMg: Double? = nil,
        magnesiumMg: Double? = nil,
        vitCMg: Double? = nil,
        vitDUg: Double? = nil,
        vitB6Mg: Double? = nil,
        vitB12Ug: Double? = nil,
        folateUg: Double? = nil,
        omega3G: Double? = nil,
        cholesterolMg: Double? = nil,
        sugars100g: Double? = nil,
        sugarClass: String? = nil,
        monoFat100g: Double? = nil,
        polyFat100g: Double? = nil,
        qualityScore: Double = 1.0
    ) {
        self.id = id
        self.externalId = externalId
        self.barcode = barcode
        self.source = source
        self.nameEs = nameEs
        self.brand = brand
        self.category = category
        self.synonymsEs = synonymsEs
        self.state = state
        self.rawToCookedFactor = rawToCookedFactor
        self.servingName = servingName
        self.servingGrams = servingGrams
        self.kcal100g = kcal100g
        self.protein100g = protein100g
        self.carbs100g = carbs100g
        self.fat100g = fat100g
        self.fiber100g = fiber100g
        self.satFat100g = satFat100g
        self.sodiumMg = sodiumMg
        self.potassiumMg = potassiumMg
        self.calciumMg = calciumMg
        self.ironMg = ironMg
        self.zincMg = zincMg
        self.phosphorusMg = phosphorusMg
        self.magnesiumMg = magnesiumMg
        self.vitCMg = vitCMg
        self.vitDUg = vitDUg
        self.vitB6Mg = vitB6Mg
        self.vitB12Ug = vitB12Ug
        self.folateUg = folateUg
        self.omega3G = omega3G
        self.cholesterolMg = cholesterolMg
        self.sugars100g = sugars100g
        self.sugarClass = sugarClass
        self.monoFat100g = monoFat100g
        self.polyFat100g = polyFat100g
        self.qualityScore = qualityScore
    }

    enum CodingKeys: String, CodingKey {
        case id
        case externalId = "external_id"
        case barcode
        case source
        case nameEs = "name_es"
        case brand
        case category
        case synonymsEs = "synonyms_es"
        case state
        case rawToCookedFactor = "raw_to_cooked_factor"
        case servingName = "serving_name"
        case servingGrams = "serving_grams"
        case kcal100g = "kcal_100g"
        case protein100g = "protein_100g"
        case carbs100g = "carbs_100g"
        case fat100g = "fat_100g"
        case fiber100g = "fiber_100g"
        case satFat100g = "sat_fat_100g"
        case sodiumMg = "sodium_mg"
        case potassiumMg = "potassium_mg"
        case calciumMg = "calcium_mg"
        case ironMg = "iron_mg"
        case zincMg = "zinc_mg"
        case phosphorusMg = "phosphorus_mg"
        case magnesiumMg = "magnesium_mg"
        case vitCMg = "vit_c_mg"
        case vitDUg = "vit_d_ug"
        case vitB6Mg = "vit_b6_mg"
        case vitB12Ug = "vit_b12_ug"
        case folateUg = "folate_ug"
        case omega3G = "omega3_g"
        case cholesterolMg = "cholesterol_mg"
        case sugars100g = "sugars_100g"
        case sugarClass = "sugar_class"
        case monoFat100g = "mono_fat_100g"
        case polyFat100g = "poly_fat_100g"
        case qualityScore = "quality_score"
    }
}

public struct MealLogSnapshot: Codable, Sendable, FetchableRecord, PersistableRecord, Equatable, Identifiable {
    public static let databaseTableName = "meal_logs"

    public var id: String
    public var logicalDate: String
    public var foodExternalId: String?
    public var barcode: String?
    public var comboId: String?
    public var foodName: String
    public var kcal100g: Double
    public var protein100g: Double
    public var carbs100g: Double
    public var fat100g: Double
    public var fiber100g: Double?
    public var vitDUg: Double?
    public var vitB12Ug: Double?
    public var folateUg: Double?
    public var ironMg: Double?
    public var calciumMg: Double?
    public var magnesiumMg: Double?
    public var zincMg: Double?
    public var sodiumMg: Double?
    public var potassiumMg: Double?
    public var omega3G: Double?
    public var vitCMg: Double?
    public var vitB6Mg: Double?
    public var phosphorusMg: Double?
    public var cholesterolMg: Double?
    public var sugars100g: Double?
    public var sugarClass: String?
    public var satFat100g: Double?
    public var monoFat100g: Double?
    public var polyFat100g: Double?
    public var mealSlot: String?
    public var weightGrams: Double
    public var state: FoodPreparationState
    public var trustBadge: FoodTrustBadge
    public var loggedAtUnixMs: Int64

    public init(
        id: String = UUID().uuidString,
        logicalDate: String,
        foodExternalId: String? = nil,
        barcode: String? = nil,
        comboId: String? = nil,
        foodName: String,
        kcal100g: Double,
        protein100g: Double,
        carbs100g: Double,
        fat100g: Double,
        fiber100g: Double? = nil,
        vitDUg: Double? = nil,
        vitB12Ug: Double? = nil,
        folateUg: Double? = nil,
        ironMg: Double? = nil,
        calciumMg: Double? = nil,
        magnesiumMg: Double? = nil,
        zincMg: Double? = nil,
        sodiumMg: Double? = nil,
        potassiumMg: Double? = nil,
        omega3G: Double? = nil,
        vitCMg: Double? = nil,
        vitB6Mg: Double? = nil,
        phosphorusMg: Double? = nil,
        cholesterolMg: Double? = nil,
        sugars100g: Double? = nil,
        sugarClass: String? = nil,
        satFat100g: Double? = nil,
        monoFat100g: Double? = nil,
        polyFat100g: Double? = nil,
        mealSlot: String? = nil,
        weightGrams: Double,
        state: FoodPreparationState,
        trustBadge: FoodTrustBadge,
        loggedAtUnixMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        self.id = id
        self.logicalDate = logicalDate
        self.foodExternalId = foodExternalId
        self.barcode = barcode
        self.comboId = comboId
        self.foodName = foodName
        self.kcal100g = kcal100g
        self.protein100g = protein100g
        self.carbs100g = carbs100g
        self.fat100g = fat100g
        self.fiber100g = fiber100g
        self.vitDUg = vitDUg
        self.vitB12Ug = vitB12Ug
        self.folateUg = folateUg
        self.ironMg = ironMg
        self.calciumMg = calciumMg
        self.magnesiumMg = magnesiumMg
        self.zincMg = zincMg
        self.sodiumMg = sodiumMg
        self.potassiumMg = potassiumMg
        self.omega3G = omega3G
        self.vitCMg = vitCMg
        self.vitB6Mg = vitB6Mg
        self.phosphorusMg = phosphorusMg
        self.cholesterolMg = cholesterolMg
        self.sugars100g = sugars100g
        self.sugarClass = sugarClass
        self.satFat100g = satFat100g
        self.monoFat100g = monoFat100g
        self.polyFat100g = polyFat100g
        self.mealSlot = mealSlot
        self.weightGrams = weightGrams
        self.state = state
        self.trustBadge = trustBadge
        self.loggedAtUnixMs = loggedAtUnixMs
    }

    public var totalKcal: Double { kcal100g * (weightGrams / 100.0) }
    public var totalProteinG: Double { protein100g * (weightGrams / 100.0) }
    public var totalCarbsG: Double { carbs100g * (weightGrams / 100.0) }
    public var totalFatG: Double { fat100g * (weightGrams / 100.0) }

    enum CodingKeys: String, CodingKey {
        case id
        case logicalDate = "logical_date"
        case foodExternalId = "food_external_id"
        case barcode
        case comboId = "combo_id"
        case foodName = "food_name"
        case kcal100g = "kcal_100g"
        case protein100g = "protein_100g"
        case carbs100g = "carbs_100g"
        case fat100g = "fat_100g"
        case fiber100g = "fiber_100g"
        case vitDUg = "vit_d_ug"
        case vitB12Ug = "vit_b12_ug"
        case folateUg = "folate_ug"
        case ironMg = "iron_mg"
        case calciumMg = "calcium_mg"
        case magnesiumMg = "magnesium_mg"
        case zincMg = "zinc_mg"
        case sodiumMg = "sodium_mg"
        case potassiumMg = "potassium_mg"
        case omega3G = "omega3_g"
        case vitCMg = "vit_c_mg"
        case vitB6Mg = "vit_b6_mg"
        case phosphorusMg = "phosphorus_mg"
        case cholesterolMg = "cholesterol_mg"
        case sugars100g = "sugars_100g"
        case sugarClass = "sugar_class"
        case satFat100g = "sat_fat_100g"
        case monoFat100g = "mono_fat_100g"
        case polyFat100g = "poly_fat_100g"
        case mealSlot = "meal_slot"
        case weightGrams = "weight_grams"
        case state
        case trustBadge = "trust_badge"
        case loggedAtUnixMs = "logged_at_unix_ms"
    }
}

public struct MealComboTemplate: Codable, Sendable, FetchableRecord, PersistableRecord, Equatable, Identifiable {
    public static let databaseTableName = "meal_combos"

    public var id: String
    public var name: String
    public var kcal100g: Double
    public var protein100g: Double
    public var carbs100g: Double
    public var fat100g: Double
    public var updatedAtUnixMs: Int64

    public init(
        id: String,
        name: String,
        kcal100g: Double,
        protein100g: Double,
        carbs100g: Double,
        fat100g: Double,
        updatedAtUnixMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        self.id = id
        self.name = name
        self.kcal100g = kcal100g
        self.protein100g = protein100g
        self.carbs100g = carbs100g
        self.fat100g = fat100g
        self.updatedAtUnixMs = updatedAtUnixMs
    }

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case kcal100g = "kcal_100g"
        case protein100g = "protein_100g"
        case carbs100g = "carbs_100g"
        case fat100g = "fat_100g"
        case updatedAtUnixMs = "updated_at_unix_ms"
    }
}

// MARK: - Training & Running Models

public enum BodySide: String, Codable, Sendable, CaseIterable {
    case left
    case right
    case bilateral
}

public typealias ExerciseSide = BodySide

public struct WorkoutSetLog: Codable, Sendable, FetchableRecord, PersistableRecord, Equatable, Identifiable {
    public static let databaseTableName = "workout_logs"

    public var id: String
    public var sessionId: String
    public var logicalDate: String
    public var exerciseId: String
    public var exerciseName: String
    public var side: BodySide
    public var weightKg: Double
    public var reps: Int
    public var rir: Int
    public var isWorkingSet: Bool
    public var rpe: Double?
    public var lumbarPainScore: Int?
    public var notes: String?
    public var loggedAtUnixMs: Int64

    public init(
        id: String = UUID().uuidString,
        sessionId: String,
        logicalDate: String,
        exerciseId: String,
        exerciseName: String,
        side: BodySide = .bilateral,
        weightKg: Double,
        reps: Int,
        rir: Int,
        isWorkingSet: Bool = true,
        rpe: Double? = nil,
        lumbarPainScore: Int? = nil,
        notes: String? = nil,
        loggedAtUnixMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        self.id = id
        self.sessionId = sessionId
        self.logicalDate = logicalDate
        self.exerciseId = exerciseId
        self.exerciseName = exerciseName
        self.side = side
        self.weightKg = weightKg
        self.reps = reps
        self.rir = rir
        self.isWorkingSet = isWorkingSet
        self.rpe = rpe
        self.lumbarPainScore = lumbarPainScore
        self.notes = notes
        self.loggedAtUnixMs = loggedAtUnixMs
    }

    enum CodingKeys: String, CodingKey {
        case id
        case sessionId = "session_id"
        case logicalDate = "logical_date"
        case exerciseId = "exercise_id"
        case exerciseName = "exercise_name"
        case side
        case weightKg = "weight_kg"
        case reps
        case rir
        case isWorkingSet = "is_working_set"
        case rpe
        case lumbarPainScore = "lumbar_pain_score"
        case notes
        case loggedAtUnixMs = "logged_at_unix_ms"
    }
}

public struct RunGPSPoint: Codable, Sendable, Equatable {
    public var timestampMs: Int64
    public var lat: Double
    public var lon: Double
    public var horizontalAccuracyM: Double
    public var speedMps: Double
    public var altitudeM: Double

    public init(
        timestampMs: Int64,
        lat: Double,
        lon: Double,
        horizontalAccuracyM: Double,
        speedMps: Double,
        altitudeM: Double
    ) {
        self.timestampMs = timestampMs
        self.lat = lat
        self.lon = lon
        self.horizontalAccuracyM = horizontalAccuracyM
        self.speedMps = speedMps
        self.altitudeM = altitudeM
    }
}

public struct ActiveRunSession: Codable, Sendable, Equatable {
    public var sessionId: String
    public var startedAtMs: Int64
    public var isActive: Bool
    public var points: [RunGPSPoint]

    public init(
        sessionId: String,
        startedAtMs: Int64,
        isActive: Bool,
        points: [RunGPSPoint]
    ) {
        self.sessionId = sessionId
        self.startedAtMs = startedAtMs
        self.isActive = isActive
        self.points = points
    }
}

// MARK: - Diagnostics & Backup Metadata

public struct UserDatabaseDiagnostics: Codable, Sendable, Equatable {
    public var journalMode: String
    public var busyTimeoutMs: Int
    public var userVersion: Int
    public var integrityOK: Bool
    public var backupPath: String?

    public init(
        journalMode: String,
        busyTimeoutMs: Int,
        userVersion: Int,
        integrityOK: Bool,
        backupPath: String? = nil
    ) {
        self.journalMode = journalMode
        self.busyTimeoutMs = busyTimeoutMs
        self.userVersion = userVersion
        self.integrityOK = integrityOK
        self.backupPath = backupPath
    }
}

public struct SleepSessionRecord: Codable, Sendable, FetchableRecord, PersistableRecord, Equatable, Identifiable {
    public static let databaseTableName = "sleep_sessions"

    public var id: String
    public var logicalDate: String
    public var bedMs: Int64
    public var wakeMs: Int64?
    public var source: String
    public var isNap: Bool

    public init(
        id: String = UUID().uuidString,
        logicalDate: String,
        bedMs: Int64,
        wakeMs: Int64? = nil,
        source: String = "manual",
        isNap: Bool = false
    ) {
        self.id = id
        self.logicalDate = logicalDate
        self.bedMs = bedMs
        self.wakeMs = wakeMs
        self.source = source
        self.isNap = isNap
    }

    public var durationHours: Double? {
        guard let wakeMs, wakeMs >= bedMs else { return nil }
        return Double(wakeMs - bedMs) / 3_600_000.0
    }

    enum CodingKeys: String, CodingKey {
        case id
        case logicalDate = "logical_date"
        case bedMs = "bed_ms"
        case wakeMs = "wake_ms"
        case source
        case isNap = "is_nap"
    }
}

public struct MeasurementEventRecord: Codable, Sendable, FetchableRecord, PersistableRecord, Equatable, Identifiable {
    public static let databaseTableName = "measurement_events"

    public var id: String
    public var logicalDate: String
    public var recordedAtMs: Int64
    public var kind: String
    public var value: Double
    public var unit: String
    public var source: String
    public var plausibility: String
    public var protocolNote: String?

    public init(from event: MeasurementEvent) {
        self.id = event.id
        self.logicalDate = event.logicalDate
        self.recordedAtMs = event.recordedAtMs
        self.kind = event.kind.rawValue
        self.value = event.value
        self.unit = event.unit
        self.source = event.source
        self.plausibility = event.plausibility.rawValue
        self.protocolNote = event.protocolNote
    }

    public func toEvent() -> MeasurementEvent? {
        guard let k = MeasurementKind(rawValue: kind) else { return nil }
        let p = MeasurementPlausibilityStatus(rawValue: plausibility) ?? .accept
        return MeasurementEvent(
            id: id,
            logicalDate: logicalDate,
            recordedAtMs: recordedAtMs,
            kind: k,
            value: value,
            unit: unit,
            source: source,
            plausibility: p,
            protocolNote: protocolNote
        )
    }

    enum CodingKeys: String, CodingKey {
        case id
        case logicalDate = "logical_date"
        case recordedAtMs = "recorded_at_ms"
        case kind
        case value
        case unit
        case source
        case plausibility
        case protocolNote = "protocol_note"
    }
}

public struct UserContainerRecord: Codable, Sendable, FetchableRecord, PersistableRecord, Equatable, Identifiable {
    public static let databaseTableName = "user_containers"

    public var id: String
    public var name: String
    public var volumeMl: Double
    public var innerDimsCm: String?
    public var calibrated: Bool

    public init(id: String, name: String, volumeMl: Double, innerDimsCm: String? = nil, calibrated: Bool) {
        self.id = id
        self.name = name
        self.volumeMl = volumeMl
        self.innerDimsCm = innerDimsCm
        self.calibrated = calibrated
    }

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case volumeMl = "volume_ml"
        case innerDimsCm = "inner_dims_cm"
        case calibrated
    }
}
