import Foundation
import GRDB

public enum UserDatabaseError: Error, Sendable, Equatable {
    case corruptedDatabase(String)
    case migrationFailed(String, backupPath: String?)
    case invalidBackupPayload(String)
}

/// Transactional user persistence backed by GRDB `DatabasePool` (`WAL`, `busy_timeout = 5000`).
public final class UserDatabase: Sendable {
    public let path: String
    public let backupPath: String?
    private let dbPool: DatabasePool

    private static let sqliteMagic = Data("SQLite format 3\0".utf8)
    public static let currentSchemaVersion = 3

    public init(
        path: String,
        extraMigrations: [(version: Int, migrate: @Sendable (Database) throws -> Void)] = []
    ) throws {
        let url = URL(fileURLWithPath: path)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        let fm = FileManager.default
        let fileExisted = fm.fileExists(atPath: path)
        if fileExisted {
            let attrs = try fm.attributesOfItem(atPath: path)
            let size = (attrs[.size] as? NSNumber)?.intValue ?? 0
            if size > 0 {
                let handle = try FileHandle(forReadingFrom: url)
                defer { try? handle.close() }
                let header = try handle.read(upToCount: 16) ?? Data()
                guard header == Self.sqliteMagic else {
                    throw UserDatabaseError.corruptedDatabase("Invalid SQLite header at \(path)")
                }
            }
        }

        var config = Configuration()
        config.prepareDatabase { db in
            try db.execute(sql: "PRAGMA busy_timeout = 5000")
            try db.execute(sql: "PRAGMA foreign_keys = ON")
        }

        let pool: DatabasePool
        do {
            pool = try DatabasePool(path: path, configuration: config)
        } catch {
            throw UserDatabaseError.corruptedDatabase("Failed to open UserDatabase: \(error)")
        }

        // Verify integrity on existing databases before migrating
        if fileExisted {
            let check = try pool.read { db in
                try String.fetchOne(db, sql: "PRAGMA integrity_check") ?? ""
            }
            guard check.lowercased() == "ok" else {
                throw UserDatabaseError.corruptedDatabase("PRAGMA integrity_check returned: \(check)")
            }
        }

        let existingVersion = try pool.read { db in
            try Int.fetchOne(db, sql: "PRAGMA user_version") ?? 0
        }

        var allMigrations: [(version: Int, migrate: @Sendable (Database) throws -> Void)] = [
            (1, Self.migrateToV1),
            (2, Self.migrateToV2),
            (3, Self.migrateToV3),
        ]
        allMigrations.append(contentsOf: extraMigrations)
        let pending = allMigrations
            .filter { $0.version > existingVersion }
            .sorted { $0.version < $1.version }

        var createdBakPath: String? = nil
        if !pending.isEmpty && existingVersion > 0 {
            let bakPath = path + ".bak"
            let tmpBak = bakPath + ".tmp"
            try? fm.removeItem(atPath: tmpBak)
            try pool.writeWithoutTransaction { db in
                try db.execute(sql: "VACUUM INTO ?", arguments: [tmpBak])
            }
            if fm.fileExists(atPath: bakPath) {
                try fm.removeItem(atPath: bakPath)
            }
            try fm.moveItem(atPath: tmpBak, toPath: bakPath)
            createdBakPath = bakPath
        }

        for step in pending {
            do {
                try pool.write { db in
                    try step.migrate(db)
                    try db.execute(sql: "PRAGMA user_version = \(step.version)")
                }
            } catch {
                throw UserDatabaseError.migrationFailed(
                    "Migration to v\(step.version) failed: \(error)",
                    backupPath: createdBakPath
                )
            }
        }

        self.path = path
        self.backupPath = createdBakPath
        self.dbPool = pool
    }

    // MARK: - Diagnostics

    public func diagnostics() throws -> UserDatabaseDiagnostics {
        try dbPool.read { db in
            let journalMode = try String.fetchOne(db, sql: "PRAGMA journal_mode") ?? ""
            let busyTimeout = try Int.fetchOne(db, sql: "PRAGMA busy_timeout") ?? 0
            let userVersion = try Int.fetchOne(db, sql: "PRAGMA user_version") ?? 0
            let integrity = try String.fetchOne(db, sql: "PRAGMA integrity_check") ?? ""
            return UserDatabaseDiagnostics(
                journalMode: journalMode,
                busyTimeoutMs: busyTimeout,
                userVersion: userVersion,
                integrityOK: integrity.lowercased() == "ok",
                backupPath: backupPath
            )
        }
    }

    // MARK: - Immutable Meal Snapshots & Combos

    public func logMealSnapshot(_ snapshot: MealLogSnapshot) throws {
        try dbPool.write { db in
            try snapshot.insert(db)
        }
    }

    public func fetchMealLogs(logicalDate: String) throws -> [MealLogSnapshot] {
        try dbPool.read { db in
            try MealLogSnapshot.fetchAll(
                db,
                sql: """
                    SELECT * FROM meal_logs
                    WHERE logical_date = ?
                    ORDER BY logged_at_unix_ms ASC, id ASC
                """,
                arguments: [logicalDate]
            )
        }
    }

    public func saveOrUpdateCombo(
        id: String,
        name: String,
        kcal100g: Double,
        protein100g: Double,
        carbs100g: Double,
        fat100g: Double
    ) throws {
        let combo = MealComboTemplate(
            id: id,
            name: name,
            kcal100g: kcal100g,
            protein100g: protein100g,
            carbs100g: carbs100g,
            fat100g: fat100g
        )
        try dbPool.write { db in
            try combo.save(db)
        }
    }

    public func fetchCombos() throws -> [MealComboTemplate] {
        try dbPool.read { db in
            try MealComboTemplate.fetchAll(db, sql: "SELECT * FROM meal_combos ORDER BY name ASC")
        }
    }

    // MARK: - Immutable Workout Set Logs

    public func logWorkoutSet(_ set: WorkoutSetLog) throws {
        try dbPool.write { db in
            try set.insert(db)
        }
    }

    public func fetchWorkoutSets(logicalDate: String) throws -> [WorkoutSetLog] {
        try dbPool.read { db in
            try WorkoutSetLog.fetchAll(
                db,
                sql: """
                    SELECT * FROM workout_logs
                    WHERE logical_date = ?
                    ORDER BY logged_at_unix_ms ASC, id ASC
                """,
                arguments: [logicalDate]
            )
        }
    }

    // MARK: - Background Run GPS Buffer

    public func appendRunGPSBatch(sessionId: String, points: [RunGPSPoint]) throws {
        guard !points.isEmpty else { return }
        let startMs = points.first?.timestampMs ?? Int64(Date().timeIntervalSince1970 * 1000)
        try dbPool.write { db in
            try db.execute(
                sql: """
                    INSERT INTO active_run_sessions (session_id, started_at_ms, is_active)
                    VALUES (?, ?, 1)
                    ON CONFLICT(session_id) DO UPDATE SET is_active = 1
                """,
                arguments: [sessionId, startMs]
            )
            for pt in points {
                try db.execute(
                    sql: """
                        INSERT INTO run_gps_points (
                            session_id, timestamp_ms, lat, lon,
                            horizontal_accuracy_m, speed_mps, altitude_m
                        ) VALUES (?, ?, ?, ?, ?, ?, ?)
                    """,
                    arguments: [
                        sessionId,
                        pt.timestampMs,
                        pt.lat,
                        pt.lon,
                        pt.horizontalAccuracyM,
                        pt.speedMps,
                        pt.altitudeM,
                    ]
                )
            }
        }
    }

    public func finishRunSession(sessionId: String) throws {
        try dbPool.write { db in
            try db.execute(
                sql: "UPDATE active_run_sessions SET is_active = 0 WHERE session_id = ?",
                arguments: [sessionId]
            )
        }
    }

    public func recoverActiveRunSession() throws -> ActiveRunSession? {
        try dbPool.read { db in
            guard let sessionRow = try Row.fetchOne(
                db,
                sql: """
                    SELECT session_id, started_at_ms, is_active
                    FROM active_run_sessions
                    WHERE is_active = 1
                    ORDER BY started_at_ms DESC
                    LIMIT 1
                """
            ) else {
                return nil
            }
            let sessionId: String = sessionRow["session_id"]
            let startedAtMs: Int64 = sessionRow["started_at_ms"]
            let isActive: Bool = (sessionRow["is_active"] as Int) != 0

            let pointRows = try Row.fetchAll(
                db,
                sql: """
                    SELECT timestamp_ms, lat, lon, horizontal_accuracy_m, speed_mps, altitude_m
                    FROM run_gps_points
                    WHERE session_id = ?
                    ORDER BY timestamp_ms ASC, id ASC
                """,
                arguments: [sessionId]
            )

            let points = pointRows.map { row in
                RunGPSPoint(
                    timestampMs: row["timestamp_ms"],
                    lat: row["lat"],
                    lon: row["lon"],
                    horizontalAccuracyM: row["horizontal_accuracy_m"],
                    speedMps: row["speed_mps"],
                    altitudeM: row["altitude_m"]
                )
            }
            return ActiveRunSession(
                sessionId: sessionId,
                startedAtMs: startedAtMs,
                isActive: isActive,
                points: points
            )
        }
    }

    // MARK: - Atomic Encrypted Backup & Restore

    public func exportEncryptedBackup(passphrase: String, provider: AESGCMProvider) throws -> Data {
        let tmpPath = FileManager.default.temporaryDirectory
            .appendingPathComponent("axis_vacuum_\(UUID().uuidString).sqlite")
            .path
        defer { try? FileManager.default.removeItem(atPath: tmpPath) }

        try dbPool.writeWithoutTransaction { db in
            try db.execute(sql: "VACUUM INTO ?", arguments: [tmpPath])
        }

        let snapshotData = try Data(contentsOf: URL(fileURLWithPath: tmpPath))
        return try BackupEnvelope.seal(
            sqliteData: snapshotData,
            passphrase: passphrase,
            provider: provider
        )
    }

    public func restoreEncryptedBackup(
        data: Data,
        passphrase: String,
        provider: AESGCMProvider
    ) throws {
        let sqliteBytes = try BackupEnvelope.open(
            envelopeData: data,
            passphrase: passphrase,
            provider: provider
        )
        guard sqliteBytes.count >= 16, sqliteBytes.prefix(16) == Self.sqliteMagic else {
            throw UserDatabaseError.invalidBackupPayload("Decrypted backup is not a valid SQLite file")
        }

        let tmpRestorePath = FileManager.default.temporaryDirectory
            .appendingPathComponent("axis_restore_\(UUID().uuidString).sqlite")
            .path
        defer { try? FileManager.default.removeItem(atPath: tmpRestorePath) }

        try sqliteBytes.write(to: URL(fileURLWithPath: tmpRestorePath), options: .atomic)

        var roConfig = Configuration()
        roConfig.readonly = true
        let sourceQueue = try DatabaseQueue(path: tmpRestorePath, configuration: roConfig)

        let integrity = try sourceQueue.read { db in
            try String.fetchOne(db, sql: "PRAGMA integrity_check") ?? ""
        }
        guard integrity.lowercased() == "ok" else {
            throw UserDatabaseError.invalidBackupPayload("Restored SQLite failed integrity_check: \(integrity)")
        }

        let (userVersion, tables) = try sourceQueue.read { db -> (Int, Set<String>) in
            let version = try Int.fetchOne(db, sql: "PRAGMA user_version") ?? 0
            let names = try String.fetchAll(
                db,
                sql: "SELECT name FROM sqlite_master WHERE type = 'table'"
            )
            return (version, Set(names))
        }
        guard userVersion >= 1 else {
            throw UserDatabaseError.invalidBackupPayload(
                "Restored SQLite has unsupported user_version: \(userVersion)"
            )
        }
        let requiredTables: Set<String> = [
            "meal_logs",
            "workout_logs",
            "active_run_sessions",
            "run_gps_points",
        ]
        let missingTables = requiredTables.subtracting(tables)
        guard missingTables.isEmpty else {
            throw UserDatabaseError.invalidBackupPayload(
                "Restored SQLite missing required AXIS tables: \(missingTables.sorted().joined(separator: ", "))"
            )
        }

        try sourceQueue.backup(to: dbPool)
    }

    // MARK: - Schema Migrations

    private static func migrateToV1(_ db: Database) throws {
        try db.execute(sql: """
            CREATE TABLE IF NOT EXISTS meal_logs (
                id TEXT PRIMARY KEY,
                logical_date TEXT NOT NULL,
                food_external_id TEXT,
                barcode TEXT,
                combo_id TEXT,
                food_name TEXT NOT NULL,
                kcal_100g REAL NOT NULL,
                protein_100g REAL NOT NULL,
                carbs_100g REAL NOT NULL,
                fat_100g REAL NOT NULL,
                fiber_100g REAL,
                vit_d_ug REAL,
                vit_b12_ug REAL,
                folate_ug REAL,
                iron_mg REAL,
                calcium_mg REAL,
                magnesium_mg REAL,
                zinc_mg REAL,
                sodium_mg REAL,
                potassium_mg REAL,
                omega3_g REAL,
                weight_grams REAL NOT NULL,
                state TEXT NOT NULL,
                trust_badge TEXT NOT NULL,
                logged_at_unix_ms INTEGER NOT NULL
            );
            CREATE INDEX IF NOT EXISTS idx_meal_logs_date ON meal_logs(logical_date);

            CREATE TABLE IF NOT EXISTS meal_combos (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                kcal_100g REAL NOT NULL,
                protein_100g REAL NOT NULL,
                carbs_100g REAL NOT NULL,
                fat_100g REAL NOT NULL,
                updated_at_unix_ms INTEGER NOT NULL
            );

            CREATE TABLE IF NOT EXISTS workout_logs (
                id TEXT PRIMARY KEY,
                session_id TEXT NOT NULL,
                logical_date TEXT NOT NULL,
                exercise_id TEXT NOT NULL,
                exercise_name TEXT NOT NULL,
                side TEXT NOT NULL,
                weight_kg REAL NOT NULL,
                reps INTEGER NOT NULL,
                rir INTEGER NOT NULL,
                is_working_set INTEGER NOT NULL,
                rpe REAL,
                lumbar_pain_score INTEGER,
                notes TEXT,
                logged_at_unix_ms INTEGER NOT NULL
            );
            CREATE INDEX IF NOT EXISTS idx_workout_logs_date ON workout_logs(logical_date);
            CREATE INDEX IF NOT EXISTS idx_workout_logs_session ON workout_logs(session_id);

            CREATE TABLE IF NOT EXISTS active_run_sessions (
                session_id TEXT PRIMARY KEY,
                started_at_ms INTEGER NOT NULL,
                is_active INTEGER NOT NULL DEFAULT 1
            );

            CREATE TABLE IF NOT EXISTS run_gps_points (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                session_id TEXT NOT NULL REFERENCES active_run_sessions(session_id) ON DELETE CASCADE,
                timestamp_ms INTEGER NOT NULL,
                lat REAL NOT NULL,
                lon REAL NOT NULL,
                horizontal_accuracy_m REAL NOT NULL,
                speed_mps REAL NOT NULL,
                altitude_m REAL NOT NULL
            );
            CREATE INDEX IF NOT EXISTS idx_run_gps_session_ts ON run_gps_points(session_id, timestamp_ms);

            CREATE TABLE IF NOT EXISTS user_settings (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
            );
        """)
    }

    private static func migrateToV2(_ db: Database) throws {
        // Additive columns on meal_logs for Fitia Pro sub-macros & meal slots
        let mealCols = try Row.fetchAll(db, sql: "PRAGMA table_info(meal_logs)").map { ($0["name"] as? String) ?? "" }
        if !mealCols.contains("sugars_100g") {
            try db.execute(sql: "ALTER TABLE meal_logs ADD COLUMN sugars_100g REAL")
        }
        if !mealCols.contains("sugar_class") {
            try db.execute(sql: "ALTER TABLE meal_logs ADD COLUMN sugar_class TEXT")
        }
        if !mealCols.contains("sat_fat_100g") {
            try db.execute(sql: "ALTER TABLE meal_logs ADD COLUMN sat_fat_100g REAL")
        }
        if !mealCols.contains("mono_fat_100g") {
            try db.execute(sql: "ALTER TABLE meal_logs ADD COLUMN mono_fat_100g REAL")
        }
        if !mealCols.contains("poly_fat_100g") {
            try db.execute(sql: "ALTER TABLE meal_logs ADD COLUMN poly_fat_100g REAL")
        }
        if !mealCols.contains("meal_slot") {
            try db.execute(sql: "ALTER TABLE meal_logs ADD COLUMN meal_slot TEXT")
        }

        try db.execute(sql: """
            CREATE TABLE IF NOT EXISTS measurement_events (
                id TEXT PRIMARY KEY,
                logical_date TEXT NOT NULL,
                recorded_at_ms INTEGER NOT NULL,
                kind TEXT NOT NULL,
                value REAL NOT NULL,
                unit TEXT NOT NULL,
                source TEXT NOT NULL,
                plausibility TEXT NOT NULL,
                protocol_note TEXT
            );
            CREATE INDEX IF NOT EXISTS idx_measurement_kind_ts ON measurement_events(kind, recorded_at_ms);

            CREATE TABLE IF NOT EXISTS sleep_sessions (
                id TEXT PRIMARY KEY,
                logical_date TEXT NOT NULL,
                bed_ms INTEGER NOT NULL,
                wake_ms INTEGER,
                source TEXT NOT NULL,
                is_nap INTEGER NOT NULL DEFAULT 0
            );
            CREATE INDEX IF NOT EXISTS idx_sleep_sessions_date ON sleep_sessions(logical_date, bed_ms);

            CREATE TABLE IF NOT EXISTS user_containers (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                volume_ml REAL NOT NULL,
                inner_dims_cm TEXT,
                calibrated INTEGER NOT NULL DEFAULT 0
            );
        """)
    }

    private static func migrateToV3(_ db: Database) throws {
        let mealCols = try Row.fetchAll(db, sql: "PRAGMA table_info(meal_logs)").map { ($0["name"] as? String) ?? "" }
        if !mealCols.contains("vit_c_mg") {
            try db.execute(sql: "ALTER TABLE meal_logs ADD COLUMN vit_c_mg REAL")
        }
        if !mealCols.contains("vit_b6_mg") {
            try db.execute(sql: "ALTER TABLE meal_logs ADD COLUMN vit_b6_mg REAL")
        }
        if !mealCols.contains("phosphorus_mg") {
            try db.execute(sql: "ALTER TABLE meal_logs ADD COLUMN phosphorus_mg REAL")
        }
        if !mealCols.contains("cholesterol_mg") {
            try db.execute(sql: "ALTER TABLE meal_logs ADD COLUMN cholesterol_mg REAL")
        }
    }

    // MARK: - V2 Events (Measurements, Sleep Sessions, User Containers)

    public func recordMeasurementEvent(_ event: MeasurementEvent) throws {
        let record = MeasurementEventRecord(from: event)
        try dbPool.write { db in
            try record.insert(db)
        }
    }

    public func fetchMeasurementEvents(kind: MeasurementKind? = nil) throws -> [MeasurementEvent] {
        try dbPool.read { db in
            let records: [MeasurementEventRecord]
            if let kind {
                records = try MeasurementEventRecord.fetchAll(
                    db,
                    sql: "SELECT * FROM measurement_events WHERE kind = ? ORDER BY recorded_at_ms ASC",
                    arguments: [kind.rawValue]
                )
            } else {
                records = try MeasurementEventRecord.fetchAll(
                    db,
                    sql: "SELECT * FROM measurement_events ORDER BY recorded_at_ms ASC"
                )
            }
            return records.compactMap { $0.toEvent() }
        }
    }

    public func recordSleepSession(_ session: SleepSessionRecord) throws {
        try dbPool.write { db in
            try session.save(db)
        }
    }

    public func fetchSleepSessions() throws -> [SleepSessionRecord] {
        try dbPool.read { db in
            try SleepSessionRecord.fetchAll(
                db,
                sql: "SELECT * FROM sleep_sessions ORDER BY bed_ms ASC"
            )
        }
    }

    public func saveUserContainer(_ container: UserContainerRecord) throws {
        try dbPool.write { db in
            try container.save(db)
        }
    }

    public func fetchUserContainers() throws -> [UserContainerRecord] {
        try dbPool.read { db in
            try UserContainerRecord.fetchAll(
                db,
                sql: "SELECT * FROM user_containers ORDER BY name ASC"
            )
        }
    }

    /// Sums active/completed run durations (in minutes) from `active_run_sessions` + `run_gps_points` since `sinceEpochMs`.
    public func fetchRecentEnduranceMinutes(sinceEpochMs: Int64) throws -> Double {
        try dbPool.read { db in
            let sql = """
            SELECT CASE
                WHEN MAX(p.timestamp_ms) > s.started_at_ms
                THEN (MAX(p.timestamp_ms) - s.started_at_ms) / 60000.0
                ELSE 0.0
            END
            FROM active_run_sessions s
            LEFT JOIN run_gps_points p ON p.session_id = s.session_id
            WHERE s.started_at_ms >= ?
            GROUP BY s.session_id
            """
            let rows = try Double.fetchAll(db, sql: sql, arguments: [sinceEpochMs])
            return rows.reduce(0.0, +)
        }
    }

    /// Fetches all meal logs across all logical dates for complete local historical JSON export.
    public func fetchAllMealLogs() throws -> [MealLogSnapshot] {
        try dbPool.read { db in
            try MealLogSnapshot.fetchAll(
                db,
                sql: "SELECT * FROM meal_logs ORDER BY logical_date ASC, logged_at_unix_ms ASC"
            )
        }
    }

    /// Fetches all workout sets across all logical dates for complete local historical JSON export.
    public func fetchAllWorkoutSets() throws -> [WorkoutSetLog] {
        try dbPool.read { db in
            try WorkoutSetLog.fetchAll(
                db,
                sql: "SELECT * FROM workout_logs ORDER BY logical_date ASC, logged_at_unix_ms ASC"
            )
        }
    }

    /// Fetches all recorded GPS run/cardio sessions and their points for complete historical JSON export.
    public func fetchAllRunSessionsWithPoints() throws -> [(sessionId: String, startedAtMs: Int64, points: [RunGPSPoint])] {
        try dbPool.read { db in
            let sessions = try Row.fetchAll(
                db,
                sql: "SELECT session_id, started_at_ms FROM active_run_sessions ORDER BY started_at_ms ASC"
            )
            return try sessions.map { sRow in
                let sid: String = sRow["session_id"]
                let startedAtMs: Int64 = sRow["started_at_ms"]
                let pointRows = try Row.fetchAll(
                    db,
                    sql: """
                        SELECT timestamp_ms, lat, lon, horizontal_accuracy_m, speed_mps, altitude_m
                        FROM run_gps_points
                        WHERE session_id = ?
                        ORDER BY timestamp_ms ASC, id ASC
                    """,
                    arguments: [sid]
                )
                let pts = pointRows.map { row in
                    RunGPSPoint(
                        timestampMs: row["timestamp_ms"],
                        lat: row["lat"],
                        lon: row["lon"],
                        horizontalAccuracyM: row["horizontal_accuracy_m"],
                        speedMps: row["speed_mps"],
                        altitudeM: row["altitude_m"]
                    )
                }
                return (sessionId: sid, startedAtMs: startedAtMs, points: pts)
            }
        }
    }
}
