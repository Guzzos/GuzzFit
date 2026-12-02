import SwiftUI
import AxisCore

/// Athlete Profile hub displaying the 4-Pillar `Canvas` Radar, FFMI/WHtR summary,
/// and navigation to FaceID-protected `ProgressPhotosView` & `StudiesView`,
/// `EquipmentView`, `BackupsView`, `SettingsView`, and `CoachView`.
public struct ProfileView: View {
    @Environment(\.axisPalette) private var palette
    @Environment(\.axisLayout) private var layout
    @Environment(AppContainer.self) private var container
    @Environment(DailyStore.self) private var dailyStore
    @Environment(SettingsStore.self) private var settingsStore

    @Binding public var pushBackupsRoute: Bool
    public let onOpenGuidedExam: () -> Void

    @State private var showCoachSheet: Bool = false
    @State private var showFFMIExplanation: Bool = false
    @State private var showSleepShortcutGuide: Bool = false
    @State private var showWidgetsGuide: Bool = false
    @State private var selectedAxisIndex: Int = 0
    @State private var selectedHistoryMetric: Int = 0
    @State private var selectedLabDay: WeekdayKey = WeekdayKey.today()
    @State private var showAllVolumeGroups: Bool = false
    @State private var plausibilityNotice: String?

    @State private var inputWeightKg: Double = 70.0
    @State private var inputHeightCm: Double = 171.0
    @State private var inputWaistCm: Double = 76.0
    @State private var inputNeckCm: Double = 37.0
    @State private var inputHipsCm: Double = 94.0
    @State private var inputWristCm: Double = 16.5
    @State private var inputAnkleCm: Double = 21.5
    @State private var inputRestingHr: Double = 60.0

    public init(
        pushBackupsRoute: Binding<Bool> = .constant(false),
        onOpenGuidedExam: @escaping () -> Void = {}
    ) {
        self._pushBackupsRoute = pushBackupsRoute
        self.onOpenGuidedExam = onOpenGuidedExam
    }

    private var biomarkerStatus: BiomarkerCoverageStatus {
        BiomarkerEngine.coverageStatus(
            completedAreas: dailyStore.snapshot.completedBiomarkerAreas,
            fatigueWeeks: dailyStore.snapshot.fatigueWeeks
        )
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: layout.cardSpacing) {
                    athleteHeaderCard
                    fiveCapabilityRadarCard
                    progressHistoryCard
                    perDayProgressCard
                    weeklyVolumeZonesCard
                    block1ProfileAndMeasuresCard
                    block2PerformanceAndSleepCard
                    navigationSectionsCard
                }
                .padding(.horizontal, layout.horizontalPadding)
                .padding(.vertical, 10)
            }
            .background(palette.canvas)
            .navigationTitle("Lab")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $pushBackupsRoute) {
                BackupsView()
            }
            .sheet(isPresented: $showCoachSheet) {
                CoachView()
            }
            .sheet(isPresented: $showFFMIExplanation) {
                ffmiExplanationSheet
            }
            .sheet(isPresented: $showSleepShortcutGuide) {
                sleepShortcutGuideSheet
            }
            .sheet(isPresented: $showWidgetsGuide) {
                widgetsGuideSheet
            }
            .onAppear {
                hydrateMeasurementInputs()
            }
        }
    }

    private var athleteHeaderCard: some View {
        let rx = dailyStore.prescription
        let comp = dailyStore.derivedState.bodyComposition
        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Mi Perfil Atlético")
                            .font(AxisTypography.sectionTitle)
                            .foregroundStyle(palette.textPrimary)
                        Text("\(dailyStore.athleteGoal.province.displayName) · \(dailyStore.athleteGoal.sex.rawValue) · \(dailyStore.snapshot.ageYears) años")
                            .font(AxisTypography.caption)
                            .foregroundStyle(palette.textSecondary)
                    }
                    Spacer()
                    AxisTrafficBadge(trafficLight: rx.spineTrafficLight)
                }

                HStack(spacing: 14) {
                    Button {
                        showFFMIExplanation = true
                    } label: {
                        AxisMetricReadout(
                            label: "FFMI Norm ⓘ",
                            value: comp.map { String(format: "%.1f ± %.1f", $0.ffmiNormalized, 0.9) } ?? "Sin datos",
                            formula: FormulaCatalog.ffmiKouri
                        )
                    }
                    .buttonStyle(.plain)

                    AxisMetricReadout(
                        label: "Cintura/Altura",
                        value: comp.map { String(format: "%.2f", $0.whtr) } ?? "Sin datos"
                    )
                    AxisMetricReadout(
                        label: "Consistencia",
                        value: "\(Int(rx.weeklyConsistencyPct.rounded()))%",
                        unit: "/ 80%"
                    )
                }
            }
        }
    }

    private var fiveCapabilityRadarCard: some View {
        let caps = dailyStore.derivedState.capabilities
        let activeAxis = caps[min(max(0, selectedAxisIndex), max(0, caps.count - 1))]

        return AxisCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Capacidades Atléticas")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Text(activeAxis.scorePct.map { "\(Int($0.rounded()))%" } ?? "Sin evaluar")
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(activeAxis.scorePct != nil ? palette.accent : palette.textSecondary)
                }

                capabilityRadarCanvas(caps: caps)

                capabilityAxisGrid(caps: caps)

                Text("\(activeAxis.axis.rawValue): \(activeAxis.measuredLabel) · \(activeAxis.referenceBasis)")
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)
            }
        }
    }

    private func capabilityRadarCanvas(caps: [CapabilityScore]) -> some View {
        Canvas { context, size in
            drawCapabilityRadar(in: &context, size: size, caps: caps)
        }
        .frame(height: 185)
    }

    private func drawCapabilityRadar(in context: inout GraphicsContext, size: CGSize, caps: [CapabilityScore]) {
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
        let radius = min(size.width, size.height) * 0.34
        let count = max(3, caps.count)
        var angles: [Double] = []
        angles.reserveCapacity(count)
        let angleStep: Double = (2.0 * Double.pi) / Double(count)
        let startAngle: Double = -Double.pi * 0.5
        for i in 0..<count {
            angles.append(startAngle + Double(i) * angleStep)
        }

        for ring in [0.25, 0.5, 0.75, 1.0] {
            let ringCG = CGFloat(ring)
            var ringPath = Path()
            for (idx, angle) in angles.enumerated() {
                let cosA = CGFloat(cos(angle))
                let sinA = CGFloat(sin(angle))
                let pt = CGPoint(
                    x: center.x + cosA * radius * ringCG,
                    y: center.y + sinA * radius * ringCG
                )
                if idx == 0 { ringPath.move(to: pt) } else { ringPath.addLine(to: pt) }
            }
            ringPath.closeSubpath()
            context.stroke(ringPath, with: .color(palette.hairline), lineWidth: 1)
        }

        for angle in angles {
            let cosA = CGFloat(cos(angle))
            let sinA = CGFloat(sin(angle))
            var axis = Path()
            axis.move(to: center)
            axis.addLine(to: CGPoint(
                x: center.x + cosA * radius,
                y: center.y + sinA * radius
            ))
            context.stroke(axis, with: .color(palette.hairline), lineWidth: 1)
        }

        var dataPath = Path()
        for (idx, item) in caps.enumerated() {
            let angle = angles[idx]
            let cosA = CGFloat(cos(angle))
            let sinA = CGFloat(sin(angle))
            let r = radius * CGFloat((item.scorePct ?? 0.0) / 100.0)
            let pt = CGPoint(
                x: center.x + cosA * r,
                y: center.y + sinA * r
            )
            if idx == 0 { dataPath.move(to: pt) } else { dataPath.addLine(to: pt) }
        }
        dataPath.closeSubpath()
        context.fill(dataPath, with: .color(palette.accent.opacity(0.24)))
        context.stroke(dataPath, with: .color(palette.accent), lineWidth: 2.2)
    }

    private func capabilityAxisGrid(caps: [CapabilityScore]) -> some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            ForEach(Array(caps.enumerated()), id: \.offset) { idx, item in
                capabilityAxisTile(idx: idx, item: item)
            }
        }
    }

    private func capabilityAxisTile(idx: Int, item: CapabilityScore) -> some View {
        let isSelected = idx == selectedAxisIndex
        let scoreLabel = item.scorePct.map { "\(Int($0.rounded()))%" } ?? "Sin eval."
        return Button {
            selectedAxisIndex = idx
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.axis.rawValue)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(isSelected ? palette.textPrimary : palette.textSecondary)
                Text(scoreLabel)
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(item.scorePct != nil ? palette.accent : palette.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(isSelected ? palette.surfaceElevated : palette.canvas.opacity(0.6))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isSelected ? palette.accent.opacity(0.6) : palette.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var progressHistoryCard: some View {
        let weightSeries = dailyStore.measurementEvents.filter { $0.kind == .weightKg }.map(\.value)
        let strengthSeries = dailyStore.measurementEvents.filter { $0.kind == .e1rmKg }.map(\.value)
        let jumpSeries = dailyStore.measurementEvents.filter { $0.kind == .cmjCm || $0.kind == .sargentCm }.map(\.value)
        let waistSeries = dailyStore.measurementEvents.filter { $0.kind == .waistCm }.map(\.value)

        let metrics: [(title: String, unit: String, series: [Double])] = [
            ("Peso", "kg", weightSeries),
            ("Fuerza", "kg", strengthSeries),
            ("Salto", "cm", jumpSeries),
            ("Cintura", "cm", waistSeries),
        ]
        let cur = metrics[min(max(0, selectedHistoryMetric), metrics.count - 1)]

        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Historial Real de Progreso")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Text(cur.series.last.map { String(format: "%.1f %@", $0, cur.unit) } ?? "Sin datos")
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(cur.series.isEmpty ? palette.textSecondary : palette.accent)
                }

                HStack(spacing: 6) {
                    ForEach(Array(metrics.enumerated()), id: \.offset) { idx, item in
                        Button {
                            selectedHistoryMetric = idx
                        } label: {
                            Text(item.title)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(idx == selectedHistoryMetric ? Color.white : palette.textSecondary)
                                .frame(maxWidth: .infinity, minHeight: 32)
                                .background(idx == selectedHistoryMetric ? palette.accent : palette.surfaceElevated)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                if cur.series.count < 2 {
                    Text(cur.series.isEmpty ? "Todavía no registraste mediciones reales de \(cur.title.lowercased())." : "Primer registro guardado (\(String(format: "%.1f", cur.series[0])) \(cur.unit)). Cargá un segundo registro para ver la curva.")
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                } else {
                    Canvas { context, size in
                        let minV = cur.series.min() ?? 0
                        let maxV = cur.series.max() ?? 1
                        let span = max(0.1, maxV - minV)
                        var line = Path()
                        for (idx, val) in cur.series.enumerated() {
                            let x = size.width * CGFloat(idx) / CGFloat(cur.series.count - 1)
                            let norm = (val - minV) / span
                            let y = size.height * (1.0 - CGFloat(norm)) * 0.78 + size.height * 0.11
                            if idx == 0 { line.move(to: CGPoint(x: x, y: y)) }
                            else { line.addLine(to: CGPoint(x: x, y: y)) }
                        }
                        context.stroke(line, with: .color(palette.accent), lineWidth: 2.5)
                    }
                    .frame(height: 82)
                }
            }
        }
    }

    private var weeklyVolumeZonesCard: some View {
        let allStatuses = dailyStore.weeklyMuscleVolumeStatuses
        let activeStatuses = allStatuses.filter { $0.effectiveSets > 0.0 }
        let displayed = showAllVolumeGroups
            ? allStatuses
            : (activeStatuses.isEmpty ? Array(allStatuses.prefix(4)) : activeStatuses)

        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Volumen Semanal (MEV · MAV · MRV)")
                            .font(AxisTypography.cardTitle)
                            .foregroundStyle(palette.textPrimary)
                        Text("Series efectivas (RIR ≤ 4 · 1.0 prim / 0.5 sin) descontando running.")
                            .font(.caption2)
                            .foregroundStyle(palette.textSecondary)
                    }
                    Spacer()
                    Button(showAllVolumeGroups ? "Activos" : "Ver 14") {
                        withAnimation(.snappy) { showAllVolumeGroups.toggle() }
                    }
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(palette.accent)
                    .buttonStyle(.plain)
                }

                if activeStatuses.isEmpty && !showAllVolumeGroups {
                    Text("Registrá tus series de fuerza para ver qué músculos están en zona óptima (MEV–MAV) o cerca del tope (MRV).")
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.textSecondary)
                } else {
                    ForEach(displayed) { st in
                        volumeZoneRow(st)
                    }
                }
            }
        }
    }

    private func volumeZoneRow(_ st: MuscleWeeklyVolumeStatus) -> some View {
        let pct = min(1.0, max(0.0, st.effectiveSets / max(1.0, st.mrv)))
        let barColor: Color = switch st.zone {
        case .belowMEV: palette.textSecondary
        case .optimal: palette.trafficGreen
        case .high: palette.accent
        case .overMRV: palette.trafficRed
        }
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(st.group.displayNameEs)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Text(String(format: "%.1f / %.0f s · %@", st.effectiveSets, st.mrv, st.zone.rawValue))
                    .font(.caption2.weight(.bold).monospacedDigit())
                    .foregroundStyle(barColor)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(palette.surfaceElevated)
                        .frame(height: 6)
                    Capsule()
                        .fill(barColor)
                        .frame(width: max(4, geo.size.width * CGFloat(pct)), height: 6)
                }
            }
            .frame(height: 6)
        }
    }

    private var perDayProgressCard: some View {
        let dayPlan = dailyStore.dayPlan(for: selectedLabDay)
        let strengthRuns = dailyStore.dailyStrengthSessions.filter { $0.weekdayKey == selectedLabDay.rawValue }
        let cardioRuns = dailyStore.cardioHistory.filter { rec in
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = LogicalClock.buenosAiresTimeZone
            let dt = Date(timeIntervalSince1970: Double(rec.startedAtMs) / 1000.0)
            return cal.component(.weekday, from: dt) == selectedLabDay.calendarWeekdayNumber
        }
        let weekCutoffMs = Int64(Date().addingTimeInterval(-7 * 86_400).timeIntervalSince1970 * 1000)

        var setsByMuscle: [AnatomicalMuscleGroup: Double] = [:]
        var minsByMuscle: [AnatomicalMuscleGroup: Int] = [:]
        for sess in dailyStore.dailyStrengthSessions where sess.finishedAtMs >= weekCutoffMs {
            for ex in sess.exercises {
                if let def = ExerciseCatalog.lookup(ex.exerciseId) {
                    for raw in def.primaryMuscles {
                        if let g = MuscleFatigueEngine.mapCatalogMuscleKey(raw) {
                            setsByMuscle[g, default: 0] += Double(ex.completedSets)
                        }
                    }
                    for raw in def.synergistMuscles {
                        if let g = MuscleFatigueEngine.mapCatalogMuscleKey(raw) {
                            setsByMuscle[g, default: 0] += Double(ex.completedSets) * 0.5
                        }
                    }
                }
            }
        }
        for c in dailyStore.cardioHistory where c.startedAtMs >= weekCutoffMs {
            let mins = max(1, Int((c.movingSeconds / 60.0).rounded()))
            let targets: [AnatomicalMuscleGroup] = c.activity == .cycling ? [.quads, .glutes, .calves] : [.quads, .hamstrings, .glutes, .calves]
            for g in targets { minsByMuscle[g, default: 0] += mins }
        }

        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Progreso por Día (Lun–Dom)")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    AxisPillBadge("\(selectedLabDay.fullEs) · \(dayPlan.dayType.rawValue)", systemImage: "calendar")
                }

                HStack(spacing: 4) {
                    ForEach(WeekdayKey.allCases) { day in
                        Button {
                            selectedLabDay = day
                        } label: {
                            Text(day.shortEs)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(day == selectedLabDay ? Color.white : palette.textSecondary)
                                .frame(maxWidth: .infinity, minHeight: 30)
                                .background(day == selectedLabDay ? palette.accent : palette.surfaceElevated)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                    }
                }

                if dayPlan.dayType == .cardio || dayPlan.dayType == .cycling {
                    if let latest = cardioRuns.first {
                        let prev = cardioRuns.dropFirst().first
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(latest.activity.displayName) · \(latest.logicalDate)")
                                    .font(.subheadline.weight(.bold))
                                Text(String(format: "%.2f km · %d min · +%dm", latest.distanceKm, Int(latest.movingSeconds / 60), Int(latest.elevationGainM)))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(palette.textSecondary)
                            }
                            Spacer()
                            if let prev {
                                let dKm = latest.distanceKm - prev.distanceKm
                                Text(String(format: "%+.2f km", dKm))
                                    .font(.caption.weight(.bold).monospacedDigit())
                                    .foregroundStyle(dKm >= 0 ? palette.trafficGreen : palette.trafficRed)
                            } else {
                                Text("Base")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(palette.accent)
                            }
                        }
                    } else {
                        Text("Todavía no registraste \(dayPlan.dayType.rawValue) los \(selectedLabDay.fullEs.lowercased()).")
                            .font(AxisTypography.caption)
                            .foregroundStyle(palette.textSecondary)
                    }
                } else if dayPlan.dayType == .rest {
                    Text("\(selectedLabDay.fullEs) configurado como descanso.")
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.textSecondary)
                } else if let latest = strengthRuns.first {
                    let prev = strengthRuns.dropFirst().first
                    let prevMap = Dictionary(uniqueKeysWithValues: (prev?.exercises ?? []).map { ($0.exerciseId, $0) })
                    let curIds = Set(latest.exercises.map(\.exerciseId))
                    Text("Último: \(latest.logicalDate)\(prev.map { " vs \($0.logicalDate)" } ?? " · 1ª sesión")")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(palette.textSecondary)

                    ForEach(latest.exercises, id: \.exerciseId) { ex in
                        let prevEx = prevMap[ex.exerciseId]
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ex.exerciseName)
                                    .font(.caption.weight(.bold))
                                Text("\(ex.completedSets)s · \(ex.totalReps) reps · \(String(format: "%.1f", ex.maxWeightKg)) kg")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(palette.textSecondary)
                            }
                            Spacer()
                            if let prevEx {
                                let dReps = ex.totalReps - prevEx.totalReps
                                let dSets = ex.completedSets - prevEx.completedSets
                                let dKg = ex.maxWeightKg - prevEx.maxWeightKg
                                Text("\(dSets != 0 ? "\(dSets > 0 ? "+" : "")\(dSets)s " : "")\(dReps != 0 ? "\(dReps > 0 ? "+" : "")\(dReps)r " : "")\(abs(dKg) >= 0.5 ? String(format: "%+.1fkg", dKg) : (dReps == 0 && dSets == 0 ? "Igual" : ""))")
                                    .font(.caption2.weight(.bold).monospacedDigit())
                                    .foregroundStyle(ex.totalVolumeKg >= prevEx.totalVolumeKg ? palette.trafficGreen : palette.trafficRed)
                            } else if let prev {
                                let replaced = prev.exercises.first(where: { !curIds.contains($0.exerciseId) })
                                Text(replaced != nil ? "Reemplazado" : "Nuevo")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(palette.trafficYellow)
                            } else {
                                Text("Base")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(palette.accent)
                            }
                        }
                        .padding(8)
                        .background(palette.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                } else {
                    Text("Todavía no registraste Fuerza los \(selectedLabDay.fullEs.lowercased()).")
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.textSecondary)
                }

                Divider()

                Text("Volumen semanal por músculo (7d)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(palette.textPrimary)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    ForEach(AnatomicalMuscleGroup.allCases) { g in
                        let s = setsByMuscle[g, default: 0.0]
                        let m = minsByMuscle[g, default: 0]
                        HStack {
                            Text(g.displayNameEs)
                                .font(.caption2)
                                .lineLimit(1)
                            Spacer()
                            Text("\(s.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(s))s" : String(format: "%.1fs", s))\(m > 0 ? " +\(m)m" : "")")
                                .font(.caption2.weight(.bold).monospacedDigit())
                                .foregroundStyle((s > 0 || m > 0) ? palette.accent : palette.textSecondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(palette.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                    }
                }
            }
        }
    }

    private var block1ProfileAndMeasuresCard: some View {
        @Bindable var settings = settingsStore
        @Bindable var store = dailyStore
        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("1. Perfil, Objetivo y Medidas")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    AxisPillBadge(
                        settings.bodyMeasurements.isCustom ? "Calibrado" : "Genérico",
                        systemImage: "figure.stand",
                        tint: settings.bodyMeasurements.isCustom ? palette.trafficGreen : palette.textSecondary
                    )
                }

                TextField("Tu nombre o apodo (opcional, solo local)", text: $store.userDisplayName)
                    .textFieldStyle(.roundedBorder)
                    .font(.caption)
                    .onChange(of: store.userDisplayName) { _, _ in dailyStore.persistState() }

                Picker("Sexo", selection: $store.athleteGoal.sex) {
                    ForEach(AthleteSex.allCases, id: \.self) { s in
                        Text(s.rawValue).tag(s)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: store.athleteGoal.sex) { _, _ in
                    dailyStore.recomputeDerivedState()
                    dailyStore.persistState()
                }

                Picker("Provincia", selection: $store.athleteGoal.province) {
                    ForEach(ArgentineProvince.allCases) { p in
                        Text(p.displayName).tag(p)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: store.athleteGoal.province) { _, _ in
                    dailyStore.recomputeDerivedState()
                    dailyStore.persistState()
                }

                Picker("Objetivo", selection: $store.athleteGoal.objective) {
                    Text("Volumen").tag(GoalObjectiveKind.leanMuscleStages)
                    Text("Recomp.").tag(GoalObjectiveKind.athleticRecomp)
                    Text("Definir").tag(GoalObjectiveKind.fatLossClean)
                }
                .pickerStyle(.segmented)
                .onChange(of: store.athleteGoal.objective) { _, _ in
                    dailyStore.recomputeDerivedState()
                    dailyStore.persistState()
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text("Actividad diaria (Auto)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.textPrimary)
                        Spacer()
                        Text("\(dailyStore.derivedState.computedActivityLabel) · ×\(String(format: "%.2f", dailyStore.derivedState.computedActivityFactor))")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(palette.accent)
                    }
                    Text(dailyStore.derivedState.computedActivityBreakdown)
                        .font(.caption2)
                        .foregroundStyle(palette.textSecondary)
                }
                .padding(.vertical, 4)

                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text("Objetivo % grasa (Auto)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.textPrimary)
                        Spacer()
                        Text("\(Int(dailyStore.derivedState.autoTargetBodyFatPct.rounded()))%")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(palette.trafficGreen)
                    }
                    Text(dailyStore.derivedState.autoTargetBodyFatRationale)
                        .font(.caption2)
                        .foregroundStyle(palette.textSecondary)
                }
                .padding(.vertical, 4)

                DatePicker(
                    "Fecha de nacimiento",
                    selection: Binding(
                        get: {
                            Self.parseISODate(dailyStore.birthDateISO)
                                ?? Calendar.current.date(byAdding: .year, value: -dailyStore.snapshot.ageYears, to: Date())
                                ?? Date()
                        },
                        set: { newDate in
                            dailyStore.birthDateISO = Self.formatISODate(newDate)
                            dailyStore.recomputeDerivedState()
                            dailyStore.refreshPrescription()
                        }
                    ),
                    in: ...Date(),
                    displayedComponents: .date
                )
                .font(.caption.weight(.semibold))

                Stepper("Peso: \(String(format: "%.1f", inputWeightKg)) kg", value: $inputWeightKg, in: 35...180, step: 0.5)
                    .font(.caption.weight(.semibold))
                Stepper("Altura: \(Int(inputHeightCm)) cm", value: $inputHeightCm, in: 145...210, step: 1)
                    .font(.caption.weight(.semibold))
                Stepper("Cintura (ayunas): \(Int(inputWaistCm)) cm", value: $inputWaistCm, in: 55...130, step: 1)
                    .font(.caption.weight(.semibold))
                Stepper("Cadera: \(Int(inputHipsCm)) cm", value: $inputHipsCm, in: 70...140, step: 1)
                    .font(.caption.weight(.semibold))
                Stepper("Cuello: \(Int(inputNeckCm)) cm", value: $inputNeckCm, in: 26...55, step: 1)
                    .font(.caption.weight(.semibold))
                Stepper("Muñeca: \(String(format: "%.1f", inputWristCm)) cm", value: $inputWristCm, in: 13...24, step: 0.5)
                    .font(.caption.weight(.semibold))
                Stepper("Tobillo: \(String(format: "%.1f", inputAnkleCm)) cm", value: $inputAnkleCm, in: 17...30, step: 0.5)
                    .font(.caption.weight(.semibold))
                Stepper("Pecho: \(Int(settings.bodyMeasurements.chestCm)) cm", value: $settings.bodyMeasurements.chestCm, in: 75...135, step: 1)
                    .font(.caption.weight(.semibold))
                Stepper("Hombros: \(Int(settings.bodyMeasurements.shouldersCm)) cm", value: $settings.bodyMeasurements.shouldersCm, in: 85...155, step: 1)
                    .font(.caption.weight(.semibold))
                Stepper("Brazo: \(Int(settings.bodyMeasurements.armCm)) cm", value: $settings.bodyMeasurements.armCm, in: 22...52, step: 1)
                    .font(.caption.weight(.semibold))
                Stepper("Muslo: \(Int(settings.bodyMeasurements.thighCm)) cm", value: $settings.bodyMeasurements.thighCm, in: 38...78, step: 1)
                    .font(.caption.weight(.semibold))
                Stepper("Gemelo: \(Int(settings.bodyMeasurements.calfCm)) cm", value: $settings.bodyMeasurements.calfCm, in: 26...52, step: 1)
                    .font(.caption.weight(.semibold))
                Stepper("FC reposo: \(Int(inputRestingHr)) lpm", value: $inputRestingHr, in: 38...110, step: 1)
                    .font(.caption.weight(.semibold))

                if let plausibilityNotice {
                    Text(plausibilityNotice)
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.trafficYellow)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Frecuencia recomendada de controles")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(palette.textPrimary)
                    ForEach(dailyStore.derivedState.controlCadences) { item in
                        HStack {
                            Text(item.title)
                                .font(.caption2)
                                .foregroundStyle(palette.textSecondary)
                            Spacer()
                            Text(item.statusLabel)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(item.isDue ? palette.trafficYellow : palette.accent)
                        }
                    }
                }
                .padding(.vertical, 4)

                HStack(spacing: 8) {
                    Button("Guardar y recalcular todo") {
                        let wVerdict = dailyStore.recordValidatedMeasurement(kind: .weightKg, value: inputWeightKg, unit: "kg")
                        if case let .reject(reason) = wVerdict {
                            plausibilityNotice = reason
                            return
                        }
                        if case let .confirm(reason) = wVerdict {
                            plausibilityNotice = reason
                            return
                        }
                        _ = dailyStore.recordValidatedMeasurement(kind: .heightCm, value: inputHeightCm, unit: "cm")
                        _ = dailyStore.recordValidatedMeasurement(kind: .waistCm, value: inputWaistCm, unit: "cm")
                        _ = dailyStore.recordValidatedMeasurement(kind: .hipsCm, value: inputHipsCm, unit: "cm")
                        _ = dailyStore.recordValidatedMeasurement(kind: .neckCm, value: inputNeckCm, unit: "cm")
                        _ = dailyStore.recordValidatedMeasurement(kind: .wristCm, value: inputWristCm, unit: "cm")
                        _ = dailyStore.recordValidatedMeasurement(kind: .ankleCm, value: inputAnkleCm, unit: "cm")
                        _ = dailyStore.recordValidatedMeasurement(kind: .chestCm, value: settings.bodyMeasurements.chestCm, unit: "cm")
                        _ = dailyStore.recordValidatedMeasurement(kind: .shouldersCm, value: settings.bodyMeasurements.shouldersCm, unit: "cm")
                        _ = dailyStore.recordValidatedMeasurement(kind: .armCm, value: settings.bodyMeasurements.armCm, unit: "cm")
                        _ = dailyStore.recordValidatedMeasurement(kind: .thighCm, value: settings.bodyMeasurements.thighCm, unit: "cm")
                        _ = dailyStore.recordValidatedMeasurement(kind: .calfCm, value: settings.bodyMeasurements.calfCm, unit: "cm")
                        _ = dailyStore.recordValidatedMeasurement(kind: .restingHrBpm, value: inputRestingHr, unit: "bpm")
                        settings.bodyMeasurements.weightKg = inputWeightKg
                        settings.bodyMeasurements.heightCm = inputHeightCm
                        settings.bodyMeasurements.waistCm = inputWaistCm
                        settings.bodyMeasurements.hipsCm = inputHipsCm
                        settings.bodyMeasurements.isCustom = true
                        dailyStore.persistState()
                        plausibilityNotice = "Medidas guardadas y cascada recalculada."
                    }
                    .buttonStyle(.borderedProminent)
                    .font(.caption.weight(.bold))
                    .frame(maxWidth: .infinity, minHeight: 40)

                    Button("Genérico") {
                        settings.bodyMeasurements = .genericMaleDefault
                        plausibilityNotice = "Cuerpo 3D en modo genérico."
                    }
                    .buttonStyle(.bordered)
                    .font(.caption.weight(.bold))
                    .frame(minHeight: 40)
                }
            }
        }
    }

    private func hydrateMeasurementInputs() {
        func latest(_ kind: MeasurementKind) -> Double? {
            dailyStore.measurementEvents.filter { $0.kind == kind }.sorted { $0.recordedAtMs < $1.recordedAtMs }.last?.value
        }
        if let v = latest(.weightKg) { inputWeightKg = v }
        if let v = latest(.heightCm) { inputHeightCm = v }
        if let v = latest(.waistCm) { inputWaistCm = v }
        if let v = latest(.hipsCm) { inputHipsCm = v }
        if let v = latest(.neckCm) { inputNeckCm = v }
        if let v = latest(.wristCm) { inputWristCm = v }
        if let v = latest(.ankleCm) { inputAnkleCm = v }
        if let v = latest(.restingHrBpm) { inputRestingHr = v }
    }

    private static func parseISODate(_ iso: String?) -> Date? {
        guard let iso, !iso.isEmpty else { return nil }
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .gregorian)
        df.timeZone = LogicalClock.buenosAiresTimeZone
        df.dateFormat = "yyyy-MM-dd"
        return df.date(from: iso)
    }

    private static func formatISODate(_ date: Date) -> String {
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .gregorian)
        df.timeZone = LogicalClock.buenosAiresTimeZone
        df.dateFormat = "yyyy-MM-dd"
        return df.string(from: date)
    }

    private var block2PerformanceAndSleepCard: some View {
        let sleepRec = dailyStore.derivedState.sleep
        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("2. Sueño Nocturno y Siestas")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Frecuencia recomendada de controles")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(palette.textPrimary)
                    ForEach(dailyStore.derivedState.controlCadences) { item in
                        HStack {
                            Text(item.title)
                                .font(.caption2)
                                .foregroundStyle(palette.textSecondary)
                            Spacer()
                            Text(item.statusLabel)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(item.isDue ? palette.trafficYellow : palette.accent)
                        }
                    }
                }
                .padding(.vertical, 4)

                HStack(spacing: 8) {
                    Button {
                        dailyStore.toggleNightSleep()
                    } label: {
                        Label(
                            dailyStore.activeSleepBedMs != nil ? "Me desperté (guardar noche)" : "Me voy a dormir",
                            systemImage: dailyStore.activeSleepBedMs != nil ? "sun.max.fill" : "moon.zzz.fill"
                        )
                        .font(.caption.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 42)
                    }
                    .buttonStyle(.borderedProminent)

                    Button("Atajo iOS") {
                        showSleepShortcutGuide = true
                    }
                    .buttonStyle(.bordered)
                    .font(.caption.weight(.bold))
                    .frame(minHeight: 42)
                }

                Text("\(sleepRec.napTitle) · \(sleepRec.napReason)")
                    .font(AxisTypography.caption)
                    .foregroundStyle(sleepRec.napRecommended ? palette.trafficYellow : palette.textSecondary)

                Button {
                    onOpenGuidedExam()
                } label: {
                    Label("Hacer Examen Guiado (Salto / Fuerza / Sprint) →", systemImage: "figure.run.square.stack")
                        .font(.caption.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 40)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private var widgetsGuideSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("Widgets en iPhone (1-Tap)")
                    .font(AxisTypography.sectionTitle)
                Text("Guzzfit expone acciones nativas en Atajos de iOS para usar sin abrir la app y sin extensiones externas (100% compatible con SideStore):")
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)
                Text("• +250 ml Agua (`LogWater250Intent`)")
                Text("• +500 ml Agua (`LogWater500Intent`)")
                Text("• ✓ Marcar Serie Hecha (`LogQuickWorkoutSetIntent`)")
                Text("• Columna L1–S1 Óptima (`QuickSpineOptimalIntent`)")
                Text("Mantené presionada la pantalla de inicio de tu iPhone → + → Atajos → elegí el widget y seleccioná cualquiera de estas 4 acciones.")
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)
                Spacer()
            }
            .padding()
            .navigationTitle("Widgets iPhone")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { showWidgetsGuide = false }
                }
            }
        }
    }

    private var sleepShortcutGuideSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("Automatizar Sueño con Atajos iOS")
                    .font(AxisTypography.sectionTitle)
                Text("1. Abrí la app Atajos → Automatización → + → Modo Sueño.")
                Text("2. Al activar 'Al acostarse': elegí la acción 'Iniciar sueño en Guzzfit' (`StartSleepIntent`).")
                Text("3. Al activar 'Al despertar': elegí 'Finalizar sueño en Guzzfit' (`EndSleepIntent`).")
                Text("Todo se guarda localmente sin abrir la app ni usar internet.")
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)
                Spacer()
            }
            .padding()
            .navigationTitle("Atajo iOS Sueño")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { showSleepShortcutGuide = false }
                }
            }
        }
    }

    private var ffmiExplanationSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("¿Cómo se calcula tu FFMI?")
                    .font(AxisTypography.sectionTitle)
                Text("1. Porcentaje de grasa (US Navy): usa altura, cintura en ayunas y cuello (cinta métrica, banda de error ±3–4%).")
                Text("2. Masa magra: Peso × (1 − %Grasa/100).")
                Text("3. FFMI normalizado (Kouri): (Masa magra / Altura²) + 6,3 × (1,80 − Altura).")
                Text("4. Techo genético natural (Casey Butt): estima tu potencial máximo según estatura, muñeca y tobillo.")
                Spacer()
            }
            .padding()
            .navigationTitle("Fórmula FFMI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { showFFMIExplanation = false }
                }
            }
        }
    }

    private var navigationSectionsCard: some View {
        AxisCard {
            VStack(spacing: 4) {
                NavigationLink {
                    AthleticsLabView()
                } label: {
                    navRow(
                        title: "Athletics Lab · 240 fps & SNC",
                        subtitle: "MyJump 2 · Sargent · MySprint · Finger-Tap 10s",
                        systemImage: "video.badge.waveform.fill",
                        tint: palette.accent
                    )
                }
                .buttonStyle(.plain)

                Divider().background(palette.hairline)

                NavigationLink {
                    StudiesView()
                } label: {
                    navRow(
                        title: "Estudios y Biomarcadores (\(biomarkerStatus.completed)/\(biomarkerStatus.total))",
                        subtitle: "FaceID · No Diagnóstico · PDF 1-tap",
                        systemImage: "cross.case.fill",
                        tint: palette.trafficYellow
                    )
                }
                .buttonStyle(.plain)

                Divider().background(palette.hairline)

                NavigationLink {
                    ProgressPhotosView()
                } label: {
                    navRow(
                        title: "Fotos de Progreso (FaceID + Ghost)",
                        subtitle: "PrivateVaultStorage · Silueta guía",
                        systemImage: "person.crop.rectangle.stack.fill",
                        tint: palette.accent
                    )
                }
                .buttonStyle(.plain)

                Divider().background(palette.hairline)

                NavigationLink {
                    EquipmentView()
                } label: {
                    navRow(
                        title: "Equipamiento (\(settingsStore.selectedEquipmentProfile.name))",
                        subtitle: "Casa 7.5–67.5 kg · Gimnasio · Parque",
                        systemImage: "dumbbell.fill",
                        tint: palette.trafficGreen
                    )
                }
                .buttonStyle(.plain)

                Divider().background(palette.hairline)

                NavigationLink {
                    BackupsView()
                } label: {
                    navRow(
                        title: "Backups Cifrados (.axisbackup) y SideStore",
                        subtitle: "AES-256-GCM · Bookmark carpeta · 7d refresh",
                        systemImage: "externaldrive.badge.checkmark",
                        tint: palette.accent
                    )
                }
                .buttonStyle(.plain)

                Divider().background(palette.hairline)

                NavigationLink {
                    SettingsView()
                } label: {
                    navRow(
                        title: "Ajustes (Idioma · Tema · Motor Blindado)",
                        subtitle: "Keychain seguro · Tema exterior · Onboarding",
                        systemImage: "gearshape.fill",
                        tint: palette.textSecondary
                    )
                }
                .buttonStyle(.plain)

                Divider().background(palette.hairline)

                Button {
                    showWidgetsGuide = true
                } label: {
                    navRow(
                        title: "Widgets iPhone (Agua · Serie · Columna)",
                        subtitle: "Atajos 1-tap para Pantalla de Inicio sin abrir la app",
                        systemImage: "apps.iphone",
                        tint: palette.trafficGreen
                    )
                }
                .buttonStyle(.plain)

                Divider().background(palette.hairline)

                Button {
                    showCoachSheet = true
                } label: {
                    navRow(
                        title: "Abrir GuzzFit Coach",
                        subtitle: "Dictado Rioplatense · Undo 8s · PII Scrubbed",
                        systemImage: "bubble.left.and.text.bubble.right.fill",
                        tint: palette.accent
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func navRow(title: String, subtitle: String, systemImage: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textPrimary)
                Text(subtitle)
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(palette.textSecondary)
        }
        .padding(.vertical, 8)
        .frame(minHeight: layout.minTapTarget)
    }
}
