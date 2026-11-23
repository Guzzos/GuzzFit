import Foundation
import GRDB

public enum AxisCoreInfo {
    public static let version = "1.0.0"
    public static let schemaVersion = 1
}

/// Platform-abstracted AEAD encryption provider (CryptoKit on Apple platforms,
/// portable provider in cross-platform tests).
public protocol AESGCMProvider: Sendable {
    func seal(_ data: Data, key: Data) throws -> Data
    func open(_ combined: Data, key: Data) throws -> Data
}

/// Sanitizes arbitrary user input into safe FTS5 MATCH prefix queries.
public enum FTS5QuerySanitizer {
    private static let reservedOperators: Set<String> = ["AND", "OR", "NOT", "NEAR"]

    public static func sanitize(_ rawQuery: String) -> String {
        let normalized = rawQuery.precomposedStringWithCanonicalMapping
        let stripped = normalized.unicodeScalars.map { scalar -> Character in
            CharacterSet.alphanumerics.contains(scalar) ? Character(scalar) : " "
        }
        let tokens = String(stripped)
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
            .filter { !reservedOperators.contains($0.uppercased()) }

        guard !tokens.isEmpty else { return "" }
        return tokens.map { "\"\($0)\"*" }.joined(separator: " ")
    }
}

/// Lightweight FTS5 smoke helper verifying GRDB + SQLite FTS5 unicode61 diacritic folding.
public struct FTS5SmokeEntry: Codable, FetchableRecord, PersistableRecord, Sendable, Equatable {
    public static let databaseTableName = "smoke_foods"

    public var id: Int64?
    public var nameES: String
    public var synonymsES: String

    public init(id: Int64? = nil, nameES: String, synonymsES: String = "") {
        self.id = id
        self.nameES = nameES
        self.synonymsES = synonymsES
    }

    enum CodingKeys: String, CodingKey {
        case id
        case nameES = "name_es"
        case synonymsES = "synonyms_es"
    }
}

public enum AxisSmokeDatabase {
    public static func makeInMemoryQueue() throws -> DatabaseQueue {
        let dbQueue = try DatabaseQueue()
        try dbQueue.write { db in
            try db.execute(sql: """
                CREATE TABLE smoke_foods (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    name_es TEXT NOT NULL,
                    synonyms_es TEXT NOT NULL DEFAULT ''
                );
                CREATE VIRTUAL TABLE smoke_foods_fts USING fts5(
                    name_es,
                    synonyms_es,
                    content='smoke_foods',
                    content_rowid='id',
                    tokenize='unicode61 remove_diacritics 2'
                );
                CREATE TRIGGER smoke_foods_ai AFTER INSERT ON smoke_foods BEGIN
                    INSERT INTO smoke_foods_fts(rowid, name_es, synonyms_es)
                    VALUES (new.id, new.name_es, new.synonyms_es);
                END;
            """)
        }
        return dbQueue
    }

    public static func search(_ dbQueue: DatabaseQueue, query: String) throws -> [FTS5SmokeEntry] {
        let ftsQuery = FTS5QuerySanitizer.sanitize(query)
        guard !ftsQuery.isEmpty else { return [] }
        return try dbQueue.read { db in
            let sql = """
                SELECT smoke_foods.*
                FROM smoke_foods
                JOIN smoke_foods_fts ON smoke_foods.id = smoke_foods_fts.rowid
                WHERE smoke_foods_fts MATCH ?
                ORDER BY bm25(smoke_foods_fts)
            """
            return try FTS5SmokeEntry.fetchAll(db, sql: sql, arguments: [ftsQuery])
        }
    }
}
