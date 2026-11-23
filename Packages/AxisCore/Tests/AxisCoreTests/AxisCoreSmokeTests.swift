import XCTest
@testable import AxisCore
import GRDB

final class AxisCoreSmokeTests: XCTestCase {
    func testFTS5Unicode61RemoveDiacriticsMatchesAtunToAtunWithAccent() throws {
        let dbQueue = try AxisSmokeDatabase.makeInMemoryQueue()

        try dbQueue.write { db in
            let tuna = FTS5SmokeEntry(nameES: "Atún al natural en agua", synonymsES: "pescado lata")
            try tuna.insert(db)

            let avocado = FTS5SmokeEntry(nameES: "Palta Hass fresca", synonymsES: "aguacate")
            try avocado.insert(db)
        }

        let matches = try AxisSmokeDatabase.search(dbQueue, query: "atun")
        XCTAssertEqual(matches.count, 1)
        XCTAssertEqual(matches.first?.nameES, "Atún al natural en agua")

        XCTAssertEqual(FTS5QuerySanitizer.sanitize("coca-cola 70% OR NOT"), "\"coca\"* \"cola\"* \"70\"*")

        let sanitizedSpecial = try AxisSmokeDatabase.search(dbQueue, query: "Palta-70% OR NOT")
        XCTAssertEqual(sanitizedSpecial.count, 0)

        let avocadoMatches = try AxisSmokeDatabase.search(dbQueue, query: "aguacate")
        XCTAssertEqual(avocadoMatches.count, 1)
        XCTAssertEqual(avocadoMatches.first?.nameES, "Palta Hass fresca")
    }
}
