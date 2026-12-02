import SwiftUI
import AxisCore

public enum StrengthSetMode: String, CaseIterable, Identifiable, Sendable {
    case normal = "Normal (Reps + RIR)"
    case warmup = "Calentamiento"
    case dropset = "Dropset"
    case restPause = "Rest-Pause"
    case failure = "Al fallo (RIR 0)"
    case circuit = "Circuito (3 vueltas)"
    case isometric = "Isométrico (s)"
    case plyometric = "Pliometría (cm)"

    public var id: String { rawValue }
}

/// 1-Tap Strength Session logger with immediate SQLite writes (`UserDatabase.logWorkoutSet`),
/// `Simétrico I=D` vs `Asimétrico` L/R tracking, warm-up `isWorkingSet = false` support,
/// monotonic `restTimerEndsAtEpochMs` countdown, `FormulaModal`, and `PlateLoaderSheet`.
public struct StrengthSessionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.axisPalette) private var palette
    @Environment(\.axisLayout) private var layout
    @Environment(AppContainer.self) private var container
    @Environment(DailyStore.self) private var dailyStore
    @Environment(ActiveWorkoutStore.self) private var activeWorkoutStore
    @Environment(SettingsStore.self) private var settingsStore

    @State private var selectedExerciseId: ExerciseID = "split_squat"
    @State private var setMode: StrengthSetMode = .normal
    @State private var weightKg: Double = 12.0
    @State private var repsOrSeconds: Int = 8
    @State private var rir: Int = 2
    @State private var restSeconds: Int = 90
    @State private var lumbarPainScore: Int = 0
    @State private var showPlateLoader: Bool = false
    @State private var showSwapSheet: Bool = false
    @State private var showFinishAlert: Bool = false
    @State private var showProgressionDetail: Bool = false
    @State private var latestPRHits: [PersonalRecordHit] = []

    public init() {}

    private var currentDefinition: ExerciseDefinition? {
        ExerciseCatalog.lookup(selectedExerciseId)
    }

    private var currentSuggestion: ProgressionSuggestion? {
        guard let def = currentDefinition else { return nil }
        return dailyStore.progressionSuggestion(for: def, equipmentProfile: settingsStore.selectedEquipmentProfile)
    }

    private var liveRIRAdjustedE1RM: Double? {
        StrengthEngine.estimate1RMRIRAdjusted(
            weightKg: effectiveLoadKg,
            reps: repsOrSeconds,
            rir: rir
        )
    }

    private var currentAudit: ExerciseAuditResult {
        let profile = settingsStore.selectedEquipmentProfile
        return SpineEngine.auditExercise(
            selectedExerciseId,
            phase: dailyStore.snapshot.phase,
            clearance: dailyStore.snapshot.clearance,
            trafficLight: dailyStore.prescription.spineTrafficLight,
            hasBearings: profile.hasBearings,
            hasRack: profile.hasRack
        )
    }

    private var effectiveLoadKg: Double {
        let fraction = currentDefinition?.bodyweightFraction ?? 0.0
        if fraction > 0 {
            return StrengthEngine.effectiveBodyweightLoad(
                bodyweightKg: dailyStore.snapshot.massKg,
                fraction: fraction,
                addedLoadKg: weightKg
            )
        }
        return weightKg
    }

    private var liveE1RM: OneRMEstimate {
        StrengthEngine.estimate1RM(
            weightKg: effectiveLoadKg,
            reps: repsOrSeconds,
            rir: rir
        )
    }

    private var phaseRpeCap: Double {
        SpineEngine.rpeCap(for: selectedExerciseId, phase: dailyStore.snapshot.phase)
    }

    private var impliedRPE: Double {
        10.0 - Double(rir)
    }

    private var availableExercises: [ExerciseDefinition] {
        ExerciseCatalog.allExercises.filter { !$0.isSprint }
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: layout.cardSpacing) {
                    monotonicRestBanner
                    exerciseAndModeCard
                    setInputAndSymmetryCard
                    e1RMAndSetsHistoryCard
                }
                .padding(.horizontal, layout.horizontalPadding)
                .padding(.vertical, 10)
            }
            .background(palette.canvas)
            .navigationTitle("Sesión de Fuerza")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Minimizar") {
                        activeWorkoutStore.isPresentingSessionSheet = false
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Finalizar") {
                        showFinishAlert = true
                    }
                    .fontWeight(.bold)
                }
            }
            .interactiveDismissDisabled(activeWorkoutStore.isActive)
            .sheet(isPresented: $showPlateLoader) {
                PlateLoaderSheet(
                    selectedMode: currentDefinition?.preferredLoadMode ?? .barbell,
                    currentLoadKg: $weightKg,
                    estimated1RMKg: liveRIRAdjustedE1RM ?? liveE1RM.epleyKg ?? max(weightKg * 1.2, 20.0)
                )
            }
            .sheet(isPresented: $showSwapSheet) {
                swapExerciseSheet
            }
            .alert("Finalizar sesión", isPresented: $showFinishAlert) {
                Button("Seguir entrenando", role: .cancel) {}
                Button("Finalizar y guardar", role: .destructive) {
                    Task {
                        await container.notificationService.scheduleDelayed24hSpineCheckIn()
                    }
                    activeWorkoutStore.finishSession(dailyStore: dailyStore)
                    dismiss()
                }
            } message: {
                Text("Todas las series ya están guardadas en SQLite. Se programará el check-in lumbar diferido 24 h.")
            }
            .onAppear {
                if let current = activeWorkoutStore.currentExerciseId {
                    selectedExerciseId = current
                }
                applySmartDefaultsForSelectedExercise()
            }
        }
    }

    private var monotonicRestBanner: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { context in
            let endsAt = activeWorkoutStore.restTimerEndsAtEpochMs
            let nowMs = Int64(context.date.timeIntervalSince1970 * 1000.0)
            let remaining = endsAt.map { max(0, Int(($0 - nowMs) / 1000)) } ?? 0

            AxisCard {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(endsAt != nil ? "Descanso Monotónico (endsAt)" : "Timer de Descanso")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(palette.textSecondary)
                        Text(remaining > 0 ? String(format: "%02d:%02d", remaining / 60, remaining % 60) : "Listo")
                            .font(AxisTypography.primaryMetric(outdoor: palette.isOutdoorHighContrast))
                            .monospacedDigit()
                            .foregroundStyle(remaining > 0 ? palette.accent : palette.trafficGreen)
                    }
                    Spacer()
                    Button("+30s") {
                        let base = max(30, remaining + 30)
                        activeWorkoutStore.startRestTimer(seconds: base, label: currentDefinition?.displayName ?? "Serie")
                        scheduleRestNotification(afterSeconds: TimeInterval(base))
                    }
                    .buttonStyle(.bordered)
                    .frame(minHeight: 44)

                    if endsAt != nil {
                        Button("Saltar") {
                            activeWorkoutStore.clearRestTimer()
                        }
                        .buttonStyle(.bordered)
                        .frame(minHeight: 44)
                    }
                }

                HStack(spacing: 6) {
                    ForEach([60, 90, 120, 150], id: \.self) { sec in
                        Button {
                            restSeconds = sec
                        } label: {
                            Text("\(sec)s")
                                .font(.caption2.weight(.bold).monospacedDigit())
                                .foregroundStyle(restSeconds == sec ? Color.white : palette.textSecondary)
                                .frame(maxWidth: .infinity, minHeight: 28)
                                .background(restSeconds == sec ? palette.accent : palette.surfaceElevated)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var exerciseAndModeCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Picker("Ejercicio", selection: $selectedExerciseId) {
                        ForEach(availableExercises) { ex in
                            Text(ex.displayName).tag(ex.id)
                        }
                    }
                    .pickerStyle(.menu)
                    .onChange(of: selectedExerciseId) { _, newId in
                        activeWorkoutStore.currentExerciseId = newId
                        latestPRHits = []
                        applySmartDefaultsForSelectedExercise()
                    }
                    Spacer()
                    Button {
                        showSwapSheet = true
                    } label: {
                        Image(systemName: "arrow.triangle.swap")
                            .font(.caption.weight(.bold))
                            .frame(minWidth: 36, minHeight: 36)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("Sustituir ejercicio")

                    Button {
                        showPlateLoader = true
                    } label: {
                        Label("Discos", systemImage: "scalemass.fill")
                            .font(.caption.weight(.bold))
                            .frame(minHeight: 36)
                    }
                    .buttonStyle(.bordered)
                }

                if let suggestion = currentSuggestion {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(suggestion.headline)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(palette.accent)
                                if let pw = suggestion.previousWeightKg, let pr = suggestion.previousReps, let prir = suggestion.previousRIR {
                                    Text(String(format: "Anterior: %.1f kg × %d (RIR %d)", pw, pr, prir))
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(palette.textSecondary)
                                }
                            }
                            Spacer()
                            Button("Aplicar") {
                                weightKg = suggestion.suggestedWeightKg
                                repsOrSeconds = suggestion.suggestedReps
                                rir = suggestion.targetRIR
                            }
                            .font(.caption2.weight(.bold))
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        if showProgressionDetail {
                            Text(suggestion.detail)
                                .font(.caption2)
                                .foregroundStyle(palette.textSecondary)
                        }
                    }
                    .padding(8)
                    .background(palette.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .onTapGesture {
                        withAnimation(.snappy) { showProgressionDetail.toggle() }
                    }
                }

                Picker("Modo de serie", selection: $setMode) {
                    ForEach(StrengthSetMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.menu)
                .onChange(of: setMode) { _, newMode in
                    if newMode == .failure {
                        rir = 0
                    }
                }

                if setMode == .plyometric && !dailyStore.prescription.plyometricsAllowed {
                    Text("Pliometría bloqueada en Fase \(dailyStore.snapshot.phase.rawValue) sin alta clínica (plyometricsCleared = false).")
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.trafficRed)
                }

                if case let .substitute(safeId, reason) = currentAudit {
                    let safeName = ExerciseCatalog.lookup(safeId)?.displayName ?? safeId
                    VStack(alignment: .leading, spacing: 6) {
                        Text(reason)
                            .font(AxisTypography.caption)
                            .foregroundStyle(palette.trafficYellow)
                        Button("Cambiar a \(safeName)") {
                            selectedExerciseId = safeId
                            activeWorkoutStore.currentExerciseId = safeId
                            snapWeightToEquipment()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(palette.trafficYellow)
                        .foregroundStyle(palette.trafficYellowInk)
                    }
                } else if case let .blocked(reason) = currentAudit {
                    Text(reason)
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.trafficRed)
                }

                if impliedRPE > phaseRpeCap {
                    Text(String(format: "Alerta RPE Fase %d: RIR %d equivale a RPE %.1f > tope %.1f.", dailyStore.snapshot.phase.rawValue, rir, impliedRPE, phaseRpeCap))
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.trafficYellow)
                }
            }
        }
    }

    private var setInputAndSymmetryCard: some View {
        let isUnilateral = currentDefinition?.isUnilateral ?? false
        let blockedOrInvalidPlyo = (setMode == .plyometric && !dailyStore.prescription.plyometricsAllowed)
            || {
                if case .blocked = currentAudit { return true }
                return false
            }()

        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Button {
                        activeWorkoutStore.isSymmetricLR.toggle()
                    } label: {
                        AxisPillBadge(
                            activeWorkoutStore.isSymmetricLR ? "Simétrico I=D" : "Asimétrico L/R",
                            systemImage: "arrow.left.arrow.right",
                            tint: activeWorkoutStore.isSymmetricLR ? palette.trafficGreen : palette.trafficYellow
                        )
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    if !activeWorkoutStore.isSymmetricLR {
                        let sideText = activeWorkoutStore.nextRecommendedSide == .left ? "Empezá por IZQ" : "Ahora DER"
                        AxisPillBadge(sideText, systemImage: "figure.walk", tint: palette.accent)
                    } else if isUnilateral {
                        Text("1 tap guarda IZQ + DER")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(palette.textSecondary)
                    }
                }

                Stepper(value: $weightKg, in: 0...250, step: 2.5) {
                    HStack {
                        Text("Carga externa")
                            .foregroundStyle(palette.textPrimary)
                        Spacer()
                        Text(String(format: "%.1f kg", weightKg))
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(palette.accent)
                    }
                }

                Stepper(value: $repsOrSeconds, in: 1...60) {
                    HStack {
                        Text(setMode == .isometric ? "Duración (s)" : (setMode == .plyometric ? "Altura / Salto (cm)" : "Repeticiones"))
                            .foregroundStyle(palette.textPrimary)
                        Spacer()
                        Text("\(repsOrSeconds)")
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(palette.textPrimary)
                    }
                }

                Stepper(value: $rir, in: 0...6) {
                    HStack {
                        Text("RIR (Reps en Reserva)")
                            .foregroundStyle(palette.textPrimary)
                        Spacer()
                        Text("RIR \(rir)")
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(rir <= 3 ? palette.trafficGreen : palette.textSecondary)
                    }
                }

                Stepper(value: $lumbarPainScore, in: 0...10) {
                    HStack {
                        Text("Dolor lumbar en serie")
                            .foregroundStyle(palette.textPrimary)
                        Spacer()
                        Text("\(lumbarPainScore)/10")
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(lumbarPainScore >= 2 ? palette.trafficYellow : palette.trafficGreen)
                    }
                }

                if setMode == .warmup {
                    AxisPillBadge("Serie de calentamiento (no suma fatiga ni PR)", systemImage: "flame", tint: palette.textSecondary)
                }

                if !latestPRHits.isEmpty {
                    HStack(spacing: 6) {
                        Image(systemName: "trophy.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.yellow)
                        Text(latestPRHits.map(\.label).joined(separator: " · "))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(2)
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.yellow.opacity(0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                AxisPrimaryButton(
                    blockedOrInvalidPlyo ? "Bloqueado por Semáforo / Fase" : "✓ Loguear serie",
                    systemImage: "checkmark.circle.fill"
                ) {
                    logCurrentSet()
                }
                .disabled(blockedOrInvalidPlyo)
            }
        }
    }

    private var e1RMAndSetsHistoryCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    AxisMetricReadout(
                        label: "e1RM (RIR-ajust.)",
                        value: (liveRIRAdjustedE1RM ?? liveE1RM.epleyKg).map { String(format: "%.1f", $0) } ?? "—",
                        unit: (liveRIRAdjustedE1RM ?? liveE1RM.epleyKg) != nil ? "kg" : nil,
                        formula: FormulaCatalog.e1RM
                    )
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Carga efectiva")
                            .font(AxisTypography.caption)
                            .foregroundStyle(palette.textSecondary)
                        Text(String(format: "%.1f kg", effectiveLoadKg))
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(palette.textPrimary)
                    }
                }

                Text(liveE1RM.classification)
                    .font(AxisTypography.caption)
                    .foregroundStyle(liveE1RM.isValid ? palette.trafficGreen : palette.trafficYellow)

                if !dailyStore.todayWorkouts.isEmpty {
                    Divider().background(palette.hairline)
                    Text("Series guardadas hoy (\(dailyStore.todayWorkouts.count))")
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.textSecondary)
                    ForEach(dailyStore.todayWorkouts.suffix(5).reversed()) { log in
                        HStack {
                            Text(log.exerciseName)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(palette.textPrimary)
                            Spacer()
                            Text("\(sideBadge(log.side)) · \(String(format: "%.1f", log.weightKg)) kg × \(log.reps) (RIR \(log.rir))\(log.isWorkingSet ? "" : " [Cal]")")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(palette.textSecondary)
                        }
                    }
                }
            }
        }
    }

    private func sideBadge(_ side: BodySide) -> String {
        switch side {
        case .left: return "IZQ"
        case .right: return "DER"
        case .bilateral: return "BIL"
        }
    }

    private func applySmartDefaultsForSelectedExercise() {
        restSeconds = ProgressionEngine.recommendedRestSeconds(for: currentDefinition)
        if let suggestion = currentSuggestion, suggestion.previousWeightKg != nil {
            weightKg = suggestion.suggestedWeightKg
            repsOrSeconds = suggestion.suggestedReps
            rir = suggestion.targetRIR
        } else {
            snapWeightToEquipment()
        }
    }

    private var swapExerciseSheet: some View {
        let alts: [ExerciseDefinition] = currentDefinition.map {
            ProgressionEngine.suggestEquipmentAlternatives(
                for: $0,
                muscleStates: dailyStore.muscleFatigueMap,
                spinePhase: dailyStore.snapshot.phase,
                clearance: dailyStore.snapshot.clearance,
                trafficLight: dailyStore.prescription.spineTrafficLight,
                equipmentProfile: settingsStore.selectedEquipmentProfile,
                limit: 6
            )
        } ?? []

        return NavigationStack {
            List {
                if alts.isEmpty {
                    Text("No encontramos alternativas equivalentes libres de fatiga para este ejercicio.")
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.textSecondary)
                } else {
                    Section("Mismo grupo muscular · Seguros L1–S1") {
                        ForEach(alts) { alt in
                            Button {
                                selectedExerciseId = alt.id
                                activeWorkoutStore.currentExerciseId = alt.id
                                showSwapSheet = false
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(alt.displayName)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(palette.textPrimary)
                                    Text(alt.primaryMuscles.compactMap { MuscleFatigueEngine.mapCatalogMuscleKey($0)?.displayNameEs }.joined(separator: " · "))
                                        .font(.caption2)
                                        .foregroundStyle(palette.textSecondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Máquina ocupada · Cambiar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { showSwapSheet = false }
                }
            }
        }
    }

    private func snapWeightToEquipment() {
        let mode = currentDefinition?.preferredLoadMode ?? .barbell
        let reachable = PlateLoader.reachableLoads(mode: mode, profile: settingsStore.selectedEquipmentProfile)
        if let first = reachable.first, !reachable.contains(weightKg) {
            weightKg = PlateLoader.nearestReachable(
                targetKg: weightKg > 0 ? weightKg : first,
                mode: mode,
                profile: settingsStore.selectedEquipmentProfile
            )
        }
    }

    private func logCurrentSet() {
        let def = currentDefinition
        let name = def?.displayName ?? selectedExerciseId
        let isWorking = (setMode != .warmup)
        let effectiveRir = (setMode == .failure) ? 0 : rir
        let noteText: String? = (setMode == .normal || setMode == .warmup) ? nil : setMode.rawValue

        // Evaluate PRs against prior history before committing
        let candidateForPR = WorkoutSetLog(
            sessionId: activeWorkoutStore.sessionId ?? "preview",
            logicalDate: dailyStore.logicalDate,
            exerciseId: selectedExerciseId,
            exerciseName: name,
            weightKg: weightKg,
            reps: repsOrSeconds,
            rir: effectiveRir,
            isWorkingSet: isWorking
        )
        latestPRHits = ProgressionEngine.detectPRs(
            candidateSet: candidateForPR,
            priorSets: dailyStore.allWorkoutHistorySets
        )

        if (def?.isUnilateral ?? false) && activeWorkoutStore.isSymmetricLR {
            activeWorkoutStore.logSymmetricUnilateralPair(
                exerciseId: selectedExerciseId,
                exerciseName: name,
                weightKg: weightKg,
                reps: repsOrSeconds,
                rir: effectiveRir,
                isWorkingSet: isWorking,
                rpe: 10.0 - Double(effectiveRir),
                lumbarPainScore: lumbarPainScore,
                notes: noteText,
                restSeconds: restSeconds,
                dailyStore: dailyStore
            )
        } else {
            activeWorkoutStore.logSet(
                exerciseId: selectedExerciseId,
                exerciseName: name,
                weightKg: weightKg,
                reps: repsOrSeconds,
                rir: effectiveRir,
                side: .bilateral,
                isWorkingSet: isWorking,
                rpe: 10.0 - Double(effectiveRir),
                lumbarPainScore: lumbarPainScore,
                notes: noteText,
                restSeconds: restSeconds,
                dailyStore: dailyStore
            )
        }

        if lumbarPainScore >= 2 {
            dailyStore.recordPainCheckIn(
                pain: lumbarPainScore,
                context: .movementPain,
                zone: dailyStore.snapshot.lumbarZone,
                redFlags: dailyStore.snapshot.latestRedFlags
            )
        }

        scheduleRestNotification(afterSeconds: TimeInterval(restSeconds))
    }

    private func scheduleRestNotification(afterSeconds: TimeInterval) {
        Task {
            await container.notificationService.scheduleRestTimerNotification(
                identifier: NotificationService.Identifier.restTimer,
                title: "Descanso completado",
                body: "Listo para la siguiente serie.",
                afterSeconds: afterSeconds
            )
        }
    }
}

/// Interactive Plate Loader & `+10 kg` (`1.15x`) progression safety gate sheet.
public struct PlateLoaderSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.axisPalette) private var palette
    @Environment(DailyStore.self) private var dailyStore
    @Environment(SettingsStore.self) private var settingsStore

    @State private var loadMode: LoadMode
    @Binding public var currentLoadKg: Double
    public let estimated1RMKg: Double

    @State private var candidateNextKg: Double = 27.5

    public init(
        selectedMode: LoadMode = .barbell,
        currentLoadKg: Binding<Double>,
        estimated1RMKg: Double
    ) {
        self._loadMode = State(initialValue: selectedMode)
        self._currentLoadKg = currentLoadKg
        self.estimated1RMKg = estimated1RMKg
    }

    private var profile: EquipmentProfile {
        settingsStore.selectedEquipmentProfile
    }

    private var reachable: [Double] {
        PlateLoader.reachableLoads(mode: loadMode, profile: profile)
    }

    private var advanceDecision: LoadAdvanceDecision {
        PlateLoader.canAdvanceBarbellLoad(
            from: currentLoadKg,
            to: candidateNextKg,
            e1RM: estimated1RMKg,
            lumbarCompensating: dailyStore.prescription.spineTrafficLight != .green || dailyStore.snapshot.latestPainScore > 1
        )
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    AxisCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Entorno Activo (1 tap)")
                                .font(AxisTypography.cardTitle)
                                .foregroundStyle(palette.textPrimary)

                            HStack(spacing: 8) {
                                ForEach(["casa", "gimnasio", "parque"], id: \.self) { id in
                                    let p = settingsStore.profile(forId: id)
                                    Button {
                                        settingsStore.selectedEquipmentProfile = p
                                        dailyStore.snapshot.equipmentProfile = p
                                        dailyStore.refreshPrescription()
                                    } label: {
                                        Text(p.name)
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(profile.id == id ? Color.white : palette.textPrimary)
                                            .frame(maxWidth: .infinity, minHeight: 44)
                                            .background(profile.id == id ? palette.accent : palette.surfaceElevated)
                                            .clipShape(RoundedRectangle(cornerRadius: 10))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            Picker("Implemento", selection: $loadMode) {
                                Text("Barra (\(String(format: "%.1f", profile.barbellKg)) kg)").tag(LoadMode.barbell)
                                Text("2 Mancuernas").tag(LoadMode.twoDumbbells)
                                Text("1 Mancuerna").tag(LoadMode.oneDumbbell)
                                Text("Disco Suelto").tag(LoadMode.loosePlate)
                            }
                            .pickerStyle(.menu)
                        }
                    }

                    AxisCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Cargas Exactas Alcanzables (\(profile.name))")
                                .font(AxisTypography.cardTitle)
                                .foregroundStyle(palette.textPrimary)

                            VisualPlateLoaderBar(
                                loadKg: currentLoadKg,
                                mode: loadMode,
                                profile: profile
                            )

                            if reachable.isEmpty {
                                Text("Sin cargas alcanzables en este modo para \(profile.name).")
                                    .font(AxisTypography.caption)
                                    .foregroundStyle(palette.textSecondary)
                            } else {
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 74), spacing: 8)], spacing: 8) {
                                    ForEach(reachable, id: \.self) { load in
                                        Button {
                                            currentLoadKg = load
                                            candidateNextKg = nextHigherLoad(after: load)
                                        } label: {
                                            Text(String(format: "%.1f kg", load))
                                                .font(.caption.weight(.bold).monospacedDigit())
                                                .foregroundStyle(abs(currentLoadKg - load) < 0.01 ? Color.white : palette.textPrimary)
                                                .frame(maxWidth: .infinity, minHeight: 44)
                                                .background(abs(currentLoadKg - load) < 0.01 ? palette.accent : palette.surfaceElevated)
                                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }

                    AxisCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Compuerta de Salto +10 kg (1.15× e1RM)")
                                .font(AxisTypography.cardTitle)
                                .foregroundStyle(palette.textPrimary)

                            Text(String(format: "Actual: %.1f kg → Objetivo: %.1f kg · e1RM: %.1f kg (requiere %.1f kg)", currentLoadKg, candidateNextKg, estimated1RMKg, advanceDecision.requiredE1RMKg))
                                .font(AxisTypography.caption.monospacedDigit())
                                .foregroundStyle(palette.textSecondary)

                            Text(advanceDecision.reason)
                                .font(AxisTypography.body)
                                .foregroundStyle(advanceDecision.allowed ? palette.trafficGreen : palette.trafficYellow)

                            if !advanceDecision.recommendedMicroplatesKg.isEmpty {
                                Text("Microdiscos sugeridos: \(advanceDecision.recommendedMicroplatesKg.map { String(format: "%.2f kg", $0) }.joined(separator: " / "))")
                                    .font(AxisTypography.caption)
                                    .foregroundStyle(palette.accent)
                            }

                            ForEach(advanceDecision.progressionAlternatives, id: \.self) { alt in
                                Text("• \(alt)")
                                    .font(AxisTypography.caption)
                                    .foregroundStyle(palette.textSecondary)
                            }
                        }
                    }
                }
                .padding()
            }
            .background(palette.canvas)
            .navigationTitle("Plate Loader")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Listo") { dismiss() }
                }
            }
            .onAppear {
                candidateNextKg = nextHigherLoad(after: currentLoadKg)
            }
        }
    }

    private func nextHigherLoad(after load: Double) -> Double {
        reachable.first(where: { $0 > load + 0.01 }) ?? (load + 10.0)
    }
}

/// Adaptive vector bar & plate diagram supporting Barbell, Dumbbells, and Loose Plate modes (`PM-UI-07`)
/// backed by exact `PlateLoader.plateBreakdown` inventory math.
private struct VisualPlateLoaderBar: View {
    @Environment(\.axisPalette) private var palette
    let loadKg: Double
    let mode: LoadMode
    let profile: EquipmentProfile

    private var breakdown: PlateLoader.PlateBreakdownResult {
        PlateLoader.plateBreakdown(targetKg: loadKg, mode: mode, profile: profile)
    }

    var body: some View {
        let plates = breakdown.platesPerSide
        return VStack(spacing: 6) {
            HStack(spacing: 4) {
                if mode == .loosePlate {
                    Spacer()
                    Circle()
                        .fill(loadKg >= 10.0 ? palette.trafficGreen : palette.accent)
                        .frame(width: 48, height: 48)
                        .overlay(Text("\(Int(loadKg))").font(.caption.bold()).foregroundStyle(.black))
                    Spacer()
                } else {
                    Spacer()
                    HStack(spacing: 2) {
                        ForEach(Array(plates.reversed().enumerated()), id: \.offset) { _, p in
                            plateRect(kg: p)
                        }
                    }
                    RoundedRectangle(cornerRadius: 2)
                        .fill(palette.textSecondary.opacity(0.6))
                        .frame(width: mode == .barbell ? 96 : 44, height: 8)
                    HStack(spacing: 2) {
                        ForEach(Array(plates.enumerated()), id: \.offset) { _, p in
                            plateRect(kg: p)
                        }
                    }
                    Spacer()
                }
            }
            .frame(height: 54)
            .background(palette.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: 12))

            Text(breakdown.summaryText)
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(palette.accent)
        }
    }

    private func plateRect(kg: Double) -> some View {
        let h: CGFloat = kg >= 20 ? 44 : (kg >= 15 ? 41 : (kg >= 10 ? 38 : (kg >= 5 ? 30 : 22)))
        let color: Color = kg >= 20 ? palette.accent : (kg >= 10 ? palette.trafficGreen : Color.white)
        return RoundedRectangle(cornerRadius: 3)
            .fill(color)
            .frame(width: 10, height: h)
    }
}
