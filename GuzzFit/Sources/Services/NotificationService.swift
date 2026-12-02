import Foundation
import UserNotifications

private struct LocalNotificationSpec: Sendable {
    let identifier: String
    let title: String
    let body: String
    let timeInterval: TimeInterval
    let route: String?
}

/// Bridges `UNUserNotificationCenterDelegate` tap events (`userInfo["route"]`, e.g. `axis://spine/checkin24h`)
/// onto `@MainActor` without crossing non-`Sendable` notification payloads across actors.
public final class AxisNotificationDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    private let onRouteURL: @MainActor @Sendable (URL) -> Void

    public init(onRouteURL: @escaping @MainActor @Sendable (URL) -> Void) {
        self.onRouteURL = onRouteURL
        super.init()
    }

    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if let routeString = response.notification.request.content.userInfo["route"] as? String,
           let url = URL(string: routeString) {
            let handler = onRouteURL
            Task { @MainActor in
                handler(url)
            }
        }
        completionHandler()
    }
}

/// Local-only notification scheduler via `UNUserNotificationCenter` (zero APNs / zero remote push).
/// Enforces a hard ceiling of `maxPendingRequests = 25` (well below iOS's 64 limit),
/// scheduling SideStore Day 5 & Day 6 refresh alerts, 24h delayed spinal check-ins, and rest timers.
public actor NotificationService {
    public static let shared = NotificationService()

    public static let maxPendingRequests = 25

    public enum Identifier {
        public static let sideStoreDay5 = "axis.sidestore.day5"
        public static let sideStoreDay6 = "axis.sidestore.day6"
        public static let spineCheckIn24h = "axis.spine.checkin24h"
        public static let restTimer = "axis.timer.rest"
        public static let atpPcrTimer = "axis.timer.atppcr"
    }

    private static let protectedIdentifiers: Set<String> = [
        Identifier.sideStoreDay5,
        Identifier.sideStoreDay6,
        Identifier.spineCheckIn24h,
    ]

    public init() {}

    nonisolated public static func registerDelegate(_ delegate: UNUserNotificationCenterDelegate) {
        UNUserNotificationCenter.current().delegate = delegate
    }

    public func requestAuthorization() async -> Bool {
        await Self.requestNotificationAuthorization()
    }

    /// Schedules SideStore 7-day refresh reminders at +5 days (432,000 s) and +6 days (518,400 s).
    public func scheduleSideStoreReminders(
        anchoredTo refreshDate: Date = Date(),
        now: Date = Date()
    ) async {
        let day5Date = refreshDate.addingTimeInterval(5 * 86_400)
        let day6Date = refreshDate.addingTimeInterval(6 * 86_400)

        Self.removePending(identifiers: [
            Identifier.sideStoreDay5,
            Identifier.sideStoreDay6,
        ])

        if day5Date > now {
            let spec5 = LocalNotificationSpec(
                identifier: Identifier.sideStoreDay5,
                title: "SideStore: Día 5 de 7",
                body: "Renová GuzzFit con StosVPN + SideStore antes del vencimiento y exportá tu .axisbackup.",
                timeInterval: max(60.0, day5Date.timeIntervalSince(now)),
                route: "axis://backups"
            )
            await Self.enqueueWithBudgetCap(
                spec5,
                protectedIdentifiers: Self.protectedIdentifiers,
                maxPending: Self.maxPendingRequests
            )
        }

        if day6Date > now {
            let spec6 = LocalNotificationSpec(
                identifier: Identifier.sideStoreDay6,
                title: "SideStore: Último día (6/7)",
                body: "GuzzFit vence mañana. Exportá .axisbackup y refrescá en SideStore.",
                timeInterval: max(60.0, day6Date.timeIntervalSince(now)),
                route: "axis://backups"
            )
            await Self.enqueueWithBudgetCap(
                spec6,
                protectedIdentifiers: Self.protectedIdentifiers,
                maxPending: Self.maxPendingRequests
            )
        }
    }

    /// Coalesced 24-hour delayed spine check-in (`FM-MED-03`) triggered after lower-body/running sessions.
    public func scheduleDelayed24hSpineCheckIn(delaySeconds: TimeInterval = 86_400) async {
        Self.removePending(identifiers: [Identifier.spineCheckIn24h])

        let spec = LocalNotificationSpec(
            identifier: Identifier.spineCheckIn24h,
            title: "Check-in lumbar 24 h",
            body: "¿Cómo amaneció tu zona lumbar hoy? Tocá para registrar dolor 0–10 y banderas rojas.",
            timeInterval: max(60.0, delaySeconds),
            route: "axis://spine/checkin24h"
        )
        await Self.enqueueWithBudgetCap(
            spec,
            protectedIdentifiers: Self.protectedIdentifiers,
            maxPending: Self.maxPendingRequests
        )
    }

    public func scheduleRestTimerNotification(
        identifier: String = Identifier.restTimer,
        title: String = "Descanso completado",
        body: String = "Listo para la siguiente serie.",
        afterSeconds: TimeInterval
    ) async {
        guard afterSeconds >= 5.0 else { return }
        Self.removePending(identifiers: [identifier])

        let spec = LocalNotificationSpec(
            identifier: identifier,
            title: title,
            body: body,
            timeInterval: afterSeconds,
            route: nil
        )
        await Self.enqueueWithBudgetCap(
            spec,
            protectedIdentifiers: Self.protectedIdentifiers,
            maxPending: Self.maxPendingRequests
        )
    }

    public func cancelPendingNotifications(identifiers: [String]) async {
        Self.removePending(identifiers: identifiers)
    }

    public func pendingCount() async -> Int {
        await Self.fetchPendingIdentifiers().count
    }

    // MARK: - Nonisolated UNUserNotificationCenter Bridge (Sendable-only boundaries)

    nonisolated private static func requestNotificationAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                continuation.resume(returning: granted)
            }
        }
    }

    nonisolated private static func removePending(identifiers: [String]) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    nonisolated private static func fetchPendingIdentifiers() async -> [String] {
        await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
                continuation.resume(returning: requests.map(\.identifier))
            }
        }
    }

    nonisolated private static func enqueueWithBudgetCap(
        _ spec: LocalNotificationSpec,
        protectedIdentifiers: Set<String>,
        maxPending: Int
    ) async {
        removePending(identifiers: [spec.identifier])
        let currentPendingIDs = await fetchPendingIdentifiers()

        if currentPendingIDs.count >= maxPending {
            let overflowCount = currentPendingIDs.count - maxPending + 1
            let prunable = currentPendingIDs
                .filter { !protectedIdentifiers.contains($0) }
                .prefix(overflowCount)
            if !prunable.isEmpty {
                removePending(identifiers: Array(prunable))
            } else {
                removePending(identifiers: Array(currentPendingIDs.prefix(overflowCount)))
            }
        }

        let content = UNMutableNotificationContent()
        content.title = spec.title
        content.body = spec.body
        content.sound = .default
        if let route = spec.route {
            content.userInfo = ["route": route]
        }

        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(5.0, spec.timeInterval),
            repeats: false
        )
        let request = UNNotificationRequest(
            identifier: spec.identifier,
            content: content,
            trigger: trigger
        )
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            UNUserNotificationCenter.current().add(request) { _ in
                continuation.resume()
            }
        }
    }
}
