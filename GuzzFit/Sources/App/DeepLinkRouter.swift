import Foundation
import SwiftUI
import Observation
import AxisCore

/// Routes custom `axis://` URLs (`Info.plist` `CFBundleURLSchemes: ["axis"]`)
/// without accepting arbitrary external schemes (`FM-UX-02`).
@MainActor
@Observable
public final class DeepLinkRouter {
    public enum ActiveSheet: Identifiable, Equatable {
        case sleepWakeConfirm
        case spineCheckIn24h

        public var id: String {
            switch self {
            case .sleepWakeConfirm: return "sleep_wake_confirm"
            case .spineCheckIn24h: return "spine_checkin_24h"
            }
        }
    }

    public enum DeepLinkRoute: String, Sendable, Equatable {
        case backups
    }

    public var activeSheet: ActiveSheet?
    public var pendingRoute: DeepLinkRoute?

    public init() {}

    @discardableResult
    public func handle(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), scheme == "guzzfit" || scheme == "axis" else {
            return false
        }

        if let action = SleepEngine.parseDeepLink(url) {
            switch action {
            case .wakeConfirm:
                activeSheet = .sleepWakeConfirm
                return true
            }
        }

        let host = url.host?.lowercased() ?? ""
        let path = url.path.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if host == "spine" && path == "checkin24h" {
            activeSheet = .spineCheckIn24h
            return true
        }
        if host == "backups" {
            pendingRoute = .backups
            return true
        }

        return false
    }
}

/// 1-tap morning sleep wake & lumbar check-in triggered by iOS Alarm Shortcut `axis://sleep/wake`.
public struct SleepWakeConfirmSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.axisPalette) private var palette
    @Environment(DailyStore.self) private var dailyStore

    @State private var sleepHours: Double = 7.5
    @State private var wokeWithLumbarPain: Bool = false
    @State private var hadLateCaffeine: Bool = false
    @State private var lastCaffeineHour: Int = 17

    public init() {}

    private var caffeineFractionAtMidnight: Double {
        guard hadLateCaffeine else { return 0.0 }
        let hoursElapsed = Double(max(0, 24 - lastCaffeineHour))
        return SleepEngine.caffeineRemainingFraction(hoursSinceLastDose: hoursElapsed, halfLifeHours: 6.0)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    AxisCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Confirmar Despertar")
                                .font(AxisTypography.sectionTitle)
                                .foregroundStyle(palette.textPrimary)
                            Text("Registrá tus horas dormidas reales. Las noches sin registro (NULL) nunca cuentan como 0 h.")
                                .font(AxisTypography.caption)
                                .foregroundStyle(palette.textSecondary)

                            Stepper(value: $sleepHours, in: 3.0...12.0, step: 0.5) {
                                HStack {
                                    Text("Sueño estimado")
                                        .foregroundStyle(palette.textPrimary)
                                    Spacer()
                                    Text(String(format: "%.1f h", sleepHours))
                                        .font(.headline.monospacedDigit())
                                        .foregroundStyle(palette.accent)
                                }
                            }
                        }
                    }

                    AxisCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Toggle("¿Te despertó dolor lumbar?", isOn: $wokeWithLumbarPain)
                                .tint(palette.trafficYellow)
                                .foregroundStyle(palette.textPrimary)
                            if wokeWithLumbarPain {
                                Text("Se ajusta el semáforo a AMARILLO preventivo (-30% volumen) y se bloquea extensión/carga axial.")
                                    .font(AxisTypography.caption)
                                    .foregroundStyle(palette.trafficYellow)
                            }
                        }
                    }

                    AxisCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Toggle("Último mate / café", isOn: $hadLateCaffeine)
                                .foregroundStyle(palette.textPrimary)
                            if hadLateCaffeine {
                                Stepper(value: $lastCaffeineHour, in: 6...23) {
                                    Text("Hora último mate/café: \(lastCaffeineHour):00 h")
                                        .monospacedDigit()
                                        .foregroundStyle(palette.textPrimary)
                                }
                                Text("Cafeína residual estimada a las 00:00 h: \(Int((caffeineFractionAtMidnight * 100).rounded()))% (vida media 6 h).")
                                    .font(AxisTypography.caption)
                                    .foregroundStyle(palette.textSecondary)
                            }
                        }
                    }

                    AxisPrimaryButton("Confirmar despertar", systemImage: "sun.max.fill") {
                        dailyStore.recordWakeConfirmation(
                            sleepHours: sleepHours,
                            wokeWithLumbarPain: wokeWithLumbarPain,
                            lastCaffeineHour: hadLateCaffeine ? lastCaffeineHour : nil
                        )
                        dismiss()
                    }
                }
                .padding()
            }
            .background(palette.canvas)
            .navigationTitle("Despertar (axis://sleep/wake)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
    }
}
