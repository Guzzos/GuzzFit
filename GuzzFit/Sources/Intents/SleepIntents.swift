import Foundation
import AppIntents
import AxisCore

@available(iOS 17.0, *)
public struct StartSleepIntent: AppIntent {
    public static let title: LocalizedStringResource = "Iniciar registro de sueño (Guzzfit)"
    public static let description = IntentDescription("Registra el inicio del sueño en segundo plano sin abrir la aplicación.")
    public static let openAppWhenRun: Bool = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        let now = Date()
        let defaults = UserDefaults.standard
        let cutoff = defaults.object(forKey: "axis.settings.logical_cutoff_hour") as? Int ?? 4
        var baCal = Calendar(identifier: .gregorian)
        baCal.timeZone = LogicalClock.buenosAiresTimeZone
        let hour = baCal.component(.hour, from: now)

        // Window guard: only auto-accept night bed triggers between 20:00 and 04:00 (F15)
        guard hour >= 20 || hour < 4 else {
            return .result()
        }

        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        defaults.set(nowMs, forKey: "guzzfit.sleep.active_bed_ms")

        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        if let dbPath = docs?.appendingPathComponent("axis_user.sqlite").path,
           let db = try? UserDatabase(path: dbPath) {
            let logicalDay = LogicalClock.logicalDay(for: now, cutoffHour: cutoff)
            try? db.recordSleepSession(
                SleepSessionRecord(
                    id: "intent-\(nowMs)",
                    logicalDate: logicalDay,
                    bedMs: nowMs,
                    wakeMs: nil,
                    source: "app_intent_sleep_mode",
                    isNap: false
                )
            )
        }
        return .result()
    }
}

@available(iOS 17.0, *)
public struct EndSleepIntent: AppIntent {
    public static let title: LocalizedStringResource = "Finalizar sueño y calcular horas (Guzzfit)"
    public static let description = IntentDescription("Registra el despertar en segundo plano sin abrir Guzzfit.")
    public static let openAppWhenRun: Bool = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        let now = Date()
        let defaults = UserDefaults.standard
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let bedMs = Int64(defaults.double(forKey: "guzzfit.sleep.active_bed_ms"))
        guard bedMs > 0, nowMs > bedMs else {
            return .result()
        }
        defaults.removeObject(forKey: "guzzfit.sleep.active_bed_ms")

        let cutoff = defaults.object(forKey: "axis.settings.logical_cutoff_hour") as? Int ?? 4
        let logicalDay = LogicalClock.logicalDay(for: now, cutoffHour: cutoff)
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        if let dbPath = docs?.appendingPathComponent("axis_user.sqlite").path,
           let db = try? UserDatabase(path: dbPath) {
            try? db.recordSleepSession(
                SleepSessionRecord(
                    id: "intent-\(bedMs)",
                    logicalDate: logicalDay,
                    bedMs: bedMs,
                    wakeMs: nowMs,
                    source: "app_intent_alarm_stop",
                    isNap: false
                )
            )
        }
        return .result()
    }
}
