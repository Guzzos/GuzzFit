import SwiftUI
import AxisCore

/// Outdoor High-Contrast active running cockpit (`28–48 pt` `.monospacedDigit()`),
/// live `< 165 spm` cadence warning, Low Power Mode alert, surface/heel-lift tracking,
/// touch lock (`bloqueo táctil`), `.interactiveDismissDisabled`, crash recovery badge,
/// Minetti energy computation, and `200 m` privacy-trimmed offline route `Canvas`.
public struct RunActiveView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.axisPalette) private var envPalette
    @Environment(\.axisLayout) private var layout
    @Environment(AppContainer.self) private var container
    @Environment(DailyStore.self) private var dailyStore
    @Environment(ActiveRunStore.self) private var activeRunStore
    @Environment(SettingsStore.self) private var settingsStore

    @State private var localOutdoorOverride: Bool = true
    @State private var finishedSummary: FinishedRunSummary?

    private struct FinishedRunSummary {
        let distanceKm: Double
        let minettiKcal: Double
        let trimmedPoints: [RunGPSPoint]
        let rawFilteredCount: Int
    }

    public init() {}

    private var activePalette: AxisPalette {
        (localOutdoorOverride || settingsStore.isOutdoorHighContrast) ? .outdoorHighContrast : envPalette
    }

    private var isCadenceLow: Bool {
        if let spm = activeRunStore.currentCadenceSpm, spm > 0, spm < 165.0 {
            return true
        }
        return false
    }

    private var obliquityGuidance: PelvicObliquityGuidance {
        SpineEngine.pelvicObliquityGuidance(
            leftDeltaMm: 8.0,
            heelLiftWorn: activeRunStore.heelLiftWorn
        )
    }

    private var gpsSprintAudit: SprintMeasurementValidation {
        SpeedEngine.validateSprintMeasurement(distanceMeters: 400.0, source: .gps)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: layout.cardSpacing) {
                    if let summary = finishedSummary {
                        finishedRunSummaryCard(summary)
                    } else {
                        liveRunContent
                    }
                }
                .padding(.horizontal, layout.horizontalPadding)
                .padding(.vertical, 10)
            }
            .background(activePalette.canvas)
            .environment(\.axisPalette, activePalette)
            .navigationTitle("Rodaje Outdoor")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if finishedSummary == nil {
                        Button("Minimizar") {
                            activeRunStore.isPresentingRunSheet = false
                            dismiss()
                        }
                        .disabled(activeRunStore.isTouchLocked)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(localOutdoorOverride ? "OLED" : "Exterior") {
                        localOutdoorOverride.toggle()
                    }
                    .fontWeight(.bold)
                }
            }
            .interactiveDismissDisabled(activeRunStore.isRunning)
            .onAppear {
                localOutdoorOverride = true
            }
        }
    }

    @ViewBuilder
    private var liveRunContent: some View {
        if activeRunStore.startedAtDate != nil && activeRunStore.acceptedPointsCount > 0 {
            AxisPillBadge(
                "Sesión recuperada (\(activeRunStore.acceptedPointsCount) pts GPS en buffer)",
                systemImage: "arrow.clockwise.circle.fill",
                tint: activePalette.trafficGreen
            )
        }

        if activeRunStore.isLowPowerMode {
            AxisCard {
                HStack(spacing: 8) {
                    Image(systemName: "battery.25")
                        .foregroundStyle(activePalette.trafficYellow)
                    Text("Modo Bajo Consumo activo: iOS puede espaciar muestreo GPS en segundo plano.")
                        .font(AxisTypography.caption)
                        .foregroundStyle(activePalette.textPrimary)
                }
            }
        }

        if isCadenceLow {
            AxisCard {
                HStack(spacing: 10) {
                    Image(systemName: "metronome.fill")
                        .font(.title2)
                        .foregroundStyle(activePalette.trafficRed)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Cadencia < 165 spm: pasos más cortos")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(activePalette.trafficRed)
                        Text("Reducí zancada para disminuir impacto axial y pico lumbar L1–S1.")
                            .font(AxisTypography.caption)
                            .foregroundStyle(activePalette.textPrimary)
                    }
                }
            }
        }

        // Hero high-contrast outdoor telemetry
        AxisCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    AxisMetricReadout(
                        label: "Distancia",
                        value: String(format: "%.2f", activeRunStore.distanceKm),
                        unit: "km",
                        formula: FormulaCatalog.minettiRunning,
                        isHero: true
                    )
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("Estado")
                            .font(AxisTypography.caption)
                            .foregroundStyle(activePalette.textSecondary)
                        Text(activeRunStore.isPausedByMotion ? "AUTO-PAUSA" : "ACTIVA")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(activeRunStore.isPausedByMotion ? activePalette.trafficYellow : activePalette.trafficGreen)
                    }
                }

                HStack(spacing: 16) {
                    AxisMetricReadout(
                        label: "Ritmo",
                        value: formattedPace(activeRunStore.currentPaceSecPerKm),
                        unit: "/km"
                    )
                    AxisMetricReadout(
                        label: "Cadencia",
                        value: activeRunStore.currentCadenceSpm.map { "\(Int($0.rounded()))" } ?? "—",
                        unit: "spm"
                    )
                    AxisMetricReadout(
                        label: "Desnivel +",
                        value: String(format: "%.0f", activeRunStore.elevationGainM),
                        unit: "m"
                    )
                }

                Text("Filtro GPS: precisión ≤ 8 m y |a| ≤ 6 m/s² (\(activeRunStore.acceptedPointsCount) pts). \(gpsSprintAudit.reason)")
                    .font(AxisTypography.caption)
                    .foregroundStyle(activePalette.textSecondary)
            }
        }

        // Surface, shoe & heel-lift orthotic tracking
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Superficie y Plantilla / Realce")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(activePalette.textPrimary)

                Picker("Superficie", selection: Bindable(activeRunStore).surface) {
                    Text("Asfalto").tag("Asfalto")
                    Text("Césped").tag("Césped")
                    Text("Tierra").tag("Tierra")
                    Text("Cinta").tag("Cinta")
                }
                .pickerStyle(.segmented)
                .disabled(activeRunStore.isTouchLocked)

                Toggle("Uso realce / plantilla en esta salida", isOn: Bindable(activeRunStore).heelLiftWorn)
                    .disabled(activeRunStore.isTouchLocked)

                Text(obliquityGuidance.clinicalNote)
                    .font(AxisTypography.caption)
                    .foregroundStyle(activePalette.textSecondary)
            }
        }

        // Touch lock & finish controls
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                if activeRunStore.isTouchLocked {
                    AxisPillBadge("Bloqueo táctil activo (mantené presionado para desbloquear)", systemImage: "lock.fill", tint: activePalette.trafficYellow)
                    Text("Desbloquear (mantener 1.5 s)")
                        .font(.headline)
                        .foregroundStyle(activePalette.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(activePalette.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(activePalette.hairline, lineWidth: 2)
                        )
                        .onLongPressGesture(minimumDuration: 1.0) {
                            activeRunStore.isTouchLocked = false
                        }
                } else {
                    HStack(spacing: 10) {
                        Button {
                            activeRunStore.isTouchLocked = true
                        } label: {
                            Label("Bloqueo táctil", systemImage: "lock.fill")
                                .font(.subheadline.weight(.bold))
                                .frame(maxWidth: .infinity, minHeight: 48)
                        }
                        .buttonStyle(.bordered)

                        AxisPrimaryButton("Finalizar Carrera", systemImage: "stop.fill") {
                            finishRun()
                        }
                    }
                }
            }
        }
    }

    private func finishedRunSummaryCard(_ summary: FinishedRunSummary) -> some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Resumen Post-Carrera")
                    .font(AxisTypography.sectionTitle)
                    .foregroundStyle(activePalette.textPrimary)

                HStack(spacing: 16) {
                    AxisMetricReadout(
                        label: "Distancia",
                        value: String(format: "%.2f", summary.distanceKm),
                        unit: "km"
                    )
                    AxisMetricReadout(
                        label: "Costo Minetti",
                        value: String(format: "%.0f", summary.minettiKcal),
                        unit: "kcal",
                        formula: FormulaCatalog.minettiRunning
                    )
                }

                Text("Recorte de privacidad 200 m aplicado en origen y destino (\(summary.trimmedPoints.count)/\(summary.rawFilteredCount) pts visibles).")
                    .font(AxisTypography.caption)
                    .foregroundStyle(activePalette.textSecondary)

                Canvas { context, size in
                    let rect = CGRect(origin: .zero, size: size).insetBy(dx: 12, dy: 12)
                    let pts = summary.trimmedPoints
                    guard pts.count >= 2 else {
                        return
                    }
                    let minLat = pts.map(\.lat).min() ?? 0
                    let maxLat = pts.map(\.lat).max() ?? 1
                    let minLon = pts.map(\.lon).min() ?? 0
                    let maxLon = pts.map(\.lon).max() ?? 1
                    let dLat = max(1e-6, maxLat - minLat)
                    let dLon = max(1e-6, maxLon - minLon)

                    var path = Path()
                    for (idx, pt) in pts.enumerated() {
                        let x = rect.minX + CGFloat((pt.lon - minLon) / dLon) * rect.width
                        let y = rect.maxY - CGFloat((pt.lat - minLat) / dLat) * rect.height
                        let p = CGPoint(x: x, y: y)
                        if idx == 0 {
                            path.move(to: p)
                        } else {
                            path.addLine(to: p)
                        }
                    }
                    context.stroke(path, with: .color(activePalette.accent), lineWidth: 3.0)
                }
                .frame(height: 150)
                .background(activePalette.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 10))

                AxisPrimaryButton("Cerrar Resumen", systemImage: "checkmark") {
                    activeRunStore.resetFinishedRun()
                    dismiss()
                }
            }
        }
    }

    private func finishRun() {
        let filtered = container.locationRunService.stopRun()
        container.motionPedometerService.stopActiveRunTelemetry()
        let kcal = container.motionPedometerService.computeMinettiRunningKcal(massKg: dailyStore.snapshot.massKg)
        let trimmed = container.locationRunService.exportPrivacyTrimmedRoute(trimMeters: 200.0)
        let distKm = activeRunStore.distanceKm

        Task {
            await container.notificationService.scheduleDelayed24hSpineCheckIn()
        }

        finishedSummary = FinishedRunSummary(
            distanceKm: distKm,
            minettiKcal: kcal,
            trimmedPoints: trimmed,
            rawFilteredCount: filtered.count
        )
        activeRunStore.isRunning = false
    }

    private func formattedPace(_ secPerKm: Double?) -> String {
        guard let secPerKm, secPerKm.isFinite, secPerKm > 0 else { return "--:--" }
        let total = Int(secPerKm.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
