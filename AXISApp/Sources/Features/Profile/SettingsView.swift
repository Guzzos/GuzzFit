import SwiftUI
import AxisCore

/// Application Settings: `04:00 AM` logical day cutoff, Outdoor High-Contrast theme,
/// BYOK Gemini API key (stored strictly in `KeychainService`, zero `UserDefaults`),
/// Gemini model ID synced to Keychain, Creatine 28-day window, and Onboarding re-run.
public struct SettingsView: View {
    @Environment(\.axisPalette) private var palette
    @Environment(\.axisLayout) private var layout
    @Environment(AppContainer.self) private var container
    @Environment(DailyStore.self) private var dailyStore
    @Environment(SettingsStore.self) private var settingsStore

    @State private var geminiKeyInput: String = ""
    @State private var hasStoredGeminiKey: Bool = false
    @State private var statusMessage: String?

    public init() {}

    private var calibrationDay: Int {
        max(1, min(28, dailyStore.snapshot.fatigueWeeks * 7 + max(1, dailyStore.recentSleepNightsHours.count)))
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: layout.cardSpacing) {
                clockAndDisplayCard
                byokGeminiCard
                creatineAndHoldOutCard
                onboardingAndCalibrationCard
            }
            .padding(.horizontal, layout.horizontalPadding)
            .padding(.vertical, 10)
        }
        .background(palette.canvas)
        .navigationTitle("Ajustes")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            hasStoredGeminiKey = await container.keychainService.hasValue(account: KeychainService.Account.geminiAPIKey)
        }
    }

    private var clockAndDisplayCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Reloj Lógico y Pantalla")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                Stepper(
                    value: Binding(
                        get: { settingsStore.logicalCutoffHour },
                        set: { container.syncLogicalCutoffHour($0) }
                    ),
                    in: 0...8
                ) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(format: "Corte de día lógico: %02d:00 AM (UTC-3)", settingsStore.logicalCutoffHour))
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                        Text("Configurable (04:00 AM por defecto). Comidas/series entre 00:00 y el cutoff pertenecen al día anterior.")
                            .font(AxisTypography.caption)
                            .foregroundStyle(palette.textSecondary)
                    }
                }

                Toggle("Modo Exterior Alto Contraste (#FFFFFF / #000000)", isOn: Bindable(settingsStore).isOutdoorHighContrast)
            }
        }
    }

    private var byokGeminiCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("AXIS Coach · BYOK Gemini (Opcional)")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    AxisPillBadge(
                        hasStoredGeminiKey ? "Key en Keychain" : "Solo Local",
                        systemImage: "key.fill",
                        tint: hasStoredGeminiKey ? palette.trafficGreen : palette.textSecondary
                    )
                }

                Toggle("Activar BYOK Gemini (con PIIScrubber)", isOn: Bindable(settingsStore).byokGeminiEnabled)

                TextField("Modelo Gemini (ej. gemini-2.5-flash)", text: Bindable(settingsStore).geminiModelId)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)

                SecureField("API Key Gemini (se guarda solo en Keychain)", text: $geminiKeyInput)
                    .textFieldStyle(.roundedBorder)

                HStack(spacing: 8) {
                    Button {
                        saveGeminiKeyToKeychain()
                    } label: {
                        Text("Guardar Key en Keychain")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(geminiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if hasStoredGeminiKey {
                        Button("Eliminar Key", role: .destructive) {
                            deleteGeminiKey()
                        }
                        .buttonStyle(.bordered)
                        .frame(minHeight: 44)
                    }
                }

                if let statusMessage {
                    Text(statusMessage)
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.trafficGreen)
                }
            }
        }
    }

    private var creatineAndHoldOutCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Creatina (14–28d) & Hold-Out TDEE")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                Toggle(
                    "Carga / Saturación de Creatina (+375 ml días 1–28)",
                    isOn: Binding(
                        get: { settingsStore.creatineStartDate != nil },
                        set: { enabled in
                            settingsStore.creatineStartDate = enabled ? Date() : nil
                            container.syncCreatineSaturationDay()
                            dailyStore.refreshPrescription()
                        }
                    )
                )

                if let day = dailyStore.snapshot.creatineSaturationDay {
                    Text("Día \(day)/28 de ventana creatina (+375 ml activo).")
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.trafficGreen)
                }

                Toggle(
                    "Pausa TDEE Adaptativo (Hold-Out retorno 14d)",
                    isOn: Binding(
                        get: { dailyStore.returnHoldOutStartDate != nil },
                        set: { enabled in
                            dailyStore.returnHoldOutStartDate = enabled ? Date() : nil
                            dailyStore.persistState()
                        }
                    )
                )
            }
        }
    }

    private var onboardingAndCalibrationCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Calibración y Onboarding")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                Text("TDEE en 21d · Tendencia en 28d · \(StringsESAR.calibratingBaselineBanner(day: calibrationDay)) · Fase \(dailyStore.snapshot.phase.rawValue) (plyometricsCleared: \(dailyStore.snapshot.clearance.plyometricsCleared ? "true" : "false")).")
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

    private func saveGeminiKeyToKeychain() {
        let trimmed = geminiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let model = settingsStore.geminiModelId
        Task {
            do {
                try await container.keychainService.save(string: trimmed, forAccount: KeychainService.Account.geminiAPIKey)
                try await container.keychainService.save(string: model, forAccount: KeychainService.Account.geminiModelID)
                geminiKeyInput = ""
                hasStoredGeminiKey = true
                statusMessage = "API Key guardada exclusivamente en Keychain."
            } catch {
                statusMessage = "Error guardando en Keychain."
            }
        }
    }

    private func deleteGeminiKey() {
        Task {
            try? await container.keychainService.delete(account: KeychainService.Account.geminiAPIKey)
            hasStoredGeminiKey = false
            settingsStore.byokGeminiEnabled = false
            statusMessage = "API Key eliminada de Keychain."
        }
    }
}
