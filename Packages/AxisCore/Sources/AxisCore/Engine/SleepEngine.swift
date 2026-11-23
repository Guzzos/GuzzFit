import Foundation

/// Sleep & Mate/Caffeine Engine:
/// - Bounded EWMA Sleep Debt (+1.5 h/night recovery cap, nil != 0)
/// - Exponential caffeine/mate half-life decay (default 6.0 h)
/// - iOS Shortcut deep link parser (`axis://sleep/wake`)
public enum SleepEngine: Sendable {
    public static func ewmaSleepDebtHours(
        nightsHours: [Double?],
        targetHours: Double,
        alpha: Double = 0.30
    ) -> Double {
        let validNights = nightsHours.compactMap { $0 }.filter { $0 >= 0.0 }
        guard !validNights.isEmpty else { return 0.0 }

        let clampedAlpha = min(1.0, max(0.05, alpha))
        let maxEffectiveSleep = targetHours + 1.5
        var debt = 0.0

        for hours in validNights {
            let effectiveSleep = min(hours, maxEffectiveSleep)
            let nightBalance = targetHours - effectiveSleep
            debt = max(0.0, clampedAlpha * nightBalance + (1.0 - clampedAlpha) * debt)
        }

        return debt
    }

    public static func caffeineRemainingFraction(
        hoursSinceLastDose: Double,
        halfLifeHours: Double = 6.0
    ) -> Double {
        guard halfLifeHours > 0 else { return 0.0 }
        return pow(0.5, max(0.0, hoursSinceLastDose) / halfLifeHours)
    }

    public static func parseDeepLink(_ url: URL) -> SleepDeepLinkAction? {
        guard url.scheme?.lowercased() == "axis" else { return nil }
        let host = url.host?.lowercased() ?? ""
        let path = url.path.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        if host == "sleep" && path == "wake" {
            return .wakeConfirm
        }
        return nil
    }
}
