import SwiftUI
import AxisCore

public enum TrainTemplateKind: String, CaseIterable, Identifiable, Sendable {
    case etapa1Dia1 = "Etapa 1 · Día 1"
    case etapa1Dia2 = "Etapa 1 · Día 2"
    case pplEmpuje = "PPL · Empuje"
    case pplTraccion = "PPL · Tracción"
    case pplPiernas = "PPL · Piernas"
    case explosivoAuditado = "Explosivo (Auditado)"

    public var id: String { rawValue }

    var exerciseIds: [ExerciseID] {
        switch self {
        case .etapa1Dia1:
            return ["pistol_squat", "elevaciones_piernas", "lumbar_cama", "remo_1_mano_libre", "press_militar_parado", "calambres"]
        case .etapa1Dia2:
            return ["oblicuos_laterales", "lagartijas_con_aplauso", "abs_con_disco", "zancadas_mancuernas", "curl_martillo_parado", "pantorrillas_con_peso"]
        case .pplEmpuje:
            return ["press_sentado_respaldo", "press_inclinado_suelo", "elevaciones_laterales", "triceps_tras_nuca_mancuerna", "flexiones_press_piso"]
        case .pplTraccion:
            return ["remo_pendlay", "remo_1_mano_apoyado_banco", "curl_biceps_barra", "curl_martillo_parado", "mcgill_curl_up"]
        case .pplPiernas:
            return ["sentadilla_libre_barra", "bulgarian_split_squat", "peso_muerto_rumano", "bird_dog_glute_bridge", "pantorrillas_con_peso"]
        case .explosivoAuditado:
            return ["arranque_colgado", "cargadas_colgado", "salto_largo", "drop_jump", "saltos_coordinativos", "sprint_vmax"]
        }
    }
}

/// 1-Tap Training Hub integrating the 4-week progressive return ramp, weekly PE blocks
/// (`Lun 11:00–12:20` & `Vie 08:00–09:20`), live `SpineEngine.auditExercise` substitutions,
/// 4-min guided spinal warmup, Outdoor Run launcher, and `240 fps` Athletics Lab.
public struct TrainHubView: View {
    @Environment(\.axisPalette) private var palette
    @Environment(\.axisLayout) private var layout
    @Environment(AppContainer.self) private var container
    @Environment(DailyStore.self) private var dailyStore
    @Environment(ActiveWorkoutStore.self) private var activeWorkoutStore
    @Environment(ActiveRunStore.self) private var activeRunStore
    @Environment(SettingsStore.self) private var settingsStore

    public enum TrainSegment: String, CaseIterable, Identifiable, Sendable {
        case strength = "Fuerza"
        case run = "Correr"
        public var id: String { rawValue }
    }

    @State private var selectedSegment: TrainSegment = .strength
    @State private var selectedTemplate: TrainTemplateKind = .etapa1Dia1
    @State private var activeSlotIds: [ExerciseID] = TrainTemplateKind.etapa1Dia1.exerciseIds
    @State private var showWarmupSheet: Bool = false
    @State private var showLumbarCheckIn: Bool = false
    @State private var showAthleticsLab: Bool = false
    @State private var selectedWeekRamp: Int = 1

    public init() {}

    private var ewmaStatus: UncoupledEWMAACWRResult {
        let dayCount = max(1, dailyStore.snapshot.fatigueWeeks * 7 + max(1, dailyStore.recentSleepNightsHours.count))
        let syntheticHistory = (0..<dayCount).map { _ in
            DailyStreamLoad(running: 120, strength: 180, spinal: 40)
        }
        return TrainingLoadEngine.computeUncoupledEWMA(history: syntheticHistory)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: layout.cardSpacing) {
                    Picker("Modo", selection: $selectedSegment) {
                        ForEach(TrainSegment.allCases) { seg in
                            Text(seg.rawValue).tag(seg)
                        }
                    }
                    .pickerStyle(.segmented)

                    if selectedSegment == .strength {
                        spineCheckInAndRampCard
                        routineAuditCard
                    } else {
                        weeklyPEAndRunLaunchCard
                    }
                }
                .padding(.horizontal, layout.horizontalPadding)
                .padding(.vertical, 10)
            }
            .background(palette.canvas)
            .navigationTitle("Train")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showWarmupSheet) {
                SpinalWarmupView {
                    let firstAllowed = firstSafeExerciseId()
                    activeWorkoutStore.startSession(exerciseId: firstAllowed)
                }
            }
            .sheet(isPresented: $showLumbarCheckIn) {
                LumbarQuickCheckInSheet()
            }
            .navigationDestination(isPresented: $showAthleticsLab) {
                AthleticsLabView()
            }
        }
    }

    private var spineCheckInAndRampCard: some View {
        let rampMultipliers = [1: "60%", 2: "75%", 3: "90%", 4: "100%"]
        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Rampa de Retorno (4 Semanas)")
                            .font(AxisTypography.cardTitle)
                            .foregroundStyle(palette.textPrimary)
                        Text(
                            ewmaStatus.isCalibratingBaseline
                            ? StringsESAR.calibratingBaselineBanner(day: ewmaStatus.calibrationDay)
                            : "EWMA 3 streams activa"
                        )
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.textSecondary)
                    }
                    Spacer()
                    AxisTrafficBadge(trafficLight: dailyStore.prescription.spineTrafficLight)
                }

                HStack(spacing: 6) {
                    ForEach(1...4, id: \.self) { week in
                        Button {
                            selectedWeekRamp = week
                        } label: {
                            VStack(spacing: 2) {
                                Text("Sem \(week)")
                                    .font(.caption2.weight(.bold))
                                Text(rampMultipliers[week] ?? "100%")
                                    .font(.caption2.monospacedDigit())
                            }
                            .foregroundStyle(selectedWeekRamp == week ? Color.white : palette.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(selectedWeekRamp == week ? palette.accent : palette.surfaceElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack(spacing: 8) {
                    Button {
                        showLumbarCheckIn = true
                    } label: {
                        Label("Check-in 2 taps", systemImage: "waveform.path.ecg")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        showWarmupSheet = true
                    } label: {
                        Label("Calentamiento 4 min", systemImage: "flame.fill")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
    }

    private var weeklyPEAndRunLaunchCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Agenda Semanal & Rodaje Outdoor")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                Text("Bloques Ed. Física contemplados: Lun 11:00–12:20 y Vie 08:00–09:20 · 3× Fuerza · 3× Rodaje suave (0–100% escala gradual).")
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)

                HStack(spacing: 8) {
                    AxisPillBadge("Lun 11:00–12:20 EF", systemImage: "calendar")
                    AxisPillBadge("Vie 08:00–09:20 EF", systemImage: "calendar")
                }

                AxisPrimaryButton(
                    activeRunStore.isRunning ? "Volver a Carrera Activa" : "Iniciar Rodaje Outdoor (GPS + Cadencia)",
                    systemImage: "figure.run"
                ) {
                    if !activeRunStore.isRunning {
                        let sessionId = UUID().uuidString
                        activeRunStore.sessionId = sessionId
                        activeRunStore.startedAtDate = Date()
                        activeRunStore.isRunning = true
                        container.locationRunService.startRun(sessionId: sessionId)
                        container.motionPedometerService.startActiveRunTelemetry(from: Date())
                    }
                    activeRunStore.isPresentingRunSheet = true
                }
            }
        }
    }

    private var athleticsLabEntryCard: some View {
        AxisCard {
            Button {
                showAthleticsLab = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "video.badge.waveform.fill")
                        .font(.title2)
                        .foregroundStyle(palette.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Athletics Lab · 240 fps & SNC")
                            .font(AxisTypography.cardTitle)
                            .foregroundStyle(palette.textPrimary)
                        Text("MyJump 2 (4.17 ms), Sargent, MySprint, Finger-Tap 10s, FFMI Kouri & Casey Butt")
                            .font(AxisTypography.caption)
                            .foregroundStyle(palette.textSecondary)
                            .multilineTextAlignment(.leading)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(palette.textSecondary)
                }
                .frame(minHeight: layout.minTapTarget)
            }
            .buttonStyle(.plain)
        }
    }

    private var routineAuditCard: some View {
        let profile = settingsStore.selectedEquipmentProfile
        let rx = dailyStore.prescription
        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Plantillas Auditadas (Etapa 1 / PPL 1005–1030)")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                Picker("Plantilla", selection: $selectedTemplate) {
                    ForEach(TrainTemplateKind.allCases) { kind in
                        Text(kind.rawValue).tag(kind)
                    }
                }
                .pickerStyle(.menu)
                .onChange(of: selectedTemplate) { _, newKind in
                    activeSlotIds = newKind.exerciseIds
                }

                ForEach(Array(activeSlotIds.enumerated()), id: \.offset) { idx, exId in
                    let def = ExerciseCatalog.lookup(exId)
                    let audit = SpineEngine.auditExercise(
                        exId,
                        phase: dailyStore.snapshot.phase,
                        clearance: dailyStore.snapshot.clearance,
                        trafficLight: rx.spineTrafficLight,
                        hasBearings: profile.hasBearings,
                        hasRack: profile.hasRack
                    )
                    exerciseAuditRow(index: idx, exerciseId: exId, definition: def, audit: audit)
                }

                AxisPrimaryButton(
                    activeWorkoutStore.isActive ? "Reanudar Sesión de Fuerza" : "Iniciar Sesión de Fuerza",
                    systemImage: "dumbbell.fill"
                ) {
                    activeWorkoutStore.startSession(exerciseId: firstSafeExerciseId())
                }
            }
        }
    }

    @ViewBuilder
    private func exerciseAuditRow(
        index: Int,
        exerciseId: ExerciseID,
        definition: ExerciseDefinition?,
        audit: ExerciseAuditResult
    ) -> some View {
        let name = definition?.displayName ?? exerciseId
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.textPrimary)
                    if let vectors = definition?.vectors {
                        Text("Vectores L1–S1 · Axial \(vectors.axial) · Ext \(vectors.extensionFacet) · Psoas \(vectors.psoasL2Traction) · Flex/Rot \(vectors.flexionTorsion)")
                            .font(.caption2)
                            .foregroundStyle(palette.textSecondary)
                    }
                }
                Spacer()
                auditBadge(audit)
            }

            switch audit {
            case .allowed:
                Button {
                    activeWorkoutStore.startSession(exerciseId: exerciseId)
                } label: {
                    Text("Entrenar 1-tap")
                        .font(.caption.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 40)
                }
                .buttonStyle(.bordered)

            case let .substitute(safeId, reason):
                let safeName = ExerciseCatalog.lookup(safeId)?.displayName ?? safeId
                Text(reason)
                    .font(.caption2)
                    .foregroundStyle(palette.trafficYellow)
                Button {
                    activeSlotIds[index] = safeId
                } label: {
                    Label("Usar alternativa segura: \(safeName)", systemImage: "arrow.triangle.swap")
                        .font(.caption.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.trafficYellow)
                .foregroundStyle(palette.trafficYellowInk)

            case let .blocked(reason):
                Text(reason)
                    .font(.caption2)
                    .foregroundStyle(palette.trafficRed)
            }
        }
        .padding(10)
        .background(palette.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func auditBadge(_ audit: ExerciseAuditResult) -> some View {
        switch audit {
        case .allowed:
            return AxisPillBadge("Seguro", systemImage: "checkmark.circle.fill", tint: palette.trafficGreen)
        case .substitute:
            return AxisPillBadge("Sustituir", systemImage: "exclamationmark.triangle.fill", tint: palette.trafficYellow)
        case .blocked:
            return AxisPillBadge("Bloqueado", systemImage: "lock.fill", tint: palette.trafficRed)
        }
    }

    private func firstSafeExerciseId() -> ExerciseID {
        let profile = settingsStore.selectedEquipmentProfile
        let rx = dailyStore.prescription
        for exId in activeSlotIds {
            let audit = SpineEngine.auditExercise(
                exId,
                phase: dailyStore.snapshot.phase,
                clearance: dailyStore.snapshot.clearance,
                trafficLight: rx.spineTrafficLight,
                hasBearings: profile.hasBearings,
                hasRack: profile.hasRack
            )
            if case .allowed = audit {
                return exId
            }
            if case let .substitute(safeId, _) = audit {
                return safeId
            }
        }
        return "split_squat"
    }
}
