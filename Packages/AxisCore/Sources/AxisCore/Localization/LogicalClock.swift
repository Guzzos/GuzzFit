import Foundation

/// Logical day clock anchored to Argentina (`America/Argentina/Buenos_Aires`, UTC-3)
/// with a configurable morning cutoff hour (default 04:00 AM) so late dinners and
/// post-midnight check-ins stay on the athlete's physiological day.
public enum LogicalClock: Sendable {
    public static let buenosAiresTimeZone: TimeZone =
        TimeZone(identifier: "America/Argentina/Buenos_Aires")
        ?? TimeZone(secondsFromGMT: -3 * 3600)!

    public static func logicalDay(
        for date: Date,
        cutoffHour: Int = 4,
        timeZone: TimeZone = buenosAiresTimeZone
    ) -> String {
        let clampedCutoff = min(23, max(0, cutoffHour))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone

        let hour = calendar.component(.hour, from: date)
        let baseStartOfDay = calendar.startOfDay(for: date)
        let logicalDate: Date
        if hour < clampedCutoff,
           let previousDay = calendar.date(byAdding: .day, value: -1, to: baseStartOfDay) {
            logicalDate = previousDay
        } else {
            logicalDate = baseStartOfDay
        }

        let comps = calendar.dateComponents([.year, .month, .day], from: logicalDate)
        let year = comps.year ?? 1970
        let month = comps.month ?? 1
        let day = comps.day ?? 1
        return "\(pad4(year))-\(pad2(month))-\(pad2(day))"
    }

    private static func pad2(_ value: Int) -> String {
        value < 10 ? "0\(value)" : "\(value)"
    }

    private static func pad4(_ value: Int) -> String {
        if value < 10 { return "000\(value)" }
        if value < 100 { return "00\(value)" }
        if value < 1000 { return "0\(value)" }
        return "\(value)"
    }
}
