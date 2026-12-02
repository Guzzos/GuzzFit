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
        case run = "Cardio"
        case exam = "Examen"
        public var id: String { rawValue }
    }

    @Binding public var selectedSegment: TrainSegment
    public let onOpenLabTab: () -> Void
    @State private var selectedDay: WeekdayKey = WeekdayKey.today()
    @State private var selectedCardioActivity: CardioActivityKind = .running
    @State private var selectedHistorySession: CardioSessionRecord?
    @State private var selectedTemplate: TrainTemplateKind = .etapa1Dia1
    @State private var activeSlotIds: [ExerciseID] = WeeklyDayPlan.defaultSchedule()[WeekdayKey.today().rawValue]?.exerciseIds ?? TrainTemplateKind.etapa1Dia1.exerciseIds
    @State private var showWarmupSheet: Bool = false
    @State private var showLumbarCheckIn: Bool = false
    @State private var showAthleticsLab: Bool = false
    @State private var selectedWeekRamp: Int = 1
    @State private var showRampDetails: Bool = false
    @State private var isEditingRoutine: Bool = false
    @State private var showAddExerciseSheet: Bool = false
    @State private var exerciseSearchText: String = ""

    public init(
        selectedSegment: Binding<TrainSegment> = .constant(.strength),
        onOpenLabTab: @escaping () -> Void = {}
    ) {
        self._selectedSegment = selectedSegment
        self.onOpenLabTab = onOpenLabTab
    }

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
                        weeklyScheduleCard
                        spineCheckInAndRampCard
                        routineAuditCard
                    } else if selectedSegment == .run {
                        weeklyScheduleCard
                        weeklyPEAndRunLaunchCard
                    } else {
                        PhysicalExamView(
                            onOpenAthleticsLab: { showAthleticsLab = true },
                            onOpenLabTab: onOpenLabTab
                        )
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
            .sheet(isPresented: $showAddExerciseSheet) {
                addExercisePickerSheet
            }
            .navigationDestination(isPresented: $showAthleticsLab) {
                AthleticsLabView()
            }
            .sheet(item: $selectedHistorySession) { record in
                NavigationStack {
                    CardioSummaryExportView(record: record) {
                        selectedHistorySession = nil
                    }
                }
            }
            .onAppear {
                selectedDay = dailyStore.selectedTrainDay
                syncDayRoutineToEditor(for: selectedDay)
                selectedWeekRamp = dailyStore.selectedWeekRamp
            }
            .onChange(of: activeSlotIds) { _, newIds in
                dailyStore.updateDayExercises(newIds, for: selectedDay)
            }
            .onChange(of: selectedWeekRamp) { _, newWeek in
                dailyStore.selectedWeekRamp = newWeek
                dailyStore.persistState()
            }
        }
    }

    private var weeklyScheduleCard: some View {
        let dayPlan = dailyStore.dayPlan(for: selectedDay)
        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Plan Semanal (Editable)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(palette.textSecondary)
                    Spacer()
                    Text("\(selectedDay.fullEs)\(selectedDay == WeekdayKey.today() ? " · Hoy" : "")")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(palette.accent)
                }

                HStack(spacing: 4) {
                    ForEach(WeekdayKey.allCases) { day in
                        let plan = dailyStore.dayPlan(for: day)
                        let isSelected = (day == selectedDay)
                        Button {
                            selectedDay = day
                            dailyStore.selectedTrainDay = day
                            syncDayRoutineToEditor(for: day)
                            if plan.dayType == .cardio || plan.dayType == .cycling {
                                selectedCardioActivity = plan.dayType == .cycling ? .cycling : .running
                                selectedSegment = .run
                            } else if plan.dayType == .strength && selectedSegment == .run {
                                selectedSegment = .strength
                            }
                        } label: {
                            VStack(spacing: 2) {
                                Text(day.shortEs)
                                    .font(.caption2.weight(.bold))
                                Text(plan.dayType.rawValue)
                                    .font(.system(size: 9, weight: .semibold))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(isSelected ? Color.white : palette.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: 38)
                            .background(isSelected ? palette.accent : palette.surfaceElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                    }
                }

                Picker("Tipo del día", selection: Binding(
                    get: { dayPlan.dayType },
                    set: { newType in
                        dailyStore.updateDayType(newType, for: selectedDay)
                        syncDayRoutineToEditor(for: selectedDay)
                        if newType == .cardio || newType == .cycling {
                            selectedCardioActivity = newType == .cycling ? .cycling : .running
                            selectedSegment = .run
                        } else if selectedSegment == .run {
                            selectedSegment = .strength
                        }
                    }
                )) {
                    ForEach(DayTrainingType.allCases) { tp in
                        Text(tp.rawValue).tag(tp)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
    }

    private func syncDayRoutineToEditor(for day: WeekdayKey) {
        let plan = dailyStore.dayPlan(for: day)
        if !plan.exerciseIds.isEmpty {
            activeSlotIds = plan.exerciseIds
        }
    }

    private var spineCheckInAndRampCard: some View {
        let rampMultipliers = [1: "60%", 2: "75%", 3: "90%", 4: "100%"]
        let deload = dailyStore.deloadAssessment
        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Seguridad L1–S1 · Sem \(selectedWeekRamp) (\(rampMultipliers[selectedWeekRamp] ?? "100%"))")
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

                if deload.shouldDeload || dailyStore.deloadModeActive {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(dailyStore.deloadModeActive ? "Modo Descarga Activo (−35% vol)" : deload.headline)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(dailyStore.deloadModeActive ? palette.accent : palette.trafficYellow)
                            Text(deload.detail)
                                .font(.caption2)
                                .foregroundStyle(palette.textSecondary)
                                .lineLimit(2)
                        }
                        Spacer()
                        Button(dailyStore.deloadModeActive ? "Salir" : "Activar") {
                            dailyStore.deloadModeActive.toggle()
                        }
                        .font(.caption2.weight(.bold))
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    .padding(8)
                    .background(palette.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                HStack(spacing: 8) {
                    Button {
                        showLumbarCheckIn = true
                    } label: {
                        Label("Check-in 2 taps", systemImage: "waveform.path.ecg")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 40)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        showWarmupSheet = true
                    } label: {
                        Label("Calentamiento 4m", systemImage: "flame.fill")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 40)
                    }
                    .buttonStyle(.borderedProminent)
                }

                Button {
                    withAnimation(.snappy) { showRampDetails.toggle() }
                } label: {
                    HStack {
                        Text(showRampDetails ? "Ocultar rampa de retorno" : "Ajustar rampa de retorno (4 semanas)")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(palette.textSecondary)
                        Spacer()
                        Image(systemName: showRampDetails ? "chevron.up" : "chevron.down")
                            .font(.caption2)
                            .foregroundStyle(palette.textSecondary)
                    }
                }
                .buttonStyle(.plain)

                if showRampDetails {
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
                                .frame(maxWidth: .infinity, minHeight: 38)
                                .background(selectedWeekRamp == week ? palette.accent : palette.surfaceElevated)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private var weeklyPEAndRunLaunchCard: some View {
        VStack(spacing: layout.cardSpacing) {
            AxisCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Cardio Exterior · GPS Offline")
                                .font(AxisTypography.cardTitle)
                                .foregroundStyle(palette.textPrimary)
                            Text("Filtro anti-deriva, desnivel barométrico, parciales por km y exportación.")
                                .font(AxisTypography.caption)
                                .foregroundStyle(palette.textSecondary)
                        }
                        Spacer()
                        AxisPillBadge(
                            container.locationRunService.gpsSignalQuality.rawValue,
                            systemImage: "location.fill",
                            tint: container.locationRunService.gpsSignalQuality == .denied ? palette.trafficRed : palette.trafficGreen
                        )
                    }

                    Picker("Modalidad", selection: $selectedCardioActivity) {
                        ForEach(CardioActivityKind.allCases) { kind in
                            Label(kind.displayName, systemImage: kind.sfSymbol).tag(kind)
                        }
                    }
                    .pickerStyle(.segmented)

                    HStack(spacing: 8) {
                        AxisPillBadge("Lun 11:00–12:20 EF", systemImage: "calendar")
                        AxisPillBadge("Vie 08:00–09:20 EF", systemImage: "calendar")
                    }

                    let redBlocked = !dailyStore.redMuscles3D.isEmpty
                    if redBlocked {
                        Text("Bloqueo 3D activo: \(dailyStore.redMuscles3D.map { "\($0.group.displayNameEs) (\(Int($0.hoursUntilNotRed.rounded()))h)" }.joined(separator: ", ")) en rojo (reposo sí o sí).")
                            .font(AxisTypography.caption)
                            .foregroundStyle(palette.trafficRed)
                    }

                    AxisPrimaryButton(
                        redBlocked
                        ? "Bloqueado (músculo en rojo)"
                        : (activeRunStore.isRunning
                           ? "Volver a Cardio Activo (\(activeRunStore.activityKind.displayName))"
                           : "Iniciar \(selectedCardioActivity.displayName) (GPS + Ruta)"),
                        systemImage: redBlocked ? "hand.raised.fill" : selectedCardioActivity.sfSymbol
                    ) {
                        if redBlocked { return }
                        if !activeRunStore.isRunning {
                            let sessionId = UUID().uuidString
                            activeRunStore.activityKind = selectedCardioActivity
                            activeRunStore.sessionId = sessionId
                            activeRunStore.startedAtDate = Date()
                            activeRunStore.isRunning = true
                            container.locationRunService.startRun(sessionId: sessionId, activity: selectedCardioActivity)
                            container.motionPedometerService.startActiveRunTelemetry(from: Date())
                        }
                        activeRunStore.isPresentingRunSheet = true
                    }
                    .disabled(!dailyStore.redMuscles3D.isEmpty && !activeRunStore.isRunning)
                    .opacity(!dailyStore.redMuscles3D.isEmpty && !activeRunStore.isRunning ? 0.45 : 1.0)
                }
            }

            if !dailyStore.cardioHistory.isEmpty {
                AxisCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Historial de Cardio")
                            .font(AxisTypography.cardTitle)
                            .foregroundStyle(palette.textPrimary)

                        ForEach(dailyStore.cardioHistory.prefix(10)) { rec in
                            Button {
                                selectedHistorySession = rec
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: rec.activity.sfSymbol)
                                        .font(.headline)
                                        .foregroundStyle(palette.accent)
                                        .frame(width: 34, height: 34)
                                        .background(palette.accent.opacity(0.14))
                                        .clipShape(RoundedRectangle(cornerRadius: 10))

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(rec.activity.displayName) · \(String(format: "%.2f", rec.distanceKm)) km")
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(palette.textPrimary)
                                        Text("\(rec.logicalDate) · \(Int(rec.movingSeconds / 60)) min · +\(Int(rec.elevationGainM))m · \(Int(rec.caloriesKcal)) kcal")
                                            .font(.caption2.monospacedDigit())
                                            .foregroundStyle(palette.textSecondary)
                                    }
                                    Spacer()
                                    Image(systemName: "square.and.arrow.up")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(palette.accent)
                                }
                                .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                        }
                    }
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
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("TU RUTINA · \(selectedDay.fullEs.uppercased())")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(palette.textSecondary)
                        Text(dailyStore.dayPlan(for: selectedDay).dayType.rawValue)
                            .font(AxisTypography.cardTitle)
                            .foregroundStyle(palette.textPrimary)
                    }
                    Spacer()
                    Button {
                        withAnimation(.snappy) {
                            isEditingRoutine.toggle()
                        }
                    } label: {
                        Text(isEditingRoutine ? "Listo" : "Editar")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(isEditingRoutine ? palette.trafficGreen : palette.accent)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(palette.surfaceElevated)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }

                if isEditingRoutine {
                    Picker("Plantilla", selection: $selectedTemplate) {
                        ForEach(TrainTemplateKind.allCases) { kind in
                            Text(kind.rawValue).tag(kind)
                        }
                    }
                    .pickerStyle(.menu)
                    .onChange(of: selectedTemplate) { _, newKind in
                        activeSlotIds = newKind.exerciseIds
                    }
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

                if isEditingRoutine {
                    Button {
                        showAddExerciseSheet = true
                    } label: {
                        Label("Agregar ejercicio", systemImage: "plus.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                }

                let redMuscles = dailyStore.redMuscles3D
                let blockedByRed3D = !redMuscles.isEmpty || dailyStore.dayPlan(for: selectedDay).dayType == .rest
                if !redMuscles.isEmpty {
                    Text("Bloqueo 3D activo: \(redMuscles.map { "\($0.group.displayNameEs) (\(Int($0.hoursUntilNotRed.rounded()))h)" }.joined(separator: ", ")) en rojo (reposo sí o sí). El sistema bloquea entrenar hasta recuperarte.")
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.trafficRed)
                }

                AxisPrimaryButton(
                    !redMuscles.isEmpty
                    ? "Bloqueado por músculo en rojo"
                    : (activeWorkoutStore.isActive ? "Reanudar entrenamiento" : "Iniciar entrenamiento"),
                    systemImage: !redMuscles.isEmpty ? "hand.raised.fill" : "play.fill"
                ) {
                    if blockedByRed3D { return }
                    activeWorkoutStore.startSession(exerciseId: firstSafeExerciseId(), weekday: selectedDay)
                }
                .disabled(blockedByRed3D)
                .opacity(blockedByRed3D ? 0.45 : 1.0)
            }
        }
    }

    private var addExercisePickerSheet: some View {
        let profile = settingsStore.selectedEquipmentProfile
        let rx = dailyStore.prescription
        let filtered = ExerciseCatalog.allExercises.filter { ex in
            !ex.isSprint && (exerciseSearchText.isEmpty || ex.displayName.localizedCaseInsensitiveContains(exerciseSearchText))
        }
        return NavigationStack {
            List {
                ForEach(filtered) { ex in
                    let audit = SpineEngine.auditExercise(
                        ex.id,
                        phase: dailyStore.snapshot.phase,
                        clearance: dailyStore.snapshot.clearance,
                        trafficLight: rx.spineTrafficLight,
                        hasBearings: profile.hasBearings,
                        hasRack: profile.hasRack
                    )
                    Button {
                        if case let .substitute(safeId, _) = audit {
                            activeSlotIds.append(safeId)
                        } else if case .allowed = audit {
                            activeSlotIds.append(ex.id)
                        }
                        showAddExerciseSheet = false
                    } label: {
                        HStack {
                            Text(ex.displayName)
                                .foregroundStyle(palette.textPrimary)
                            Spacer()
                            auditBadge(audit)
                        }
                    }
                }
            }
            .searchable(text: $exerciseSearchText, prompt: "Buscar ejercicio")
            .navigationTitle("Agregar ejercicio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { showAddExerciseSheet = false }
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
        let fatigueCheck: (blocked: Bool, muscleName: String?, hoursUntilNotRed: Double) = definition.map {
            MuscleFatigueEngine.isExerciseBlockedByFatigue(exercise: $0, states: dailyStore.muscleFatigueMap)
        } ?? (false, nil, 0.0)
        let freshSub: ExerciseDefinition? = (fatigueCheck.blocked ? definition : nil).flatMap {
            MuscleFatigueEngine.suggestedFreshSubstitute(
                for: $0,
                states: dailyStore.muscleFatigueMap,
                spinePhase: dailyStore.snapshot.phase,
                clearance: dailyStore.snapshot.clearance
            )
        }
        let suggestion: ProgressionSuggestion? = definition.map {
            dailyStore.progressionSuggestion(for: $0, equipmentProfile: settingsStore.selectedEquipmentProfile)
        }
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.textPrimary)
                    if let sug = suggestion, sug.previousWeightKg != nil {
                        Text(sug.headline)
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(palette.accent)
                    } else {
                        Text(dailyStore.deloadModeActive ? "2 series · descarga (RIR 3)" : "3 series · 8–12 reps")
                            .font(.caption2)
                            .foregroundStyle(palette.textSecondary)
                    }
                }
                if let def = definition,
                   let bonus = (def.primaryMuscles + def.synergistMuscles)
                       .compactMap({ dailyStore.derivedState.trainingEmphasisSets[$0] })
                       .max(),
                   bonus > 0 {
                    Text("+\(bonus) obj.")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(palette.accent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(palette.accent.opacity(0.14))
                        .clipShape(Capsule())
                }
                Spacer()
                if isEditingRoutine {
                    HStack(spacing: 6) {
                        if index > 0 {
                            Button {
                                activeSlotIds.swapAt(index, index - 1)
                            } label: {
                                Image(systemName: "arrow.up")
                                    .font(.caption.weight(.bold))
                                    .frame(width: 28, height: 28)
                                    .background(palette.surfaceElevated)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                        }
                        if activeSlotIds.count > 1 {
                            Button {
                                activeSlotIds.remove(at: index)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(palette.trafficRed)
                                    .frame(width: 28, height: 28)
                                    .background(palette.surfaceElevated)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } else if fatigueCheck.blocked {
                    AxisPillBadge("Reposo sí o sí", systemImage: "flame.fill", tint: palette.trafficRed)
                } else {
                    auditBadge(audit)
                }
            }

            if fatigueCheck.blocked && !isEditingRoutine {
                Text("\(fatigueCheck.muscleName ?? "Músculo") en rojo (reposo sí o sí · ~\(Int(max(1, fatigueCheck.hoursUntilNotRed.rounded()))) h). Bloqueado hasta bajar a naranja.")
                    .font(.caption2)
                    .foregroundStyle(palette.trafficRed)
                if let sub = freshSub {
                    Button {
                        activeSlotIds[index] = sub.id
                    } label: {
                        Label("Reemplazo fresco: \(sub.displayName)", systemImage: "arrow.triangle.swap")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 40)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(palette.accent)
                }
            } else {
                switch audit {
                case .allowed:
                    if !isEditingRoutine {
                        Button {
                            activeWorkoutStore.startSession(exerciseId: exerciseId)
                        } label: {
                            Text("Empezar")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity, minHeight: 38)
                        }
                        .buttonStyle(.bordered)
                    }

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
                if let def = ExerciseCatalog.lookup(exId),
                   MuscleFatigueEngine.isExerciseBlockedByFatigue(exercise: def, states: dailyStore.muscleFatigueMap).blocked {
                    if let sub = MuscleFatigueEngine.suggestedFreshSubstitute(
                        for: def,
                        states: dailyStore.muscleFatigueMap,
                        spinePhase: dailyStore.snapshot.phase,
                        clearance: dailyStore.snapshot.clearance
                    ) {
                        return sub.id
                    }
                    continue
                }
                return exId
            }
            if case let .substitute(safeId, _) = audit {
                return safeId
            }
        }
        return "split_squat"
    }
}
