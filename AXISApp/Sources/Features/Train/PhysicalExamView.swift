import Foundation
import SwiftUI
import AxisCore

/// Guided 3-station physical test circuit inside `Train -> Examen`
/// (Salto CMJ -> Fuerza e1RM -> Sprint 20 m) with dark/OLED vector animations,
/// pre-exam auto-save consent toggle, hybrid assisted inputs, and strict
/// L1-S1 / 3D leg fatigue safety gating.
public struct PhysicalExamView: View {
    @Environment(\.axisPalette) private var palette
    @Environment(DailyStore.self) private var dailyStore

    public let onOpenAthleticsLab: () -> Void
    public let onOpenLabTab: () -> Void

    public enum StationKind: Int, CaseIterable, Identifiable, Sendable {
        case jump = 0
        case strength = 1
        case sprint = 2

        public var id: Int { rawValue }

        var title: String {
            switch self {
            case .jump: return "Salto Vertical"
            case .strength: return "Fuerza Máxima (e1RM)"
            case .sprint: return "Sprint 20 m"
            }
        }

        var shortTitle: String {
            switch self {
            case .jump: return "Salto"
            case .strength: return "Fuerza"
            case .sprint: return "Sprint"
            }
        }

        var unit: String {
            switch self {
            case .jump: return "cm"
            case .strength: return "kg"
            case .sprint: return "s"
            }
        }

        var phases: [String] {
            switch self {
            case .jump: return ["1. Descenso rápido", "2. Despegue vertical", "3. Caída extendida"]
            case .strength: return ["1. Bajada controlada", "2. Pausa técnica", "3. Empuje explosivo"]
            case .sprint: return ["1. Salida fija", "2. Aceleración baja", "3. Cruce 20 m"]
            }
        }

        var cues: [String] {
            switch self {
            case .jump:
                return [
                    "Manos en cintura (o alcance máximo en pared)",
                    "Aterrizá con rodillas y tobillos extendidos",
                    "Cargá el mejor de 2–3 intentos"
                ]
            case .strength:
                return [
                    "Rango válido: 1 a 10 repeticiones",
                    "Esfuerzo real: RIR 0 a 3",
                    "Técnica limpia sin compensar lumbar"
                ]
            case .sprint:
                return [
                    "Medí 20 m exactos en terreno plano",
                    "Salida fija sin carrera previa",
                    "Frená al cruzar la marca (sin GPS)"
                ]
            }
        }
    }

    private enum ExamScreen {
        case lobby
        case station
        case summary
    }

    @State private var screen: ExamScreen = .lobby
    @State private var autoSaveEnabled: Bool = true
    @State private var activeStation: StationKind = .jump
    @State private var animPaused: Bool = false

    @State private var results: [StationKind: Double] = [:]
    @State private var savedFlags: [StationKind: Bool] = [:]
    @State private var skippedFlags: [StationKind: Bool] = [:]

    // Station inputs
    @State private var jumpUseSargent: Bool = false
    @State private var directCmjText: String = ""
    @State private var sargentReachText: String = ""
    @State private var sargentTouchText: String = ""

    @State private var strengthUseCalc: Bool = true
    @State private var strengthKgText: String = ""
    @State private var strengthRepsText: String = ""
    @State private var strengthRirText: String = ""
    @State private var directE1rmText: String = ""

    @State private var sprintUseStopwatch: Bool = true
    @State private var manualSprintText: String = ""
    @State private var watchCountdown: Int = 0
    @State private var watchRunning: Bool = false
    @State private var watchStartDate: Date?
    @State private var watchElapsedSec: Double = 0.0
    @State private var watchTask: Task<Void, Never>?

    @State private var statusMessage: String?

    public init(
        onOpenAthleticsLab: @escaping () -> Void = {},
        onOpenLabTab: @escaping () -> Void = {}
    ) {
        self.onOpenAthleticsLab = onOpenAthleticsLab
        self.onOpenLabTab = onOpenLabTab
    }

    private var redLegMuscles: [String] {
        let legGroups: [AnatomicalMuscleGroup] = [.quads, .hamstrings, .glutes, .calves]
        return legGroups.compactMap { group in
            guard let status = dailyStore.muscleFatigueMap[group],
                  status.combined.visualState == .restRequired else {
                return nil
            }
            return group.displayNameEs
        }
    }

    private var isSpineRed: Bool {
        dailyStore.prescription.spineTrafficLight == .redStop
    }

    private var isSpineYellow: Bool {
        dailyStore.prescription.spineTrafficLight == .yellow
    }

    private var isImpactBlocked: Bool {
        isSpineRed || !redLegMuscles.isEmpty
    }

    private var safetyReasonText: String {
        var parts: [String] = []
        if isSpineRed { parts.append("Columna L1–S1 en rojo") }
        if !redLegMuscles.isEmpty {
            parts.append("\(redLegMuscles.joined(separator: ", ")) en rojo (reposo sí o sí)")
        }
        return parts.joined(separator: " · ")
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch screen {
            case .lobby:
                lobbyCard
            case .station:
                stationCard
            case .summary:
                summaryCard
            }
        }
        .onDisappear {
            watchTask?.cancel()
            watchTask = nil
        }
    }

    private var lobbyCard: some View {
        let completed = results.count
        return AxisCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("ENTRENAR · EXAMEN FÍSICO")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(palette.textSecondary)
                        Text("Salto · Fuerza · Sprint 20 m")
                            .font(AxisTypography.cardTitle)
                            .foregroundStyle(palette.textPrimary)
                    }
                    Spacer()
                    AxisPillBadge(
                        "\(completed)/3 · \(autoSaveEnabled ? "Auto" : "Práctica")",
                        systemImage: autoSaveEnabled ? "checkmark.circle.fill" : "eye.fill",
                        tint: autoSaveEnabled ? palette.trafficGreen : palette.trafficYellow
                    )
                }

                Text("Animación guiada de técnica + cálculo automático para tu Radar y Lab.")
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)

                Toggle(isOn: $autoSaveEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Guardar resultados automáticamente durante el examen")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.textPrimary)
                        Text(autoSaveEnabled
                             ? "Cada estación confirmada se guarda al instante en tu historial."
                             : "Modo Práctica: probá todo sin tocar tu historial.")
                            .font(.caption2)
                            .foregroundStyle(palette.textSecondary)
                    }
                }
                .tint(palette.trafficGreen)
                .padding(10)
                .background(palette.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 12))

                if isImpactBlocked {
                    safetyBanner(
                        text: "Bloqueo de seguridad activo: \(safetyReasonText). Salto y Sprint 20 m quedan bloqueados para guardado real.",
                        isRed: true
                    )
                } else if isSpineYellow {
                    safetyBanner(
                        text: "Precaución lumbar L1–S1 activa: moderá la intensidad en Salto y Sprint.",
                        isRed: false
                    )
                }

                HStack(spacing: 6) {
                    ForEach(StationKind.allCases) { st in
                        let blocked = (st == .jump || st == .sprint) && isImpactBlocked
                        let val = results[st]
                        Button {
                            activeStation = st
                            screen = .station
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(st.rawValue + 1). \(st.shortTitle)")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(palette.textPrimary)
                                Text(blocked ? "Bloqueado" : (val.map { formatStationValue($0, station: st) } ?? (skippedFlags[st] == true ? "Salteado" : "Pendiente")))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(blocked ? palette.trafficRed : (val != nil ? palette.trafficGreen : palette.textSecondary))
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                            .background(palette.surfaceElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack(spacing: 8) {
                    AxisPrimaryButton(
                        completed > 0 && completed < 3 ? "Continuar examen" : "Empezar examen",
                        systemImage: "play.fill"
                    ) {
                        if let nextPending = StationKind.allCases.first(where: { results[$0] == nil && skippedFlags[$0] != true }) {
                            activeStation = nextPending
                        } else {
                            activeStation = .jump
                        }
                        screen = .station
                    }

                    if completed > 0 {
                        Button("Reiniciar") {
                            results.removeAll()
                            savedFlags.removeAll()
                            skippedFlags.removeAll()
                            statusMessage = nil
                        }
                        .buttonStyle(.bordered)
                        .font(.caption.weight(.bold))
                    }
                }
            }
        }
    }

    private var stationCard: some View {
        let isImpact = activeStation == .jump || activeStation == .sprint
        let stationBlocked = isImpact && isImpactBlocked
        let realSaveBlocked = stationBlocked && autoSaveEnabled

        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("ESTACIÓN \(activeStation.rawValue + 1) DE 3 · \(autoSaveEnabled ? "AUTO-GUARDADO" : "MODO PRÁCTICA")")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(palette.textSecondary)
                        Text(activeStation.title)
                            .font(AxisTypography.cardTitle)
                            .foregroundStyle(palette.textPrimary)
                    }
                    Spacer()
                    Button("Inicio") {
                        stopStopwatch()
                        screen = .lobby
                    }
                    .font(.caption.weight(.bold))
                    .buttonStyle(.bordered)
                }

                examAnimationStage(for: activeStation)

                VStack(alignment: .leading, spacing: 5) {
                    ForEach(activeStation.cues, id: \.self) { cue in
                        HStack(spacing: 8) {
                            Circle()
                                .fill(palette.accent)
                                .frame(width: 6, height: 6)
                            Text(cue)
                                .font(.caption)
                                .foregroundStyle(palette.textSecondary)
                        }
                    }
                }

                if stationBlocked {
                    safetyBanner(
                        text: "Estación bloqueada por seguridad: \(safetyReasonText). \(autoSaveEnabled ? "Salteá la estación o pasá a Modo Práctica." : "Modo Práctica activo (no se guardará).")",
                        isRed: true
                    )
                } else if isSpineYellow && isImpact {
                    safetyBanner(
                        text: "Precaución L1–S1 activa: evitá impacto máximo si sentís molestia.",
                        isRed: false
                    )
                } else if activeStation == .strength && !redLegMuscles.isEmpty {
                    safetyBanner(
                        text: "Piernas en rojo: evaluá fuerza en tren superior.",
                        isRed: false
                    )
                }

                stationInputsBlock

                if let msg = statusMessage {
                    Text(msg)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(palette.trafficYellow)
                }

                HStack(spacing: 8) {
                    Button {
                        commitCurrentStation()
                    } label: {
                        Text(autoSaveEnabled ? "Guardar y seguir" : "Confirmar y seguir")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(realSaveBlocked)

                    Button("Saltear") {
                        stopStopwatch()
                        skippedFlags[activeStation] = true
                        advanceStation()
                    }
                    .buttonStyle(.bordered)
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
                }

                if realSaveBlocked {
                    Button("Pasar a Modo Práctica (sin guardar)") {
                        autoSaveEnabled = false
                    }
                    .buttonStyle(.bordered)
                    .font(.caption.weight(.bold))
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func examAnimationStage(for station: StationKind) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: animPaused)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let cycle = t.truncatingRemainder(dividingBy: 2.6) / 2.6
            let phaseIdx = min(station.phases.count - 1, Int(cycle * Double(station.phases.count)))

            VStack(spacing: 6) {
                HStack {
                    Text(station.phases[phaseIdx])
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Color.cyan)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(Color.blue.opacity(0.20))
                        .clipShape(Capsule())
                    Spacer()
                    Button(animPaused ? "▶ Reanudar" : "❚❚ Pausa") {
                        animPaused.toggle()
                    }
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.12))
                    .clipShape(Capsule())
                    .buttonStyle(.plain)
                }

                Canvas { ctx, size in
                    let floorY = size.height - 14
                    var floor = Path()
                    floor.move(to: CGPoint(x: 16, y: floorY))
                    floor.addLine(to: CGPoint(x: size.width - 16, y: floorY))
                    ctx.stroke(floor, with: .color(.white.opacity(0.2)), lineWidth: 2)

                    let cx = size.width / 2
                    switch station {
                    case .jump:
                        let offsetY: Double
                        if cycle < 0.25 {
                            offsetY = 14.0 * (cycle / 0.25)
                        } else if cycle < 0.60 {
                            let p = (cycle - 0.25) / 0.35
                            offsetY = 14.0 - 44.0 * sin(p * .pi)
                        } else {
                            offsetY = 0.0
                        }
                        let headY = 26 + offsetY
                        let hipY = 62 + offsetY * 0.8
                        ctx.fill(Path(ellipseIn: CGRect(x: cx - 8, y: headY, width: 16, height: 16)), with: .color(.white))
                        var body = Path()
                        body.move(to: CGPoint(x: cx, y: headY + 16))
                        body.addLine(to: CGPoint(x: cx, y: hipY))
                        ctx.stroke(body, with: .color(.blue), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        var legs = Path()
                        legs.move(to: CGPoint(x: cx, y: hipY))
                        legs.addLine(to: CGPoint(x: cx - 8, y: floorY - max(0, -offsetY)))
                        legs.move(to: CGPoint(x: cx, y: hipY))
                        legs.addLine(to: CGPoint(x: cx + 8, y: floorY - max(0, -offsetY)))
                        ctx.stroke(legs, with: .color(.green), style: StrokeStyle(lineWidth: 5, lineCap: .round))

                    case .strength:
                        let liftY = 18.0 * sin(cycle * .pi)
                        ctx.fill(Path(ellipseIn: CGRect(x: cx - 8, y: 26, width: 16, height: 16)), with: .color(.white))
                        var torso = Path()
                        torso.move(to: CGPoint(x: cx, y: 42))
                        torso.addLine(to: CGPoint(x: cx, y: 74))
                        torso.move(to: CGPoint(x: cx, y: 74))
                        torso.addLine(to: CGPoint(x: cx - 10, y: floorY))
                        torso.move(to: CGPoint(x: cx, y: 74))
                        torso.addLine(to: CGPoint(x: cx + 10, y: floorY))
                        ctx.stroke(torso, with: .color(.blue), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        let barY = 46 + liftY
                        var bar = Path()
                        bar.move(to: CGPoint(x: cx - 64, y: barY))
                        bar.addLine(to: CGPoint(x: cx + 64, y: barY))
                        ctx.stroke(bar, with: .color(.white), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        ctx.fill(Path(roundedRect: CGRect(x: cx - 68, y: barY - 12, width: 8, height: 24), cornerRadius: 2), with: .color(.blue))
                        ctx.fill(Path(roundedRect: CGRect(x: cx + 60, y: barY - 12, width: 8, height: 24), cornerRadius: 2), with: .color(.blue))

                    case .sprint:
                        let stride = sin(t * 10.0) * 16.0
                        let bob = abs(cos(t * 10.0)) * 3.0
                        ctx.fill(Path(ellipseIn: CGRect(x: cx - 8, y: 24 - bob, width: 16, height: 16)), with: .color(.white))
                        var trunk = Path()
                        trunk.move(to: CGPoint(x: cx, y: 40 - bob))
                        trunk.addLine(to: CGPoint(x: cx - 10, y: 70 - bob))
                        ctx.stroke(trunk, with: .color(.blue), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        var legA = Path()
                        legA.move(to: CGPoint(x: cx - 10, y: 70 - bob))
                        legA.addLine(to: CGPoint(x: cx - 10 + stride, y: floorY - 2))
                        ctx.stroke(legA, with: .color(.green), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        var legB = Path()
                        legB.move(to: CGPoint(x: cx - 10, y: 70 - bob))
                        legB.addLine(to: CGPoint(x: cx - 10 - stride, y: floorY - 2))
                        ctx.stroke(legB, with: .color(.cyan), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    }
                }
                .frame(height: 112)
            }
            .padding(10)
            .background(Color(red: 0.04, green: 0.05, blue: 0.08))
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }

    @ViewBuilder
    private var stationInputsBlock: some View {
        switch activeStation {
        case .jump:
            Picker("Modo salto", selection: $jumpUseSargent) {
                Text("CMJ Directo").tag(false)
                Text("Test Sargent").tag(true)
            }
            .pickerStyle(.segmented)

            if !jumpUseSargent {
                TextField("Altura CMJ (cm) · Ej: 41", text: $directCmjText)
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)
            } else {
                HStack(spacing: 8) {
                    TextField("Parado (cm)", text: $sargentReachText)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                    TextField("Salto (cm)", text: $sargentTouchText)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                }
                if let r = Double(sargentReachText), let t = Double(sargentTouchText), t > r {
                    let h = JumpPowerEngine.sargentHeight(touchCm: t, standingReachCm: r)
                    let watts = JumpPowerEngine.sayersPower(heightCm: h, massKg: dailyStore.snapshot.massKg, jumpType: .cmj).watts
                    Text(String(format: "Salto neto: %.1f cm · Potencia Sayers: %.0f W", h, watts))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(palette.accent)
                }
            }

            Button("Abrir cámara 240 fps (Lab)") {
                onOpenAthleticsLab()
            }
            .font(.caption.weight(.semibold))
            .buttonStyle(.borderless)

        case .strength:
            Picker("Modo fuerza", selection: $strengthUseCalc) {
                Text("Calculadora").tag(true)
                Text("e1RM Directo").tag(false)
            }
            .pickerStyle(.segmented)

            if strengthUseCalc {
                HStack(spacing: 6) {
                    TextField("Peso kg", text: $strengthKgText)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                    TextField("Reps 1–10", text: $strengthRepsText)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.roundedBorder)
                    TextField("RIR 0–3", text: $strengthRirText)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.roundedBorder)
                }
                if let kg = Double(strengthKgText),
                   let reps = Int(strengthRepsText),
                   let rir = Int(strengthRirText) {
                    let est = StrengthEngine.estimate1RM(weightKg: kg, reps: reps, rir: rir)
                    if est.isValid, let epley = est.epleyKg, let brzycki = est.brzyckiKg {
                        Text(String(format: "e1RM estimado: %.1f kg", (epley + brzycki) / 2.0))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(palette.accent)
                    } else {
                        Text(est.classification)
                            .font(.caption)
                            .foregroundStyle(palette.trafficYellow)
                    }
                }
            } else {
                TextField("1RM estimado (kg) · Ej: 100", text: $directE1rmText)
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)
            }

        case .sprint:
            Picker("Modo sprint", selection: $sprintUseStopwatch) {
                Text("Cronómetro 3-2-1-YA!").tag(true)
                Text("Carga Manual").tag(false)
            }
            .pickerStyle(.segmented)

            if sprintUseStopwatch {
                VStack(spacing: 8) {
                    Text(watchCountdown > 0 ? "Salida en \(watchCountdown)…" : String(format: "%.2f s", watchElapsedSec))
                        .font(.title.weight(.black).monospacedDigit())
                        .foregroundStyle(palette.textPrimary)
                    HStack(spacing: 8) {
                        Button(watchRunning ? "¡LLEGUÉ!" : (watchCountdown > 0 ? "Contando…" : "Iniciar 3-2-1-YA!")) {
                            handleStopwatchTap()
                        }
                        .buttonStyle(.borderedProminent)
                        .font(.caption.weight(.bold))

                        Button("Cero") {
                            stopStopwatch()
                            watchElapsedSec = 0.0
                        }
                        .buttonStyle(.bordered)
                        .font(.caption.weight(.bold))
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(10)
                .background(palette.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                TextField("Tiempo 20 m (seg) · Ej: 3.15", text: $manualSprintText)
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)
            }

            Button("Abrir cámara 240 fps (Lab)") {
                onOpenAthleticsLab()
            }
            .font(.caption.weight(.semibold))
            .buttonStyle(.borderless)
        }
    }

    private var summaryCard: some View {
        let unsavedSafe = StationKind.allCases.filter { st in
            let blocked = (st == .jump || st == .sprint) && isImpactBlocked
            return results[st] != nil && savedFlags[st] != true && !blocked
        }

        return AxisCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Resumen del Examen")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    AxisPillBadge(
                        autoSaveEnabled ? "Historial al día" : "Modo Práctica",
                        systemImage: "checkmark.seal.fill",
                        tint: autoSaveEnabled ? palette.trafficGreen : palette.trafficYellow
                    )
                }

                ForEach(StationKind.allCases) { st in
                    let blocked = (st == .jump || st == .sprint) && isImpactBlocked
                    HStack {
                        Text(st.title)
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(blocked ? "Bloqueado" : (results[st].map { formatStationValue($0, station: st) } ?? (skippedFlags[st] == true ? "Salteado" : "Sin cargar")))
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(blocked ? palette.trafficRed : palette.accent)
                    }
                }

                if !unsavedSafe.isEmpty {
                    AxisPrimaryButton("Guardar estos resultados en mi historial (\(unsavedSafe.count))", systemImage: "tray.and.arrow.down.fill") {
                        for st in unsavedSafe {
                            if let v = results[st] {
                                persistMeasurement(v, for: st)
                            }
                        }
                    }
                }

                HStack(spacing: 8) {
                    Button("Volver al inicio") { screen = .lobby }
                        .buttonStyle(.bordered)
                        .frame(maxWidth: .infinity)
                    Button("Ver en Lab →") { onOpenLabTab() }
                        .buttonStyle(.bordered)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func safetyBanner(text: String, isRed: Bool) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(isRed ? palette.trafficRed : palette.trafficYellow)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background((isRed ? palette.trafficRed : palette.trafficYellow).opacity(0.14))
            .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func formatStationValue(_ v: Double, station: StationKind) -> String {
        station == .sprint ? String(format: "%.2f %@", v, station.unit) : String(format: "%.1f %@", v, station.unit)
    }

    private func handleStopwatchTap() {
        if watchRunning {
            if let start = watchStartDate {
                watchElapsedSec = Date().timeIntervalSince(start)
            }
            stopStopwatch()
            return
        }
        guard watchCountdown == 0 else { return }
        watchElapsedSec = 0.0
        watchCountdown = 3
        watchTask = Task { @MainActor in
            for count in [3, 2, 1] {
                watchCountdown = count
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
            }
            watchCountdown = 0
            watchStartDate = Date()
            watchRunning = true
            while watchRunning && !Task.isCancelled {
                if let start = watchStartDate {
                    watchElapsedSec = Date().timeIntervalSince(start)
                }
                try? await Task.sleep(for: .milliseconds(33))
            }
        }
    }

    private func stopStopwatch() {
        watchRunning = false
        watchCountdown = 0
        watchTask?.cancel()
        watchTask = nil
    }

    private func commitCurrentStation() {
        statusMessage = nil
        let value: Double?
        switch activeStation {
        case .jump:
            if !jumpUseSargent {
                value = Double(directCmjText.replacingOccurrences(of: ",", with: "."))
            } else if let r = Double(sargentReachText.replacingOccurrences(of: ",", with: ".")),
                      let t = Double(sargentTouchText.replacingOccurrences(of: ",", with: ".")),
                      t > r {
                value = JumpPowerEngine.sargentHeight(touchCm: t, standingReachCm: r)
            } else {
                value = nil
            }
            guard let v = value, v >= 10.0, v <= 115.0 else {
                statusMessage = "Ingresá una altura válida (10–115 cm)."
                return
            }
            storeStationResult(v, for: .jump)

        case .strength:
            if !strengthUseCalc {
                value = Double(directE1rmText.replacingOccurrences(of: ",", with: "."))
            } else if let kg = Double(strengthKgText.replacingOccurrences(of: ",", with: ".")),
                      let reps = Int(strengthRepsText),
                      let rir = Int(strengthRirText) {
                let est = StrengthEngine.estimate1RM(weightKg: kg, reps: reps, rir: rir)
                if est.isValid, let epley = est.epleyKg, let brzycki = est.brzyckiKg {
                    value = (epley + brzycki) / 2.0
                } else {
                    statusMessage = est.classification
                    return
                }
            } else {
                value = nil
            }
            guard let v = value, v >= 5.0, v <= 350.0 else {
                statusMessage = "Ingresá un e1RM válido (5–350 kg)."
                return
            }
            storeStationResult(v, for: .strength)

        case .sprint:
            value = sprintUseStopwatch
                ? watchElapsedSec
                : Double(manualSprintText.replacingOccurrences(of: ",", with: "."))
            guard let v = value, v >= 2.0, v <= 8.0 else {
                statusMessage = "Ingresá un tiempo válido en 20 m (2.0–8.0 s)."
                return
            }
            storeStationResult(v, for: .sprint)
        }
    }

    private func storeStationResult(_ value: Double, for station: StationKind) {
        let isImpact = station == .jump || station == .sprint
        if isImpact && isImpactBlocked && autoSaveEnabled {
            statusMessage = "Bloqueado por seguridad L1–S1 / fatiga roja."
            return
        }
        results[station] = value
        skippedFlags[station] = false
        if autoSaveEnabled && !(isImpact && isImpactBlocked) {
            persistMeasurement(value, for: station)
        }
        stopStopwatch()
        advanceStation()
    }

    private func persistMeasurement(_ value: Double, for station: StationKind) {
        let kind: MeasurementKind
        switch station {
        case .jump: kind = .cmjCm
        case .strength: kind = .e1rmKg
        case .sprint: kind = .sprint20s
        }
        dailyStore.recordValidatedMeasurement(
            kind: kind,
            value: value,
            unit: station.unit,
            protocolNote: "examen guiado",
            confirmOverride: true
        )
        savedFlags[station] = true
    }

    private func advanceStation() {
        if let next = StationKind(rawValue: activeStation.rawValue + 1) {
            activeStation = next
        } else {
            screen = .summary
        }
    }
}
