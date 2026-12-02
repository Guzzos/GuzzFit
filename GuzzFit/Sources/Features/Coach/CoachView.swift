import SwiftUI
import AxisCore

/// Rioplatense Offline-First Coach with voice dictation (`es-AR` -> `es-419` -> `es-ES`),
/// keyboard dictation fallback, editable `CoachActionCard`, 8-second deferred-commit `Undo / Deshacer` toast,
/// and opt-in BYOK Gemini transport protected by `PIIScrubber` + deterministic `PrescriptionEngine` overrides.
public struct CoachView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.axisPalette) private var palette
    @Environment(\.axisLayout) private var layout
    @Environment(AppContainer.self) private var container
    @Environment(DailyStore.self) private var dailyStore
    @Environment(SettingsStore.self) private var settingsStore

    @State private var inputText: String = ""
    @State private var isProcessing: Bool = false
    @State private var draftCard: CoachActionCardDraft?
    @State private var volumetricParse: VolumetricCoachParseResult?

    // Editable fields inside CoachActionCard
    @State private var editablePainEnabled: Bool = false
    @State private var editablePainScore: Int = 0
    @State private var editableOilKcal: Double = 0.0
    @State private var editableFoodSummary: String = ""
    @State private var editableCaffeineHour: Int?

    // 8s Deferred Commit Undo Toast
    @State private var pendingCommit: PendingCoachCommit?
    @State private var undoDeadlineEpochMs: Int64?
    @State private var commitTask: Task<Void, Never>?
    @State private var statusMessage: String?

    private struct PendingCoachCommit: Equatable {
        let summary: String
        let painScore: Int?
        let oilKcal: Double
        let foodSummary: String
        let caffeineHour: Int?
        let volumetricItems: [VolumetricFoodItemEstimate]
        let volumetricWaterMl: Double
    }

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: layout.cardSpacing) {
                    statusHeaderCard
                    dictationAndPromptCard

                    if let draft = draftCard {
                        CoachActionCard(
                            draft: draft,
                            volumetricParse: volumetricParse,
                            painEnabled: $editablePainEnabled,
                            painScore: $editablePainScore,
                            oilKcal: $editableOilKcal,
                            foodSummary: $editableFoodSummary,
                            caffeineHour: $editableCaffeineHour,
                            onConfirm: { stage8SecondCommit() },
                            onDiscard: { draftCard = nil; volumetricParse = nil }
                        )
                    }

                    if let pending = pendingCommit {
                        undoToastCard(pending)
                    }
                }
                .padding(.horizontal, layout.horizontalPadding)
                .padding(.vertical, 10)
            }
            .background(palette.canvas)
            .navigationTitle("GuzzFit Coach")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") {
                        flushPendingCommit()
                        dismiss()
                    }
                }
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .background {
                    flushPendingCommit()
                }
            }
            .onDisappear {
                flushPendingCommit()
            }
        }
    }

    private var statusHeaderCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    AxisPillBadge(
                        "Coach 100% Offline · Privacidad PII",
                        systemImage: "lock.shield.fill",
                        tint: palette.trafficGreen
                    )
                    Spacer()
                    AxisTrafficBadge(trafficLight: dailyStore.prescription.spineTrafficLight)
                }

                Text("Motor 100% local sin API keys ni envíos externos (CoachNLPEngine + Recipientes Volumétricos + SpineEngine).")
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)

                if let statusMessage {
                    Text(statusMessage)
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.trafficGreen)
                }
            }
        }
    }

    private var dictationAndPromptCard: some View {
        let audio = container.audioCoachService
        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Dictado por Voz o Teclado (Rioplatense)")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                TextField(
                    "Ej: Comí 200 g de bife con 1 cda aceite, dolor lumbar 2/10, mate a las 17 hs",
                    text: $inputText,
                    axis: .vertical
                )
                .lineLimit(2...5)
                .textFieldStyle(.roundedBorder)

                HStack(spacing: 8) {
                    Button {
                        Task { await toggleDictation() }
                    } label: {
                        Label(
                            audio.isListening ? "Detener Voz" : "Dictar (es-AR)",
                            systemImage: audio.isListening ? "stop.circle.fill" : "mic.fill"
                        )
                        .font(.caption.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .tint(audio.isListening ? palette.trafficRed : palette.accent)

                    Button {
                        Task { await analyzePrompt() }
                    } label: {
                        Label(isProcessing ? "Analizando..." : "Generar Tarjeta", systemImage: "sparkles")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isProcessing || inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                if audio.isListening && !audio.liveTranscript.isEmpty {
                    Text("Transcripción en vivo: \(audio.liveTranscript)")
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.accent)
                }
                if let audioStatus = audio.statusMessage {
                    Text(audioStatus)
                        .font(.caption2)
                        .foregroundStyle(palette.textSecondary)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        quickSampleChip("1 cda aceite + 200 g pollo")
                        quickSampleChip("Dolor lumbar 2/10 al mover")
                        quickSampleChip("Mate a las 18:00 hs")
                        quickSampleChip("¿Puedo hacer sentadilla libre?")
                    }
                }
            }
        }
    }

    private func quickSampleChip(_ sample: String) -> some View {
        Button(sample) {
            inputText = sample
        }
        .font(.caption2.weight(.semibold))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(palette.surfaceElevated)
        .clipShape(Capsule())
        .buttonStyle(.plain)
    }

    private func undoToastCard(_ pending: PendingCoachCommit) -> some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { ctx in
            let nowMs = Int64(ctx.date.timeIntervalSince1970 * 1000.0)
            let remSec = undoDeadlineEpochMs.map { max(0, Int(($0 - nowMs + 999) / 1000)) } ?? 0

            AxisCard {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Guardando en \(remSec) s...")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(palette.trafficYellow)
                        Text(pending.summary)
                            .font(AxisTypography.caption)
                            .foregroundStyle(palette.textPrimary)
                    }
                    Spacer()
                    Button("Deshacer / Undo") {
                        cancelPendingCommit()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(palette.trafficRed)
                }
            }
        }
    }

    private func toggleDictation() async {
        let audio = container.audioCoachService
        if audio.isListening {
            _ = audio.stopDictationAndParse()
            if !audio.liveTranscript.isEmpty {
                inputText = audio.liveTranscript
            }
            await analyzePrompt()
        } else {
            _ = await audio.startDictation()
        }
    }

    private func analyzePrompt() async {
        let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        isProcessing = true
        defer { isProcessing = false }

        let draft = await container.geminiCoachService.processCoachInput(
            text,
            snapshot: dailyStore.snapshot,
            byokEnabled: false
        )
        let vol = CoachNLPEngine.parseVolumetric(
            text,
            containers: dailyStore.userContainers,
            province: dailyStore.athleteGoal.province
        )
        volumetricParse = (vol.totalVolumeCm3 > 0 || !vol.estimatedItems.isEmpty || vol.detectedWaterMl > 0) ? vol : nil
        draftCard = draft
        editablePainEnabled = (draft.nlpParse.detectedPainLevel != nil)
        editablePainScore = draft.nlpParse.detectedPainLevel ?? dailyStore.snapshot.latestPainScore
        editableOilKcal = draft.nlpParse.addedOilKcal
        editableFoodSummary = !vol.estimatedItems.isEmpty
            ? vol.estimatedItems.map { "\($0.foodName) (\(Int($0.estimatedGrams))g)" }.joined(separator: ", ")
            : draft.nlpParse.detectedFoods.joined(separator: ", ")
        editableCaffeineHour = draft.nlpParse.detectedCaffeineHour
    }

    private func stage8SecondCommit() {
        flushPendingCommit()

        let painToSave: Int? = editablePainEnabled ? editablePainScore : nil
        var parts: [String] = []
        if let painToSave { parts.append("Dolor \(painToSave)/10") }
        if editableOilKcal > 0 { parts.append("+\(Int(editableOilKcal)) kcal aceite") }
        if !editableFoodSummary.isEmpty { parts.append(editableFoodSummary) }
        if let caf = editableCaffeineHour { parts.append("Mate/Café \(caf):00 h") }

        pendingCommit = PendingCoachCommit(
            summary: parts.isEmpty ? "Registro Coach confirmado" : parts.joined(separator: " · "),
            painScore: painToSave,
            oilKcal: editableOilKcal,
            foodSummary: editableFoodSummary,
            caffeineHour: editableCaffeineHour,
            volumetricItems: volumetricParse?.estimatedItems ?? [],
            volumetricWaterMl: volumetricParse?.detectedWaterMl ?? 0
        )
        draftCard = nil
        volumetricParse = nil
        undoDeadlineEpochMs = Int64(Date().timeIntervalSince1970 * 1000.0) + 8_000

        commitTask?.cancel()
        commitTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            guard !Task.isCancelled else { return }
            flushPendingCommit()
        }
    }

    private func cancelPendingCommit() {
        commitTask?.cancel()
        commitTask = nil
        pendingCommit = nil
        undoDeadlineEpochMs = nil
        statusMessage = "Acción cancelada (Undo). No se escribió en la base."
    }

    private func flushPendingCommit() {
        commitTask?.cancel()
        commitTask = nil
        undoDeadlineEpochMs = nil
        guard let commit = pendingCommit else { return }
        pendingCommit = nil

        if let pain = commit.painScore {
            dailyStore.recordPainCheckIn(
                pain: pain,
                context: .movementPain,
                zone: dailyStore.snapshot.lumbarZone,
                redFlags: dailyStore.snapshot.latestRedFlags
            )
        }
        if commit.oilKcal > 0 {
            let snap = MealLogSnapshot(
                logicalDate: dailyStore.logicalDate,
                foodName: "Coach: Aceite agregado",
                kcal100g: 900.0,
                protein100g: 0.0,
                carbs100g: 0.0,
                fat100g: 100.0,
                weightGrams: (commit.oilKcal / 900.0) * 100.0,
                state: .unknown,
                trustBadge: .userCustom
            )
            try? container.databaseManager.userDatabase?.logMealSnapshot(snap)
            dailyStore.notifyMealLogged()
        }
        if !commit.volumetricItems.isEmpty {
            for item in commit.volumetricItems {
                let g = max(1.0, item.estimatedGrams)
                let snap = MealLogSnapshot(
                    logicalDate: dailyStore.logicalDate,
                    foodName: item.foodName,
                    kcal100g: (item.kcal / g) * 100.0,
                    protein100g: (item.proteinG / g) * 100.0,
                    carbs100g: (item.carbsG / g) * 100.0,
                    fat100g: (item.fatG / g) * 100.0,
                    weightGrams: g,
                    state: .cooked,
                    trustBadge: .userCustom
                )
                try? container.databaseManager.userDatabase?.logMealSnapshot(snap)
            }
            dailyStore.notifyMealLogged()
        } else if !commit.foodSummary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let snap = MealLogSnapshot(
                logicalDate: dailyStore.logicalDate,
                foodName: "Coach: \(commit.foodSummary)",
                kcal100g: 180.0,
                protein100g: 14.0,
                carbs100g: 16.0,
                fat100g: 6.0,
                weightGrams: 150.0,
                state: .unknown,
                trustBadge: .userCustom
            )
            try? container.databaseManager.userDatabase?.logMealSnapshot(snap)
            dailyStore.notifyMealLogged()
        }
        if commit.volumetricWaterMl > 0 {
            dailyStore.addHydrationMl(commit.volumetricWaterMl)
        }
        if let caf = commit.caffeineHour {
            dailyStore.lastCaffeineHour = caf
            dailyStore.persistState()
        }
        statusMessage = "Confirmado y guardado: \(commit.summary)"
    }
}

/// Editable confirmation card (`requiresUserConfirmation = true`) rendered by `CoachView`.
public struct CoachActionCard: View {
    @Environment(\.axisPalette) private var palette

    public let draft: CoachActionCardDraft
    public let volumetricParse: VolumetricCoachParseResult?
    @Binding public var painEnabled: Bool
    @Binding public var painScore: Int
    @Binding public var oilKcal: Double
    @Binding public var foodSummary: String
    @Binding public var caffeineHour: Int?
    public let onConfirm: () -> Void
    public let onDiscard: () -> Void

    public init(
        draft: CoachActionCardDraft,
        volumetricParse: VolumetricCoachParseResult? = nil,
        painEnabled: Binding<Bool>,
        painScore: Binding<Int>,
        oilKcal: Binding<Double>,
        foodSummary: Binding<String>,
        caffeineHour: Binding<Int?>,
        onConfirm: @escaping () -> Void,
        onDiscard: @escaping () -> Void
    ) {
        self.draft = draft
        self.volumetricParse = volumetricParse
        self._painEnabled = painEnabled
        self._painScore = painScore
        self._oilKcal = oilKcal
        self._foodSummary = foodSummary
        self._caffeineHour = caffeineHour
        self.onConfirm = onConfirm
        self.onDiscard = onDiscard
    }

    public var body: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Tarjeta Editable (Confirmación Requerida)")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    if draft.usedRemoteGemini {
                        AxisPillBadge("Gemini · PII Scrubbed", systemImage: "checkmark.shield", tint: palette.trafficGreen)
                    } else {
                        AxisPillBadge("Local NLP", systemImage: "cpu")
                    }
                }

                Text(draft.assistantSummary)
                    .font(AxisTypography.body)
                    .foregroundStyle(palette.textSecondary)

                Toggle("Registrar dolor lumbar", isOn: $painEnabled)
                if painEnabled {
                    Stepper("Dolor lumbar: \(painScore)/10", value: $painScore, in: 0...10)
                }

                Stepper(value: $oilKcal, in: 0...540, step: 45) {
                    Text("Aceite agregado: +\(Int(oilKcal)) kcal")
                        .monospacedDigit()
                }

                TextField("Alimentos detectados", text: $foodSummary)
                    .textFieldStyle(.roundedBorder)

                if let vol = volumetricParse, !vol.estimatedItems.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Estimación Volumétrica · \(vol.containerUsed) · \(Int(vol.totalVolumeCm3.rounded())) cm³ (±\(vol.errorMarginPct)%)")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(palette.accent)
                        ForEach(vol.estimatedItems, id: \.foodName) { item in
                            HStack {
                                Text(item.foodName).font(.caption2)
                                Spacer()
                                Text("\(Int(item.estimatedGrams.rounded()))g · \(Int(item.kcal.rounded())) kcal")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(palette.textSecondary)
                            }
                        }
                    }
                    .padding(8)
                    .background(palette.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                if !draft.auditedExercises.isEmpty {
                    ForEach(draft.auditedExercises.keys.sorted(), id: \.self) { exId in
                        if let audit = draft.auditedExercises[exId] {
                            switch audit {
                            case .allowed:
                                Text("✓ \(exId): Permitido por SpineEngine")
                                    .font(.caption2)
                                    .foregroundStyle(palette.trafficGreen)
                            case let .substitute(safeId, reason):
                                Text("⚠ \(exId) → \(safeId): \(reason)")
                                    .font(.caption2)
                                    .foregroundStyle(palette.trafficYellow)
                            case let .blocked(reason):
                                Text("✕ \(exId): \(reason)")
                                    .font(.caption2)
                                    .foregroundStyle(palette.trafficRed)
                            }
                        }
                    }
                }

                HStack(spacing: 10) {
                    Button("Descartar", action: onDiscard)
                        .buttonStyle(.bordered)
                        .frame(maxWidth: .infinity, minHeight: 44)

                    AxisPrimaryButton("Confirmar (Undo 8 s)", systemImage: "checkmark", action: onConfirm)
                }
            }
        }
    }
}
