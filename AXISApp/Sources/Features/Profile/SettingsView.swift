import SwiftUI
import AxisCore

/// Application Settings: `04:00 AM` logical day cutoff, Outdoor High-Contrast theme,
/// BYOK Gemini API key (stored strictly in `KeychainService`, zero `UserDefaults`),
/// Gemini model ID synced to Keychain, Creatine 28-day window, and Onboarding re-run.
public struct SettingsView: View {
    @Environment(\.axisPalette) private var palette
    @Environment(\.axisLayout) private var layout
    @Environment(DailyStore.self) private var dailyStore
    @Environment(SettingsStore.self) private var settingsStore

    public init() {}

    private var calibrationDay: Int {
        max(1, min(28, dailyStore.snapshot.fatigueWeeks * 7 + max(1, dailyStore.recentSleepNightsHours.count)))
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: layout.cardSpacing) {
                languageAndDisplayCard
                privacyOfflineCard
                onboardingAndLockedEngineCard
            }
            .padding(.horizontal, layout.horizontalPadding)
            .padding(.vertical, 10)
        }
        .background(palette.canvas)
        .navigationTitle("Ajustes")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var languageAndDisplayCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Idioma y Apariencia")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                Picker("Idioma", selection: Bindable(settingsStore).appLanguage) {
                    Text("Español (AR)").tag("es-AR")
                    Text("English").tag("en")
                }
                .pickerStyle(.segmented)

                Toggle("Modo Exterior Alto Contraste (#FFFFFF / #000000)", isOn: Bindable(settingsStore).isOutdoorHighContrast)
            }
        }
    }

    private var privacyOfflineCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Guzzfit Coach · 100% Local")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    AxisPillBadge(
                        "Sin API Keys · Offline",
                        systemImage: "lock.shield.fill",
                        tint: palette.trafficGreen
                    )
                }

                Text("Procesamiento íntegramente en tu iPhone (Coach volumétrico, validación lumbar L1–S1 y protección PII sin servidores ni claves externas).")
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)
            }
        }
    }

    private var onboardingAndLockedEngineCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "lock.shield.fill")
                        .foregroundStyle(palette.trafficGreen)
                    Text("Motor Científico Blindado (Solo Lectura)")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                }

                Text("Las fórmulas y constantes (corte 04:00 AM, Schofield/Henry, Minetti NET, Banister τ, Kouri 6.3, Vermeulen y compuertas L1–S1) están bloqueadas para evitar errores de cálculo.")
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)

                Text("TDEE en 21d · Tendencia en 28d · \(StringsESAR.calibratingBaselineBanner(day: calibrationDay)) · Fase \(dailyStore.snapshot.phase.rawValue)")
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)

                Button {
                    settingsStore.hasCompletedOnboarding = false
                } label: {
                    Label("Re-ejecutar Onboarding (60 s)", systemImage: "arrow.counterclockwise")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
            }
        }
    }
}
