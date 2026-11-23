import Foundation
import XCTest
@testable import AxisCore

final class LogicalClockTests: XCTestCase {
    private func bueDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0, _ second: Int = 0) -> Date {
        var comps = DateComponents()
        comps.timeZone = LogicalClock.buenosAiresTimeZone
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = hour
        comps.minute = minute
        comps.second = second
        return Calendar(identifier: .gregorian).date(from: comps)!
    }

    func testAfternoonAndLateEveningMapToSameBuenosAiresDay() {
        XCTAssertEqual(LogicalClock.logicalDay(for: bueDate(2026, 11, 22, 14, 0)), "2026-11-22")
        XCTAssertEqual(LogicalClock.logicalDay(for: bueDate(2026, 11, 22, 23, 59, 59)), "2026-11-22")
    }

    func testCutoffBoundaryAt035959Vs040000() {
        XCTAssertEqual(LogicalClock.logicalDay(for: bueDate(2026, 11, 23, 0, 0, 0), cutoffHour: 4), "2026-11-22")
        XCTAssertEqual(LogicalClock.logicalDay(for: bueDate(2026, 11, 23, 3, 59, 59), cutoffHour: 4), "2026-11-22")
        XCTAssertEqual(LogicalClock.logicalDay(for: bueDate(2026, 11, 23, 4, 0, 0), cutoffHour: 4), "2026-11-23")
    }

    func testMonthYearAndLeapYearRollovers() {
        XCTAssertEqual(LogicalClock.logicalDay(for: bueDate(2027, 1, 1, 2, 30), cutoffHour: 4), "2026-12-31")
        XCTAssertEqual(LogicalClock.logicalDay(for: bueDate(2024, 3, 1, 1, 45), cutoffHour: 4), "2024-02-29")
        XCTAssertEqual(LogicalClock.logicalDay(for: bueDate(2026, 3, 1, 1, 45), cutoffHour: 4), "2026-02-28")
    }

    func testCustomCutoffHourIsClampedSafely() {
        let d = bueDate(2026, 11, 23, 5, 30)
        XCTAssertEqual(LogicalClock.logicalDay(for: d, cutoffHour: 6), "2026-11-22")
        XCTAssertEqual(LogicalClock.logicalDay(for: d, cutoffHour: 0), "2026-11-23")
        XCTAssertEqual(LogicalClock.logicalDay(for: d, cutoffHour: -5), "2026-11-23")
    }
}
