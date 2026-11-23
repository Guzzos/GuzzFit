import SwiftUI
import AxisCore

/// 1-tap `Casa / Gimnasio / Parque` switcher and persistent plate inventory editor
/// with live `PlateLoader.reachableLoads` validation across barbell, dumbbells, and loose plates.
public struct EquipmentView: View {
    @Environment(\.axisPalette) private var palette
    @Environment(\.axisLayout) private var layout
    @Environment(DailyStore.self) private var dailyStore
    @Environment(SettingsStore.self) private var settingsStore

    @State private var draftProfile: EquipmentProfile = .casaDefault
    @State private var statusMessage: String?

    public init() {}

    private var barbellLoads: [Double] {
        PlateLoader.reachableLoads(mode: .barbell, profile: draftProfile)
    }

    private var twoDBLoads: [Double] {
        PlateLoader.reachableLoads(mode: .twoDumbbells, profile: draftProfile)
    }

    private var oneDBLoads: [Double] {
        PlateLoader.reachableLoads(mode: .oneDumbbell, profile: draftProfile)
    }

    private var looseLoads: [Double] {
        PlateLoader.reachableLoads(mode: .loosePlate, profile: draftProfile)
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: layout.cardSpacing) {
                profilePresetCard
                inventoryEditorCard
                reachableLoadsCard
            }
            .padding(.horizontal, layout.horizontalPadding)
            .padding(.vertical, 10)
        }
        .background(palette.canvas)
        .navigationTitle("Equipamiento")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            draftProfile = settingsStore.selectedEquipmentProfile
        }
    }

    private var profilePresetCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Perfil Activo (1 tap)")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                HStack(spacing: 8) {
                    ForEach(["casa", "gimnasio", "parque"], id: \.self) { id in
                        let preset = settingsStore.profile(forId: id)
                        let selected = (draftProfile.id == id)
                        Button {
                            selectProfile(preset)
                        } label: {
                            Text(preset.name)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(selected ? Color.white : palette.textPrimary)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(selected ? palette.accent : palette.surfaceElevated)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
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

    private var inventoryEditorCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Inventario de Barras y Discos (\(draftProfile.name))")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                Stepper(value: $draftProfile.barbellKg, in: 0...25, step: 0.5) {
                    Text(String(format: "Barra: %.1f kg", draftProfile.barbellKg)).monospacedDigit()
                }
                Stepper(value: $draftProfile.dumbbellHandleKg, in: 0...10, step: 0.5) {
                    Text(String(format: "Mango mancuerna: %.1f kg", draftProfile.dumbbellHandleKg)).monospacedDigit()
                }
                Stepper("Mancuernas disponibles: \(draftProfile.dumbbellCount)", value: $draftProfile.dumbbellCount, in: 0...4)

                plateStepper(denomination: 20.0)
                plateStepper(denomination: 10.0)
                plateStepper(denomination: 5.0)
                plateStepper(denomination: 2.5)
                plateStepper(denomination: 1.25)

                Toggle("Rack de sentadilla disponible", isOn: $draftProfile.hasRack)
                Toggle("Barra olímpica con rulemanes", isOn: $draftProfile.hasBearings)

                AxisPrimaryButton("Guardar Inventario en \(draftProfile.name)", systemImage: "checkmark.circle.fill") {
                    settingsStore.saveEquipmentProfile(draftProfile)
                    settingsStore.selectedEquipmentProfile = draftProfile
                    dailyStore.snapshot.equipmentProfile = draftProfile
                    dailyStore.refreshPrescription()
                    statusMessage = "Inventario de \(draftProfile.name) guardado y aplicado al motor."
                }
            }
        }
    }

    private func plateStepper(denomination: Double) -> some View {
        let currentCount = draftProfile.platesKg[denomination] ?? 0
        return Stepper(
            "Discos de \(String(format: "%.2g", denomination)) kg: \(currentCount)",
            value: Binding(
                get: { draftProfile.platesKg[denomination] ?? 0 },
                set: { newCount in
                    if newCount <= 0 {
                        draftProfile.platesKg.removeValue(forKey: denomination)
                    } else {
                        draftProfile.platesKg[denomination] = newCount
                    }
                }
            ),
            in: 0...16,
            step: 2
        )
    }

    private var reachableLoadsCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Cargas Exactas Calculadas (PlateLoader)")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                loadLine("Barra", loads: barbellLoads)
                loadLine("2 Mancuernas", loads: twoDBLoads)
                loadLine("1 Mancuerna", loads: oneDBLoads)
                loadLine("Discos sueltos", loads: looseLoads)
            }
        }
    }

    private func loadLine(_ title: String, loads: [Double]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(palette.accent)
            Text(loads.isEmpty ? "No disponible" : loads.map { String(format: "%.1f", $0) }.joined(separator: ", ") + " kg")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(palette.textSecondary)
        }
    }

    private func selectProfile(_ profile: EquipmentProfile) {
        draftProfile = profile
        settingsStore.selectedEquipmentProfile = profile
        dailyStore.snapshot.equipmentProfile = profile
        dailyStore.refreshPrescription()
        statusMessage = "Perfil cambiado a \(profile.name)."
    }
}
