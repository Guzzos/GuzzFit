import Foundation
import GRDB

public enum FoodsDatabaseError: Error, Sendable, Equatable {
    case fileNotFound(String)
    case invalidSchema(String)
}

/// Read-only interface to the precompiled `axis_foods.db` bundle asset.
/// Uses SQLite FTS5 (`unicode61 remove_diacritics 2`) with `FTS5QuerySanitizer`.
public final class FoodsDatabase: Sendable {
    public let path: String
    private let dbQueue: DatabaseQueue

    public init(path: String) throws {
        guard FileManager.default.fileExists(atPath: path) else {
            throw FoodsDatabaseError.fileNotFound(path)
        }

        var config = Configuration()
        config.readonly = true

        self.path = path
        self.dbQueue = try DatabaseQueue(path: path, configuration: config)

        let hasRequiredTables = try dbQueue.read { db in
            let count = try Int.fetchOne(
                db,
                sql: "SELECT COUNT(*) FROM sqlite_master WHERE name IN ('foods', 'foods_fts', 'meta')"
            ) ?? 0
            return count == 3
        }
        guard hasRequiredTables else {
            throw FoodsDatabaseError.invalidSchema("Missing foods, foods_fts, or meta table in \(path)")
        }
    }

    /// Searches foods using `FTS5QuerySanitizer` and `unicode61 remove_diacritics 2`.
    public func search(query: String, limit: Int = 30) throws -> [FoodItem] {
        guard limit > 0 else { return [] }
        let sanitized = FTS5QuerySanitizer.sanitize(query)
        guard !sanitized.isEmpty else { return [] }

        return try dbQueue.read { db in
            let sql = """
                SELECT foods.*
                FROM foods
                JOIN foods_fts ON foods.id = foods_fts.rowid
                WHERE foods_fts MATCH ?
                ORDER BY (bm25(foods_fts, 4.0, 1.5, 3.0, 0.5) * foods.quality_score) ASC, foods.id ASC
                LIMIT ?
            """
            return try FoodItem.fetchAll(db, sql: sql, arguments: [sanitized, limit])
        }
    }

    /// Exact EAN barcode lookup (e.g. `779...` Argentine barcodes).
    public func lookupBarcode(_ ean: String) throws -> FoodItem? {
        let cleaned = ean.trimmingCharacters(in: .whitespacesAndNewlines)
            .filter(\.isNumber)
        guard !cleaned.isEmpty else { return nil }

        return try dbQueue.read { db in
            try FoodItem.fetchOne(
                db,
                sql: "SELECT * FROM foods WHERE barcode = ? LIMIT 1",
                arguments: [cleaned]
            )
        }
    }

    /// Reads metadata table (`schema_version`, `built_at_utc`, source counts).
    public func metadata() throws -> [String: String] {
        try dbQueue.read { db in
            let rows = try Row.fetchAll(db, sql: "SELECT key, value FROM meta")
            var out: [String: String] = [:]
            for row in rows {
                if let k: String = row["key"], let v: String = row["value"] {
                    out[k] = v
                }
            }
            return out
        }
    }
}
