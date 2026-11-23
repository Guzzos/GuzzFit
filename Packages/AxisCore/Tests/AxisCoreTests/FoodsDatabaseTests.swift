import Foundation
import XCTest
@testable import AxisCore

final class FoodsDatabaseTests: XCTestCase {
    private static var foodsDBPath: String {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // AxisCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // AxisCore
            .deletingLastPathComponent() // Packages
            .deletingLastPathComponent() // repoRoot
            .appendingPathComponent("AXISApp/Resources/axis_foods.db")
            .path
    }

    func testOpensReadOnlyQuicklyAndReadsMetadata() throws {
        let start = DispatchTime.now().uptimeNanoseconds
        let db = try FoodsDatabase(path: Self.foodsDBPath)
        let elapsedMs = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000.0
        XCTAssertLessThan(elapsedMs, 50.0)

        let meta = try db.metadata()
        XCTAssertEqual(meta["schema_version"], "1")
        XCTAssertGreaterThanOrEqual(Int(meta["argenfoods_count"] ?? "0") ?? 0, 400)
        XCTAssertGreaterThanOrEqual(Int(meta["usda_count"] ?? "0") ?? 0, 100)
        XCTAssertGreaterThanOrEqual(Int(meta["off_ar_count"] ?? "0") ?? 0, 500)
    }

    func testMissingFileThrowsFileNotFound() {
        XCTAssertThrowsError(try FoodsDatabase(path: "/nonexistent/axis_foods.db"))
    }

    func testFTS5MatchesDiacriticsAndRioplatenseSynonyms() throws {
        let db = try FoodsDatabase(path: Self.foodsDBPath)

        let tuna = try db.search(query: "atun", limit: 15)
        XCTAssertFalse(tuna.isEmpty)

        let palta = try db.search(query: "palta", limit: 10)
        XCTAssertFalse(palta.isEmpty)

        let aguacate = try db.search(query: "aguacate", limit: 10)
        XCTAssertFalse(aguacate.isEmpty)

        let boniato = try db.search(query: "boniato", limit: 10)
        XCTAssertFalse(boniato.isEmpty)
    }

    func testQuerySanitizerHandlesPunctuationAndAdversarialOperators() throws {
        let db = try FoodsDatabase(path: Self.foodsDBPath)

        XCTAssertTrue(try db.search(query: "", limit: 10).isEmpty)
        XCTAssertTrue(try db.search(query: "   \n\t ", limit: 10).isEmpty)
        XCTAssertTrue(try db.search(query: "pollo", limit: 0).isEmpty)

        for q in ["coca-cola", "70%", "OR AND NOT NEAR * : () ^", "\"\"\"pollo\"\"\"", "a*b:c^d"] {
            XCTAssertNoThrow(try db.search(query: q, limit: 10))
        }

        let limited = try db.search(query: "pollo", limit: 2)
        XCTAssertLessThanOrEqual(limited.count, 2)
    }

    func testUntestedArgenfoodsMicronutrientsStayNilWhileUSDAPopulatesThem() throws {
        let db = try FoodsDatabase(path: Self.foodsDBPath)

        let argenChicken = try db.search(query: "pollo", limit: 30)
            .filter { $0.source == .argenfoods }
        XCTAssertFalse(argenChicken.isEmpty)
        XCTAssertTrue(argenChicken.contains { $0.vitDUg == nil })

        let usdaSalmon = try db.search(query: "salmon", limit: 20)
            .filter { $0.source == .usdaCurated }
        XCTAssertFalse(usdaSalmon.isEmpty)
        XCTAssertTrue(usdaSalmon.contains { $0.vitB12Ug != nil || $0.magnesiumMg != nil })
    }

    func testLookupBarcodeFinds779ProductAndReturnsNilForUnknown() throws {
        let db = try FoodsDatabase(path: Self.foodsDBPath)
        XCTAssertNil(try db.lookupBarcode("7799999999999"))
        XCTAssertNil(try db.lookupBarcode("   "))

        let offItems = try db.search(query: "leche", limit: 50)
            .filter { $0.barcode?.hasPrefix("779") == true }
        let sample = try XCTUnwrap(offItems.first)
        let barcode = try XCTUnwrap(sample.barcode)
        let found = try db.lookupBarcode(barcode)
        XCTAssertEqual(found?.id, sample.id)
        XCTAssertEqual(found?.barcode, barcode)
    }
}
