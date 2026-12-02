import Foundation
import AxisCore

/// Launch-time state of local SQLite persistence.
/// Never crashes the app on corruption or failed migration; instead routes UI to `DatabaseRecoveryView`.
public enum DatabaseBootState: Sendable {
    case ready(foods: FoodsDatabase, user: UserDatabase)
    case recoveryRequired(DatabaseRecoveryContext)
}

/// Diagnostic and file-location context passed to `DatabaseRecoveryView`.
public struct DatabaseRecoveryContext: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let title: String
    public let errorMessage: String
    public let databasePath: String
    public let walPath: String?
    public let shmPath: String?
    public let backupPath: String?

    public init(
        id: UUID = UUID(),
        title: String,
        errorMessage: String,
        databasePath: String,
        walPath: String? = nil,
        shmPath: String? = nil,
        backupPath: String? = nil
    ) {
        self.id = id
        self.title = title
        self.errorMessage = errorMessage
        self.databasePath = databasePath
        self.walPath = walPath
        self.shmPath = shmPath
        self.backupPath = backupPath
    }
}

public enum DatabaseManagerError: Error, Sendable, Equatable {
    case bundledFoodsDatabaseMissing
    case recoveryFailed(String)
}

/// Bottom-layer database coordinator for `axis_foods.db` (read-only FTS5 bundle) and
/// `axis_user.db` (read-write WAL pool with `NSFileProtectionCompleteUntilFirstUserAuthentication`).
/// Strictly independent of UI stores so background GPS writes never create reference cycles.
public final class DatabaseManager: @unchecked Sendable {
    private let lock = NSLock()
    private var _foodsDatabase: FoodsDatabase?
    private var _userDatabase: UserDatabase?
    private var _bootState: DatabaseBootState
    private let defaultFoodsBundlePath: String?

    public let userDatabaseDirectoryURL: URL
    public let userDatabaseURL: URL

    public init(
        foodsBundlePath: String? = Bundle.main.path(forResource: "axis_foods", ofType: "db"),
        userDirectoryURL: URL? = nil
    ) {
        self.defaultFoodsBundlePath = foodsBundlePath
        let baseSupport = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? FileManager.default.temporaryDirectory
        let resolvedDir = userDirectoryURL
            ?? baseSupport.appendingPathComponent("GuzzFit", isDirectory: true)
        self.userDatabaseDirectoryURL = resolvedDir
        self.userDatabaseURL = resolvedDir.appendingPathComponent("axis_user.db", isDirectory: false)
        self._bootState = Self.openDatabases(
            foodsBundlePath: foodsBundlePath,
            userDirectoryURL: resolvedDir,
            userDatabaseURL: self.userDatabaseURL
        )
        if case let .ready(foods, user) = self._bootState {
            self._foodsDatabase = foods
            self._userDatabase = user
        }
    }

    public var bootState: DatabaseBootState {
        lock.withLock { _bootState }
    }

    public var foodsDatabase: FoodsDatabase? {
        lock.withLock { _foodsDatabase }
    }

    public var userDatabase: UserDatabase? {
        lock.withLock { _userDatabase }
    }

    @discardableResult
    public func reboot(
        foodsBundlePath: String? = nil
    ) -> DatabaseBootState {
        let resolvedFoodsPath = foodsBundlePath ?? defaultFoodsBundlePath
        let state = Self.openDatabases(
            foodsBundlePath: resolvedFoodsPath,
            userDirectoryURL: userDatabaseDirectoryURL,
            userDatabaseURL: userDatabaseURL
        )
        lock.withLock {
            _bootState = state
            switch state {
            case let .ready(foods, user):
                _foodsDatabase = foods
                _userDatabase = user
            case .recoveryRequired:
                _foodsDatabase = nil
                _userDatabase = nil
            }
        }
        return state
    }

    /// Resets `axis_user.db` only when explicitly confirmed by the user from `DatabaseRecoveryView`
    /// after exporting a copy of the corrupted file / `.bak`.
    public func resetUserDatabaseAfterUserConfirmation(
        foodsBundlePath: String? = nil
    ) -> DatabaseBootState {
        lock.withLock {
            _userDatabase = nil
        }
        let fm = FileManager.default
        let candidates = [
            userDatabaseURL.path,
            userDatabaseURL.path + "-wal",
            userDatabaseURL.path + "-shm",
        ]
        for path in candidates where fm.fileExists(atPath: path) {
            try? fm.removeItem(atPath: path)
        }
        return reboot(foodsBundlePath: foodsBundlePath)
    }

    /// Attempts rollback from the pre-migration `.bak` snapshot created by `UserDatabase`.
    public func attemptRollbackFromPreMigrationBackup(
        foodsBundlePath: String? = nil
    ) -> DatabaseBootState {
        let fm = FileManager.default
        let bakPath = userDatabaseURL.path + ".bak"
        guard fm.fileExists(atPath: bakPath) else {
            return bootState
        }

        lock.withLock {
            _userDatabase = nil
        }
        let quarantinedPath = userDatabaseURL.path + ".corrupt.\(Int(Date().timeIntervalSince1970))"
        try? fm.removeItem(atPath: userDatabaseURL.path + "-wal")
        try? fm.removeItem(atPath: userDatabaseURL.path + "-shm")
        if fm.fileExists(atPath: userDatabaseURL.path) {
            try? fm.moveItem(atPath: userDatabaseURL.path, toPath: quarantinedPath)
        }
        do {
            try fm.copyItem(atPath: bakPath, toPath: userDatabaseURL.path)
            Self.applyBackgroundSafeFileProtection(toUserDatabaseAt: userDatabaseURL)
        } catch {
            return .recoveryRequired(
                DatabaseRecoveryContext(
                    title: "Error al restaurar .bak",
                    errorMessage: error.localizedDescription,
                    databasePath: userDatabaseURL.path,
                    backupPath: bakPath
                )
            )
        }
        return reboot(foodsBundlePath: foodsBundlePath)
    }

    /// Validates and restores an encrypted `.axisbackup` payload directly onto `userDatabaseURL`
    /// during `.recoveryRequired` boot state when `userDatabase == nil`.
    @discardableResult
    public func restoreEncryptedBackupReplacingStore(
        data: Data,
        passphrase: String,
        provider: AESGCMProvider,
        foodsBundlePath: String? = nil
    ) throws -> DatabaseBootState {
        let sqliteBytes = try BackupEnvelope.open(
            envelopeData: data,
            passphrase: passphrase,
            provider: provider
        )
        let sqliteMagic = Data("SQLite format 3\0".utf8)
        guard sqliteBytes.count >= 100, sqliteBytes.prefix(16) == sqliteMagic else {
            throw UserDatabaseError.invalidBackupPayload("Decrypted backup is not a valid SQLite file")
        }

        // Bytes 60..<64 in the SQLite header store PRAGMA user_version (big-endian UInt32).
        let rawVersion = sqliteBytes[60..<64].reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        guard rawVersion >= 1 else {
            throw UserDatabaseError.invalidBackupPayload(
                "Restored SQLite has unsupported user_version: \(rawVersion)"
            )
        }

        let fm = FileManager.default
        let tempURL = fm.temporaryDirectory
            .appendingPathComponent("axis_recovery_validate_\(UUID().uuidString).sqlite", isDirectory: false)
        defer {
            try? fm.removeItem(atPath: tempURL.path)
            try? fm.removeItem(atPath: tempURL.path + "-wal")
            try? fm.removeItem(atPath: tempURL.path + "-shm")
        }

        try sqliteBytes.write(to: tempURL, options: .atomic)
        try {
            let candidateDB = try UserDatabase(path: tempURL.path)
            let diag = try candidateDB.diagnostics()
            guard diag.integrityOK, diag.userVersion >= 1 else {
                throw UserDatabaseError.invalidBackupPayload(
                    "Restored SQLite failed integrity_check or schema version check"
                )
            }
            _ = try candidateDB.fetchMealLogs(logicalDate: "1970-01-01")
            _ = try candidateDB.fetchWorkoutSets(logicalDate: "1970-01-01")
            _ = try candidateDB.recoverActiveRunSession()
        }()

        lock.withLock {
            _userDatabase = nil
        }

        try fm.createDirectory(
            at: userDatabaseDirectoryURL,
            withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication]
        )

        let quarantinedPath = userDatabaseURL.path + ".corrupt.\(Int(Date().timeIntervalSince1970))"
        try? fm.removeItem(atPath: userDatabaseURL.path + "-wal")
        try? fm.removeItem(atPath: userDatabaseURL.path + "-shm")
        if fm.fileExists(atPath: userDatabaseURL.path) {
            try fm.moveItem(atPath: userDatabaseURL.path, toPath: quarantinedPath)
        }

        try sqliteBytes.write(to: userDatabaseURL, options: .atomic)
        Self.applyBackgroundSafeFileProtection(toUserDatabaseAt: userDatabaseURL)
        return reboot(foodsBundlePath: foodsBundlePath)
    }

    // MARK: - Private Opening & File Protection

    private static func openDatabases(
        foodsBundlePath: String?,
        userDirectoryURL: URL,
        userDatabaseURL: URL
    ) -> DatabaseBootState {
        let fm = FileManager.default
        do {
            try fm.createDirectory(
                at: userDirectoryURL,
                withIntermediateDirectories: true,
                attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication]
            )
            applyBackgroundSafeAttributes(toPath: userDirectoryURL.path)

            let foods = try openFoodsDatabase(
                bundlePath: foodsBundlePath,
                fallbackDirectoryURL: userDirectoryURL
            )

            // Apply protection before and after UserDatabase initialization so newly created
            // WAL/SHM sidecars inherit `completeUntilFirstUserAuthentication`.
            applyBackgroundSafeFileProtection(toUserDatabaseAt: userDatabaseURL)
            let user = try UserDatabase(path: userDatabaseURL.path)
            applyBackgroundSafeFileProtection(toUserDatabaseAt: userDatabaseURL)

            return .ready(foods: foods, user: user)
        } catch let error as UserDatabaseError {
            let bakPath: String?
            let message: String
            switch error {
            case let .corruptedDatabase(detail):
                message = detail
                let candidateBak = userDatabaseURL.path + ".bak"
                bakPath = fm.fileExists(atPath: candidateBak) ? candidateBak : nil
            case let .migrationFailed(detail, backup):
                message = detail
                bakPath = backup ?? (fm.fileExists(atPath: userDatabaseURL.path + ".bak") ? userDatabaseURL.path + ".bak" : nil)
            case let .invalidBackupPayload(detail):
                message = detail
                bakPath = nil
            }
            return .recoveryRequired(
                DatabaseRecoveryContext(
                    title: "Recuperación de Base de Datos Requerida",
                    errorMessage: message,
                    databasePath: userDatabaseURL.path,
                    walPath: fm.fileExists(atPath: userDatabaseURL.path + "-wal") ? userDatabaseURL.path + "-wal" : nil,
                    shmPath: fm.fileExists(atPath: userDatabaseURL.path + "-shm") ? userDatabaseURL.path + "-shm" : nil,
                    backupPath: bakPath
                )
            )
        } catch {
            let candidateBak = userDatabaseURL.path + ".bak"
            return .recoveryRequired(
                DatabaseRecoveryContext(
                    title: "Error de Inicialización Local",
                    errorMessage: error.localizedDescription,
                    databasePath: userDatabaseURL.path,
                    walPath: fm.fileExists(atPath: userDatabaseURL.path + "-wal") ? userDatabaseURL.path + "-wal" : nil,
                    shmPath: fm.fileExists(atPath: userDatabaseURL.path + "-shm") ? userDatabaseURL.path + "-shm" : nil,
                    backupPath: fm.fileExists(atPath: candidateBak) ? candidateBak : nil
                )
            )
        }
    }

    private static func openFoodsDatabase(
        bundlePath: String?,
        fallbackDirectoryURL: URL
    ) throws -> FoodsDatabase {
        guard let bundlePath, FileManager.default.fileExists(atPath: bundlePath) else {
            throw DatabaseManagerError.bundledFoodsDatabaseMissing
        }

        do {
            return try FoodsDatabase(path: bundlePath)
        } catch {
            // Fallback copy only if direct bundle open fails; never copies on healthy launches.
            let fallbackURL = fallbackDirectoryURL.appendingPathComponent("axis_foods_ro.db", isDirectory: false)
            let fm = FileManager.default
            if !fm.fileExists(atPath: fallbackURL.path) {
                try fm.copyItem(atPath: bundlePath, toPath: fallbackURL.path)
                applyBackgroundSafeAttributes(toPath: fallbackURL.path)
            }
            return try FoodsDatabase(path: fallbackURL.path)
        }
    }

    private static func applyBackgroundSafeFileProtection(toUserDatabaseAt dbURL: URL) {
        let paths = [
            dbURL.path,
            dbURL.path + "-wal",
            dbURL.path + "-shm",
            dbURL.path + ".bak",
        ]
        for path in paths where FileManager.default.fileExists(atPath: path) {
            applyBackgroundSafeAttributes(toPath: path)
        }
    }

    private static func applyBackgroundSafeAttributes(toPath path: String) {
        try? FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
            ofItemAtPath: path
        )
    }
}
