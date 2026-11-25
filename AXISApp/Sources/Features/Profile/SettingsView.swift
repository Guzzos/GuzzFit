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
                languageAndDisplayCard
                byokGeminiCard
                onboardingAndLockedEngineCard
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

    private var byokGeminiCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Guzzfit Coach · BYOK Gemini (Opcional)")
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
