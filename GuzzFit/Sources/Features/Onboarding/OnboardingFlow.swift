import SwiftUI
import UniformTypeIdentifiers
import AxisCore
#if canImport(UIKit)
import UIKit
#endif

public struct CalibratedProfileImportPayload: Codable, Sendable, Equatable {
    public var weightKg: Double?
    public var heightCm: Double?
    public var ageYears: Int?
    public var phase: Int?
    public var plyometricsCleared: Bool?
    public var sprintsCleared: Bool?
    public var medicalFollowUpCleared: Bool?
    public var equipmentProfileId: String?
}

/// 60-second progressive 4-step onboarding placed under `GuzzFit/Sources/Features/Onboarding/`
/// with Phase 1 clinical defaults (`plyometricsCleared = false`, `sprintsCleared = false`)
/// and optional local JSON calibration import (`0` mandatory medical PDFs).
public struct OnboardingFlow: View {
    @Environment(\.axisPalette) private var palette

    public let dailyStore: DailyStore
    public let settingsStore: SettingsStore

    @State private var stepIndex: Int = 0
    @State private var massKg: Double = 70.0
    @State private var heightCm: Double = 171.0
    @State private var ageYears: Int = 17
    @State private var sex: BiologicalSex = .male
    @State private var selectedEquipment: EquipmentProfile = .casaDefault

    // Phase 1 locked defaults: plyometricsCleared = false, sprintsCleared = false
    @State private var phase: TrainingPhase = .phase1
    @State private var plyometricsCleared: Bool = false
    @State private var sprintsCleared: Bool = false

    public init(dailyStore: DailyStore, settingsStore: SettingsStore) {
        self.dailyStore = dailyStore
        self.settingsStore = settingsStore
    }

    private var activeBmrFormulaLabel: String {
        ageYears < 19 ? "Schofield/Henry (< 19 años)" : "Mifflin-St Jeor (≥ 19 años)"
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        AxisPillBadge("Paso \(stepIndex + 1)/4", systemImage: "sparkles")
                        Spacer()
                        AxisPillBadge("Fase 1 Segura", systemImage: "shield.checkmark.fill", tint: palette.trafficGreen)
                    }

                    switch stepIndex {
                    case 0:
                        step1BasicBiometrics
                    case 1:
                        step2EquipmentSelection
                    case 2:
                        step3Phase1SafetyGates
                    default:
                        step4CalibrationAndImport
                    }

                    HStack(spacing: 12) {
                        if stepIndex > 0 {
                            Button("Atrás") {
                                stepIndex -= 1
                            }
                            .buttonStyle(.bordered)
                            .frame(minHeight: 48)
                        }
                        AxisPrimaryButton(stepIndex < 3 ? "Continuar" : "Comenzar Fase 1") {
                            if stepIndex < 3 {
                                stepIndex += 1
                            } else {
                                commitAndFinishOnboarding()
                            }
                        }
                    }
                }
                .padding()
            }
            .background(palette.canvas)
            .navigationTitle("Configuración Guzzfit (60 s)")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var step1BasicBiometrics: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("1. Datos Básicos")
                    .font(AxisTypography.sectionTitle)
                    .foregroundStyle(palette.textPrimary)

                Stepper(value: $massKg, in: 35...180, step: 0.5) {
                    Text("Peso actual: \(String(format: "%.1f", massKg)) kg")
                        .monospacedDigit()
                }
                Stepper(value: $heightCm, in: 130...220, step: 1.0) {
                    Text("Altura: \(Int(heightCm)) cm")
                        .monospacedDigit()
                }
                Stepper(value: $ageYears, in: 14...80) {
                    Text("Edad: \(ageYears) años")
                        .monospacedDigit()
                }

                Picker("Sexo biológico", selection: $sex) {
                    Text("Masculino").tag(BiologicalSex.male)
                    Text("Femenino").tag(BiologicalSex.female)
                }
                .pickerStyle(.segmented)

                AxisPillBadge("Ecuación BMR: \(activeBmrFormulaLabel)")
            }
        }
    }

    private var step2EquipmentSelection: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("2. Perfil de Equipamiento")
                    .font(AxisTypography.sectionTitle)
                    .foregroundStyle(palette.textPrimary)
                Text("Elegí dónde entrenás hoy. Podés cambiar entre Casa, Gimnasio y Parque en 1 tap.")
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)

                ForEach([EquipmentProfile.casaDefault, .gymStandard, .parqueDefault]) { profile in
                    Button {
                        selectedEquipment = profile
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(profile.name)
                                    .font(.headline)
                                    .foregroundStyle(palette.textPrimary)
                                Text(equipmentSummary(for: profile))
                                    .font(.caption)
                                    .foregroundStyle(palette.textSecondary)
                            }
                            Spacer()
                            if selectedEquipment.id == profile.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(palette.accent)
                            }
                        }
                        .padding(10)
                        .background(palette.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var step3Phase1SafetyGates: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("3. Compuertas Clínicas (Fase 1)")
                    .font(AxisTypography.sectionTitle)
                    .foregroundStyle(palette.textPrimary)

                Text("Sin PDFs médicos obligatorios: GuzzFit arranca en Fase 1 con rampa segura de 4 semanas y semáforo lumbar 0–1 / 2–3 / ≥4.")
                    .font(AxisTypography.body)
                    .foregroundStyle(palette.textSecondary)

                Toggle("Fase 1 activa (protección L1–S1)", isOn: .constant(phase == .phase1))
                    .disabled(true)
                Toggle("Pliometría habilitada (plyometricsCleared)", isOn: $plyometricsCleared)
                    .disabled(true)
                Toggle("Sprints máximos habilitados (sprintsCleared)", isOn: $sprintsCleared)
                    .disabled(true)

                Text("Por defecto ambos permanecen bloqueados hasta completar evaluación clínica y semanas sin brotes.")
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.trafficYellow)
            }
        }
    }

    private var step4CalibrationAndImport: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("4. Calibración Progresiva")
                    .font(AxisTypography.sectionTitle)
                    .foregroundStyle(palette.textPrimary)

                HStack {
                    AxisPillBadge("TDEE en 21d", systemImage: "flame.fill")
                    AxisPillBadge("Tendencia en 28d", systemImage: "waveform.path.ecg")
                }

                Text("TDEE en 21d · Tendencia en 28d. Durante los primeros 28 días verás 'Calibrando línea base (día 1/28)' antes de activar alertas de ACWR.")
                    .font(AxisTypography.body)
                    .foregroundStyle(palette.textSecondary)

                Text("Tu historial se guarda automáticamente de forma 100% local en tu iPhone.")
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.trafficGreen)
            }
        }
    }

    private func equipmentSummary(for profile: EquipmentProfile) -> String {
        switch profile.id {
        case "casa":
            return "Barra 7.5 kg · 2 mancuernas · 4×10 kg + 4×5 kg"
        case "gimnasio":
            return "Barra olímpica 20 kg · rack + rulemanes"
        default:
            return "Peso corporal · barra de parque"
        }
    }

    private func commitAndFinishOnboarding() {
        dailyStore.snapshot.massKg = massKg
        dailyStore.snapshot.heightCm = heightCm
        dailyStore.snapshot.ageYears = ageYears
        dailyStore.snapshot.sex = sex
        dailyStore.snapshot.phase = .phase1
        dailyStore.snapshot.clearance = SpineClearance(
            plyometricsCleared: false,
            sprintsCleared: false,
            medicalFollowUpCleared: false
        )
        dailyStore.snapshot.equipmentProfile = selectedEquipment
        settingsStore.selectedEquipmentProfile = selectedEquipment
        dailyStore.refreshPrescription()
        settingsStore.hasCompletedOnboarding = true
    }
}
