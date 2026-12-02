import Foundation
import AppIntents
import AxisCore

/// SideStore-compatible iOS 17+ Widget / Shortcuts AppIntents (zero `.appex` extension, zero App Groups entitlement).
/// Can be pinned directly to the iPhone Home Screen, Lock Screen, or Control Center via Apple's Shortcuts widget.
@available(iOS 17.0, *)
public struct LogWater250Intent: AppIntent {
    public static let title: LocalizedStringResource = "Tomar 250 ml de agua (Guzzfit)"
    public static let description = IntentDescription("Suma un vaso de 250 ml a tu hidratación de hoy sin abrir la app.")
    public static let openAppWhenRun: Bool = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let total = QuickActionIntentStore.addWaterMl(250.0)
        return .result(dialog: "+250 ml registrados · Total hoy: \(Int(total.rounded())) ml")
    }
}

@available(iOS 17.0, *)
public struct LogWater500Intent: AppIntent {
    public static let title: LocalizedStringResource = "Tomar 500 ml de agua (Guzzfit)"
    public static let description = IntentDescription("Suma una botella chica de 500 ml a tu hidratación de hoy.")
    public static let openAppWhenRun: Bool = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let total = QuickActionIntentStore.addWaterMl(500.0)
        return .result(dialog: "+500 ml registrados · Total hoy: \(Int(total.rounded())) ml")
    }
}

@available(iOS 17.0, *)
public struct LogQuickWorkoutSetIntent: AppIntent {
    public static let title: LocalizedStringResource = "Marcar serie hecha (Guzzfit)"
    public static let description = IntentDescription("Registra una serie completada del último ejercicio o rutina activa en segundo plano.")
    public static let openAppWhenRun: Bool = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let summary = QuickActionIntentStore.logNextQuickSet()
        return .result(dialog: IntentDialog(stringLiteral: summary))
    }
}

@available(iOS 17.0, *)
public struct QuickSpineOptimalIntent: AppIntent {
    public static let title: LocalizedStringResource = "Columna L1–S1 óptima hoy (Guzzfit)"
    public static let description = IntentDescription("Registra check-in lumbar 0/10 sin dolor para habilitar carga completa.")
    public static let openAppWhenRun: Bool = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        QuickActionIntentStore.markSpineOptimalToday()
        return .result(dialog: "Columna L1–S1 marcada como óptima (0/10) hoy.")
    }
}

@available(iOS 17.0, *)
public struct GuzzfitAppShortcuts: AppShortcutsProvider {
    public static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogWater250Intent(),
            phrases: [
                "Tomé agua en \(.applicationName)",
                "Sumar vaso de agua en \(.applicationName)",
            ],
            shortTitle: "+250 ml Agua",
            systemImageName: "drop.fill"
        )
        AppShortcut(
            intent: LogWater500Intent(),
            phrases: [
                "Tomé botella de agua en \(.applicationName)",
                "Sumar medio litro en \(.applicationName)",
            ],
            shortTitle: "+500 ml Agua",
            systemImageName: "waterbottle.fill"
        )
        AppShortcut(
            intent: LogQuickWorkoutSetIntent(),
            phrases: [
                "Serie hecha en \(.applicationName)",
                "Marcar serie en \(.applicationName)",
            ],
            shortTitle: "✓ Serie Hecha",
            systemImageName: "checkmark.circle.fill"
        )
        AppShortcut(
            intent: QuickSpineOptimalIntent(),
            phrases: [
                "Columna óptima en \(.applicationName)",
            ],
            shortTitle: "Columna Óptima",
            systemImageName: "figure.stand"
        )
    }
}

private enum QuickActionIntentStore {
    @MainActor
    static func addWaterMl(_ delta: Double, now: Date = Date()) -> Double {
        let cutoff = UserDefaults.standard.object(forKey: "axis.settings.logical_cutoff_hour") as? Int ?? 4
        let day = LogicalClock.logicalDay(for: now, cutoffHour: cutoff)
        let store = LocalProfileStateStore()
        var state = store.load() ?? DailyPersistentState(snapshot: DailySnapshot.anonymousBaselinePhase1(now: now))
        let updated = max(0.0, (state.waterByLogicalDate[day] ?? 0.0) + delta)
        state.waterByLogicalDate[day] = updated
        store.save(state)
        return updated
    }

    @MainActor
    static func logNextQuickSet(now: Date = Date()) -> String {
        let cutoff = UserDefaults.standard.object(forKey: "axis.settings.logical_cutoff_hour") as? Int ?? 4
        let day = LogicalClock.logicalDay(for: now, cutoffHour: cutoff)
        let store = LocalProfileStateStore()
        let saved = store.load()
        let targetExId = saved?.customRoutineIds?.first ?? "bulgarian_split_squat"
        let def = ExerciseCatalog.lookup(targetExId)
        let exName = def?.displayName ?? "Sentadilla Búlgara"

        let baseSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dbPath = baseSupport.appendingPathComponent("GuzzFit/axis_user.sqlite").path
        guard let db = try? UserDatabase(path: dbPath) else {
            return "No se pudo abrir la base local."
        }
        let existing = (try? db.fetchWorkoutSets(logicalDate: day)) ?? []
        let lastForEx = existing.last(where: { $0.exerciseId == targetExId })
        let weight = lastForEx?.weightKg ?? 10.0
        let reps = lastForEx?.reps ?? 10
        let sessionId = existing.last?.sessionId ?? "widget-\(day)"

        let log = WorkoutSetLog(
            sessionId: sessionId,
            logicalDate: day,
            exerciseId: targetExId,
            exerciseName: exName,
            side: .bilateral,
            weightKg: weight,
            reps: reps,
            rir: 2,
            isWorkingSet: true,
            loggedAtUnixMs: Int64(now.timeIntervalSince1970 * 1000.0)
        )
        try? db.logWorkoutSet(log)
        return "✓ Serie \(existing.filter { $0.exerciseId == targetExId }.count + 1) de \(exName) (\(Int(weight)) kg × \(reps)) guardada."
    }

    @MainActor
    static func markSpineOptimalToday(now: Date = Date()) {
        let cutoff = UserDefaults.standard.object(forKey: "axis.settings.logical_cutoff_hour") as? Int ?? 4
        let day = LogicalClock.logicalDay(for: now, cutoffHour: cutoff)
        let store = LocalProfileStateStore()
        var state = store.load() ?? DailyPersistentState(snapshot: DailySnapshot.anonymousBaselinePhase1(now: now))
        state.snapshot.latestPainScore = 0
        state.lastSpineCheckInLogicalDate = day
        store.save(state)
    }
}
