import Foundation
import GRDB
import XCTest
@testable import AxisCore

final class UserDatabaseTests: XCTestCase {
    private func makeTempDBPath(suffix: String = "udb") -> String {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("axis_core_test_\(suffix)_\(UUID().uuidString).sqlite")
            .path
    }

    func testInitializesWALBusyTimeoutAndUserVersion() throws {
        let path = makeTempDBPath()
        let db = try UserDatabase(path: path)
        let diag = try db.diagnostics()

        XCTAssertEqual(diag.journalMode.lowercased(), "wal")
        XCTAssertGreaterThanOrEqual(diag.busyTimeoutMs, 5000)
        XCTAssertEqual(diag.userVersion, UserDatabase.currentSchemaVersion)
        XCTAssertTrue(diag.integrityOK)
    }

    func testImmutableMealSnapshotSurvivesComboUpdate() throws {
        let db = try UserDatabase(path: makeTempDBPath())
        let snap = MealLogSnapshot(
            id: "meal-1",
            logicalDate: "2026-11-22",
            comboId: "combo-desayuno",
            foodName: "Desayuno Avena",
            kcal100g: 340,
            protein100g: 22,
            carbs100g: 48,
            fat100g: 6,
            weightGrams: 150,
            state: .cooked,
            trustBadge: .recipe
        )
        try db.logMealSnapshot(snap)
        try db.saveOrUpdateCombo(
            id: "combo-desayuno",
            name: "Desayuno Avena v2",
            kcal100g: 520,
            protein100g: 30,
            carbs100g: 60,
            fat100g: 15
        )

        let meals = try db.fetchMealLogs(logicalDate: "2026-11-22")
        XCTAssertEqual(meals.count, 1)
        XCTAssertEqual(meals.first?.kcal100g ?? 0, 340, accuracy: 0.001)
        XCTAssertEqual(meals.first?.foodName, "Desayuno Avena")

        let combos = try db.fetchCombos()
        XCTAssertEqual(combos.first?.kcal100g ?? 0, 520, accuracy: 0.001)
    }

    func testRunGPSBufferRecoveryAndFinishLifecycle() throws {
        let db = try UserDatabase(path: makeTempDBPath())
        XCTAssertNil(try db.recoverActiveRunSession())

        let pts = (0..<5).map { i in
            RunGPSPoint(
                timestampMs: Int64(1_700_000_000_000 + i * 1000),
                lat: -34.60 + Double(i) * 0.0002,
                lon: -58.38,
                horizontalAccuracyM: 4.0,
                speedMps: 3.2,
                altitudeM: 22.0
            )
        }
        try db.appendRunGPSBatch(sessionId: "run-42", points: pts)
        let recovered = try db.recoverActiveRunSession()
        XCTAssertEqual(recovered?.sessionId, "run-42")
        XCTAssertEqual(recovered?.points.count, 5)
        XCTAssertEqual(recovered?.isActive, true)

        try db.finishRunSession(sessionId: "run-42")
        XCTAssertNil(try db.recoverActiveRunSession())
    }

    func testConcurrentTasksProduceZeroSQLiteBusyErrors() async throws {
        let db = try UserDatabase(path: makeTempDBPath())
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
                for i in 0..<40 {
                    let pt = RunGPSPoint(
                        timestampMs: Int64(1_700_000_000_000 + i * 1000),
                        lat: -34.60,
                        lon: -58.38,
                        horizontalAccuracyM: 4.5,
                        speedMps: 3.0,
                        altitudeM: 20.0
                    )
                    try db.appendRunGPSBatch(sessionId: "run-parallel", points: [pt])
                }
            }
            group.addTask {
                for i in 0..<40 {
                    let set = WorkoutSetLog(
                        id: "set-\(i)",
                        sessionId: "sess-parallel",
                        logicalDate: "2026-11-22",
                        exerciseId: "split_squat",
                        exerciseName: "Split Squat",
                        side: i.isMultiple(of: 2) ? .left : .right,
                        weightKg: 12.0,
                        reps: 8,
                        rir: 2,
                        isWorkingSet: true
                    )
                    try db.logWorkoutSet(set)
                }
            }
            group.addTask {
                for _ in 0..<20 {
                    _ = try db.fetchWorkoutSets(logicalDate: "2026-11-22")
                    _ = try db.recoverActiveRunSession()
                }
            }
            try await group.waitForAll()
        }

        XCTAssertEqual(try db.recoverActiveRunSession()?.points.count, 40)
        XCTAssertEqual(try db.fetchWorkoutSets(logicalDate: "2026-11-22").count, 40)
    }

    func testPreMigrationBackupAndRollbackOnFailedMigration() throws {
        struct ForcedMigrationError: Error {}

        let path = makeTempDBPath(suffix: "mig_rollback")
        do {
            let v1 = try UserDatabase(path: path)
            try v1.logMealSnapshot(MealLogSnapshot(
                id: "m-v1",
                logicalDate: "2026-11-22",
                foodName: "Avena",
                kcal100g: 380,
                protein100g: 13,
                carbs100g: 68,
                fat100g: 6,
                weightGrams: 50,
                state: .raw,
                trustBadge: .usdaCurated
            ))
        }

        XCTAssertThrowsError(
            try UserDatabase(
                path: path,
                extraMigrations: [
                    (UserDatabase.currentSchemaVersion + 1, { db in
                        try db.execute(sql: "CREATE TABLE temp_should_rollback (x INT)")
                        throw ForcedMigrationError()
                    })
                ]
            )
        )

        let bakPath = path + ".bak"
        XCTAssertTrue(FileManager.default.fileExists(atPath: bakPath))

        let reopened = try UserDatabase(path: path)
        let diag = try reopened.diagnostics()
        XCTAssertEqual(diag.userVersion, UserDatabase.currentSchemaVersion)
        XCTAssertTrue(diag.integrityOK)
        XCTAssertEqual(try reopened.fetchMealLogs(logicalDate: "2026-11-22").count, 1)
    }

    func testCorruptedDatabaseHeaderThrowsRecoverableError() throws {
        let badPath = makeTempDBPath(suffix: "corrupt")
        try Data("CORRUPT_NOT_SQLITE".utf8).write(to: URL(fileURLWithPath: badPath))
        XCTAssertThrowsError(try UserDatabase(path: badPath))
    }

    func testRestoreEncryptedBackupRejectsNonAXISSQLiteDatabase() throws {
        struct LocalAEAD: AESGCMProvider, Sendable {
            func seal(_ data: Data, key: Data) throws -> Data {
                var out = Data(key.prefix(12))
                for (i, b) in data.enumerated() {
                    out.append(b ^ key[i % key.count])
                }
                return out
            }

            func open(_ combined: Data, key: Data) throws -> Data {
                let payload = combined.dropFirst(12)
                var out = Data(capacity: payload.count)
                for (i, b) in payload.enumerated() {
                    out.append(b ^ key[i % key.count])
                }
                return out
            }
        }

        let provider = LocalAEAD()
        let dst = try UserDatabase(path: makeTempDBPath(suffix: "dst_schema_guard"))
        try dst.logMealSnapshot(MealLogSnapshot(
            id: "existing-meal",
            logicalDate: "2026-11-22",
            foodName: "Avena",
            kcal100g: 380,
            protein100g: 13,
            carbs100g: 68,
            fat100g: 6,
            weightGrams: 50,
            state: .raw,
            trustBadge: .usdaCurated
        ))

        // Case 1: valid SQLite DB with user_version = 0 and unrelated table
        let foreignPath1 = makeTempDBPath(suffix: "foreign1")
        let q1 = try DatabaseQueue(path: foreignPath1)
        try q1.write { db in
            try db.execute(sql: "CREATE TABLE unrelated (id INTEGER PRIMARY KEY, val TEXT)")
        }
        let foreignEnvelope1 = try BackupEnvelope.seal(
            sqliteData: try Data(contentsOf: URL(fileURLWithPath: foreignPath1)),
            passphrase: "secret",
            provider: provider,
            iterations: 1_000
        )
        XCTAssertThrowsError(
            try dst.restoreEncryptedBackup(data: foreignEnvelope1, passphrase: "secret", provider: provider)
        ) { err in
            guard case UserDatabaseError.invalidBackupPayload = err else {
                return XCTFail("Expected UserDatabaseError.invalidBackupPayload, got \(err)")
            }
        }

        // Case 2: valid SQLite DB with user_version = 1 but missing core AXIS tables
        let foreignPath2 = makeTempDBPath(suffix: "foreign2")
        let q2 = try DatabaseQueue(path: foreignPath2)
        try q2.write { db in
            try db.execute(sql: "CREATE TABLE meal_logs (id TEXT PRIMARY KEY)")
            try db.execute(sql: "PRAGMA user_version = 1")
        }
        let foreignEnvelope2 = try BackupEnvelope.seal(
            sqliteData: try Data(contentsOf: URL(fileURLWithPath: foreignPath2)),
            passphrase: "secret",
            provider: provider,
            iterations: 1_000
        )
        XCTAssertThrowsError(
            try dst.restoreEncryptedBackup(data: foreignEnvelope2, passphrase: "secret", provider: provider)
        ) { err in
            guard case UserDatabaseError.invalidBackupPayload = err else {
                return XCTFail("Expected UserDatabaseError.invalidBackupPayload, got \(err)")
            }
        }

        // Destination database remains intact after rejected restores
        let meals = try dst.fetchMealLogs(logicalDate: "2026-11-22")
        XCTAssertEqual(meals.count, 1)
        XCTAssertEqual(meals.first?.id, "existing-meal")
    }
}
