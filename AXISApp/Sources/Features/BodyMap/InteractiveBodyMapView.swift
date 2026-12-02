import SwiftUI
import AxisCore
#if canImport(SceneKit)
import SceneKit
#endif

public enum BodyFacingSide: String, CaseIterable, Sendable, Equatable {
    case front = "Frente"
    case back = "Espalda"
}

public enum BodyRegionZoom: String, CaseIterable, Sendable, Equatable {
    case todo = "Todo"
    case superior = "Superior"
    case core = "Core"
    case inferior = "Inferior"

    var scale: CGFloat {
        switch self {
        case .todo: return 1.0
        case .superior: return 1.85
        case .core: return 2.05
        case .inferior: return 1.85
        }
    }

    var normalizedFocusY: CGFloat {
        switch self {
        case .todo: return 0.50
        case .superior: return 0.24
        case .core: return 0.44
        case .inferior: return 0.75
        }
    }
}

public enum BodyOverlayMode: String, CaseIterable, Sendable, Equatable {
    case fatigue = "Fatiga Hoy"
    case volume = "Volumen MEV/MAV/MRV"
    case symmetry = "Simetría L/R"
    case spinalFocus = "Focos Espinales"
}

public struct BodyMuscleZone: Identifiable, Sendable, Equatable {
    public let id: String
    public let catalogKey: String
    public let nameEs: String
    public let side: BodyFacingSide
    public let region: BodyRegionZoom
    public let laterality: BodySide
    public let centroid: CGPoint // In 320 x 520 logical SVG coordinate space
    public let normalizedPolygon: [CGPoint]
    public let t90Hours: Double
    public let mev: Double
    public let mav: Double
    public let mrv: Double
    public let isLowerBody: Bool
    public let spinalClinicalNote: String?

    public init(
        id: String,
        catalogKey: String,
        nameEs: String,
        side: BodyFacingSide,
        region: BodyRegionZoom,
        laterality: BodySide,
        centroid: CGPoint,
        normalizedPolygon: [CGPoint],
        t90Hours: Double,
        mev: Double,
        mav: Double,
        mrv: Double,
        isLowerBody: Bool = false,
        spinalClinicalNote: String? = nil
    ) {
        self.id = id
        self.catalogKey = catalogKey
        self.nameEs = nameEs
        self.side = side
        self.region = region
        self.laterality = laterality
        self.centroid = centroid
        self.normalizedPolygon = normalizedPolygon
        self.t90Hours = t90Hours
        self.mev = mev
        self.mav = mav
        self.mrv = mrv
        self.isLowerBody = isLowerBody
        self.spinalClinicalNote = spinalClinicalNote
    }
}

public struct BodyZoneRenderMetric: Sendable, Equatable {
    public let fatigueRemainingPct: Double
    public let effectiveSets: Double
    public let adjustedMRV: Double
    public let symmetryPct: Double
    public let spinalSeverity: Int // 0 green, 1 yellow, 2 red
    public let summaryText: String
}

/// Interactive anatomical "Personita Parada" BodyMap (`>= 32` zones, Front/Back, Region Zoom,
/// nearest-centroid `>= 44 pt` tap hit-testing, and 4 scientific overlay modes).
/// Strictly decoupled from 1 Hz `ActiveRunStore` ticks via `DailyStore.bodyMapDataVersion` (`FM-PERF-02`).
public struct InteractiveBodyMapView: View {
    @Environment(\.axisPalette) private var palette
    @Environment(\.axisLayout) private var layout
    @Environment(DailyStore.self) private var dailyStore
    @Environment(SettingsStore.self) private var settingsStore

    @Binding public var isExpanded: Bool

    @State private var facingSide: BodyFacingSide = .front
    @State private var podiumRotationDeg: Double = 0.0
    @State private var zoomRegion: BodyRegionZoom = .todo
    @State private var overlayMode: BodyOverlayMode = .fatigue
    @State private var selectedZoneId: String?
    @State private var selectedMuscle3D: (group: AnatomicalMuscleGroup, side: BodySide)?
    @State private var showSpineCheckIn: Bool = false
    @State private var cachedVersion: Int = -1
    @State private var cachedMetrics: [String: BodyZoneRenderMetric] = [:]

    public static let logicalWidth: CGFloat = 320.0
    public static let logicalHeight: CGFloat = 520.0
    public static let hitRadiusPt: CGFloat = 44.0

    public init(isExpanded: Binding<Bool> = .constant(true)) {
        self._isExpanded = isExpanded
    }

    private var spineStatusColor: Color {
        switch dailyStore.prescription.spineTrafficLight {
        case .green: return palette.trafficGreen
        case .yellow: return palette.trafficYellow
        case .redStop: return palette.trafficRed
        }
    }

    public var body: some View {
        let dataVersion = dailyStore.bodyMapDataVersion
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                headerRow

                ZStack(alignment: .bottom) {
                    #if canImport(SceneKit)
                    BodySceneKit3DView(
                        spineTrafficLight: dailyStore.prescription.spineTrafficLight,
                        isOutdoorHighContrast: palette.isOutdoorHighContrast,
                        measurements: settingsStore.bodyMeasurements,
                        sex: dailyStore.athleteGoal.sex,
                        muscleFatigueMap: dailyStore.muscleFatigueMap,
                        onSelectMuscle: { grp, side in
                            selectedMuscle3D = (grp, side)
                        }
                    )
                    .frame(height: isExpanded ? 340 : 220)
                    #else
                    GeometryReader { geo in
                        let canvasSize = geo.size
                        BodyMapCanvasView(
                            dataVersion: dataVersion,
                            facingSide: facingSide,
                            zoomRegion: zoomRegion,
                            overlayMode: overlayMode,
                            selectedZoneId: selectedZoneId,
                            isOutdoorHighContrast: palette.isOutdoorHighContrast,
                            metrics: cachedMetrics,
                            zones: visibleZones
                        )
                        .equatable()
                        .rotation3DEffect(.degrees(podiumRotationDeg), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
                        .contentShape(Rectangle())
                        .simultaneousGesture(
                            SpatialTapGesture()
                                .onEnded { value in
                                    handleTap(at: value.location, in: canvasSize)
                                }
                        )
                    }
                    .frame(height: isExpanded ? 340 : 220)
                    #endif
                }
                .background(palette.canvas.opacity(palette.isOutdoorHighContrast ? 0.04 : 0.85))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(palette.hairline, lineWidth: 1)
                )

                muscleLegendRow

                if let sel = selectedMuscle3D, let status = dailyStore.muscleFatigueMap[sel.group] {
                    selectedMuscle3DDetailStrip(group: sel.group, side: sel.side, status: status)
                } else if selectedZoneId != nil {
                    selectedZoneDetailStrip
                }
            }
        }
        .sheet(isPresented: $showSpineCheckIn) {
            LumbarQuickCheckInSheet()
        }
        .onAppear {
            recomputeMetricsIfNeeded(for: dataVersion)
        }
        .onChange(of: dataVersion) { _, newVersion in
            recomputeMetricsIfNeeded(for: newVersion)
        }
    }

    private var muscleLegendRow: some View {
        HStack(spacing: 10) {
            legendDot("Base", Color(red: 0.83, green: 0.85, blue: 0.88))
            legendDot("Listo", palette.trafficGreen)
            legendDot("Leve", palette.trafficYellow)
            legendDot("Mod.", Color.orange)
            legendDot("Reposo", palette.trafficRed)
            Spacer()
            Text("Tocá un músculo")
                .font(.caption2)
                .foregroundStyle(palette.textSecondary)
        }
        .padding(.top, 2)
    }

    private func legendDot(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(title).font(.caption2.weight(.semibold)).foregroundStyle(palette.textSecondary)
        }
    }

    private func selectedMuscle3DDetailStrip(group: AnatomicalMuscleGroup, side: BodySide, status: MuscleGroupStatus) -> some View {
        let sideState: MuscleSideState = {
            if !status.isAsymmetric { return status.combined }
            return side == .left ? status.left : status.right
        }()
        let sideTitle = status.isAsymmetric ? " (\(side == .left ? "Izq." : "Der."))" : ""
        let pillColor: Color = {
            switch sideState.visualState {
            case .neutral: return palette.textSecondary
            case .justRecovered: return palette.trafficGreen
            case .mild: return palette.trafficYellow
            case .moderate: return .orange
            case .restRequired: return palette.trafficRed
            }
        }()

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("\(group.displayNameEs)\(sideTitle)")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Text(sideState.visualState.labelEs)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(pillColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(pillColor.opacity(0.16))
                    .clipShape(Capsule())
                Button {
                    selectedMuscle3D = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(palette.textSecondary)
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: 12) {
                Text("Recuperación: \(Int(sideState.recoveryPct.rounded()))%")
                    .font(.caption.weight(.semibold).monospacedDigit())
                if let greenRem = sideState.greenWindowHoursRemaining {
                    Text("Ventana verde: \(Int(greenRem.rounded())) h")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(palette.trafficGreen)
                } else if sideState.hoursUntilReady > 0 {
                    Text("Listo en ~\(Int(sideState.hoursUntilReady.rounded())) h")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(palette.textSecondary)
                }
                if let stim = sideState.lastStimulusLabel {
                    Text("Último: \(stim)")
                        .font(.caption)
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                }
            }
            if !status.activeModifiers.isEmpty {
                Text("Factores: \(status.activeModifiers.joined(separator: " · "))")
                    .font(.caption2)
                    .foregroundStyle(palette.textSecondary)
            }
        }
        .padding(10)
        .background(palette.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var headerRow: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Tu Cuerpo 3D")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)
                Text(settingsStore.bodyMeasurements.isCustom
                     ? "Calibrado · \(Int(settingsStore.bodyMeasurements.heightCm)) cm · \(String(format: "%.1f", settingsStore.bodyMeasurements.weightKg)) kg"
                     : "Genérico · Cargá tus medidas en Lab")
                    .font(.caption2)
                    .foregroundStyle(palette.textSecondary)
            }

            Spacer()

            Button {
                showSpineCheckIn = true
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(spineStatusColor)
                        .frame(width: 8, height: 8)
                    Text("Columna")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.textPrimary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(palette.surfaceElevated)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Check-in de columna lumbar")
        }
    }

    private var controlsBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                ForEach(BodyRegionZoom.allCases, id: \.self) { region in
                    Button {
                        zoomRegion = region
                    } label: {
                        Text(region.rawValue)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(zoomRegion == region ? Color.white : palette.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: 34)
                            .background(zoomRegion == region ? palette.accent : palette.surfaceElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 6) {
                ForEach(BodyOverlayMode.allCases, id: \.self) { mode in
                    Button {
                        overlayMode = mode
                    } label: {
                        Text(shortOverlayLabel(mode))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(overlayMode == mode ? Color.white : palette.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: 34)
                            .background(overlayMode == mode ? palette.accent : palette.surfaceElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func shortOverlayLabel(_ mode: BodyOverlayMode) -> String {
        switch mode {
        case .fatigue: return "Fatiga"
        case .volume: return "MEV/MRV"
        case .symmetry: return "Simetría"
        case .spinalFocus: return "Espinal"
        }
    }

    private func rotatePodium3D() {
        withAnimation(.easeIn(duration: 0.16)) {
            podiumRotationDeg = 90.0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            facingSide = (facingSide == .front) ? .back : .front
            podiumRotationDeg = -90.0
            withAnimation(.easeOut(duration: 0.18)) {
                podiumRotationDeg = 0.0
            }
        }
    }

    private var visibleZones: [BodyMuscleZone] {
        BodyMapCatalog.allZones.filter { zone in
            zone.side == facingSide && (zoomRegion == .todo || zone.region == zoomRegion)
        }
    }

    private func handleTap(at tapPoint: CGPoint, in containerSize: CGSize) {
        let candidates = visibleZones
        guard !candidates.isEmpty, containerSize.width > 0, containerSize.height > 0 else {
            selectedZoneId = nil
            return
        }

        let baseFitScale = min(
            containerSize.width / Self.logicalWidth,
            containerSize.height / Self.logicalHeight
        )
        let effectiveScale = baseFitScale * zoomRegion.scale
        let focusLogicalY = Self.logicalHeight * zoomRegion.normalizedFocusY
        let focusLogicalX = Self.logicalWidth * 0.5

        var bestZone: BodyMuscleZone?
        var bestDist = CGFloat.greatestFiniteMagnitude

        for zone in candidates {
            let screenX = containerSize.width * 0.5 + (zone.centroid.x - focusLogicalX) * effectiveScale
            let screenY = containerSize.height * 0.5 + (zone.centroid.y - focusLogicalY) * effectiveScale
            let dist = hypot(tapPoint.x - screenX, tapPoint.y - screenY)
            if dist <= Self.hitRadiusPt && dist < bestDist {
                bestDist = dist
                bestZone = zone
            }
        }

        selectedZoneId = bestZone?.id
    }

    @ViewBuilder
    private var selectedZoneDetailStrip: some View {
        if let zoneId = selectedZoneId,
           let zone = BodyMapCatalog.allZones.first(where: { $0.id == zoneId }),
           let metric = cachedMetrics[zone.id] {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(zone.nameEs)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Text(zone.region.rawValue)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(palette.accent)
                }
                Text(metric.summaryText)
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)
                if let spinalNote = zone.spinalClinicalNote {
                    Text(spinalNote)
                        .font(.caption2)
                        .foregroundStyle(palette.trafficYellow)
                }
            }
            .padding(10)
            .background(palette.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        } else {
            Text(defaultOverlayBanner)
                .font(AxisTypography.caption)
                .foregroundStyle(palette.textSecondary)
        }
    }

    private var defaultOverlayBanner: String {
        switch overlayMode {
        case .fatigue:
            return "Tocá cualquier zona (radio ≥ 44 pt) para ver recuperación exponencial τ = T₉₀%/2.303 y DOMS 24–48 h."
        case .volume:
            let adjMRV = Int(HypertrophyEngine.adjustedLowerBodyMRV(baseMRV: 18.0, weeklyRunningKm: dailyStore.snapshot.weeklyRunningKm))
            return "Sets efectivos (1.0 / 0.5 / 0.0, RIR ≤ 4). MRV tren inferior ajustado por running: \(adjMRV) sets/sem."
        case .symmetry:
            return StringsESAR.obliquityClinicalNote(leftDeltaMm: 8.0)
        case .spinalFocus:
            return "Focos L1–S1: Schmorl L1–L2 + edema L2 · facetaria L3–S1 + retrolistesis L5 · oblicuidad ~8 mm."
        }
    }

    private func recomputeMetricsIfNeeded(for version: Int) {
        guard version != cachedVersion else { return }
        cachedVersion = version

        let workouts = dailyStore.todayWorkouts
        let snapshot = dailyStore.snapshot
        let prescription = dailyStore.prescription
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000.0)
        let isWeeks1To3 = snapshot.fatigueWeeks < 3
        let readinessMultiplier = FatigueEngine.clampReadinessMultiplier(prescription.readinessScore / 90.0)

        var out: [String: BodyZoneRenderMetric] = [:]
        out.reserveCapacity(BodyMapCatalog.allZones.count)

        for zone in BodyMapCatalog.allZones {
            var contributions: [WorkingSetContribution] = []
            var acuteInitial = 0.0
            var latestHours = 24.0
            var leftVolume = 0.0
            var rightVolume = 0.0

            for set in workouts where set.isWorkingSet {
                guard let def = ExerciseCatalog.lookup(set.exerciseId) else { continue }
                let role: MuscleRole?
                if def.primaryMuscles.contains(zone.catalogKey) {
                    role = .primary
                } else if def.synergistMuscles.contains(zone.catalogKey) {
                    role = .synergist
                } else if def.stabilizerMuscles.contains(zone.catalogKey) {
                    role = .stabilizer
                } else {
                    role = nil
                }

                guard let resolvedRole = role else { continue }
                contributions.append(WorkingSetContribution(role: resolvedRole, rir: set.rir))
                let weightContribution = resolvedRole == .primary ? 22.0 : (resolvedRole == .synergist ? 10.0 : 4.0)
                acuteInitial += weightContribution
                let elapsed = max(0.0, Double(nowMs - set.loggedAtUnixMs) / 3_600_000.0)
                latestHours = min(latestHours, elapsed)

                let loadVolume = set.weightKg * Double(set.reps)
                if set.side == .left {
                    leftVolume += loadVolume
                } else if set.side == .right {
                    rightVolume += loadVolume
                }
            }

            let fatiguePct = min(
                100.0,
                FatigueEngine.localRecoveryRemaining(
                    initialFatigue: acuteInitial,
                    hoursElapsed: workouts.isEmpty ? 24.0 : latestHours,
                    t90Hours: zone.t90Hours,
                    eccentricAmplitude: acuteInitial * 0.25,
                    eccentricPeakHours: 32.0,
                    isWeeks1To3: isWeeks1To3,
                    readinessMultiplier: readinessMultiplier
                )
            )
            let effSets = HypertrophyEngine.effectiveHypertrophySets(sets: contributions)
            let adjMRV = zone.isLowerBody
                ? HypertrophyEngine.adjustedLowerBodyMRV(baseMRV: zone.mrv, weeklyRunningKm: snapshot.weeklyRunningKm)
                : zone.mrv
            let symPct = (leftVolume > 0 || rightVolume > 0)
                ? StrengthEngine.unilateralSymmetryPct(leftLoad: leftVolume, rightLoad: rightVolume)
                : 100.0

            let spinalSev: Int
            if zone.spinalClinicalNote != nil {
                switch prescription.spineTrafficLight {
                case .green: spinalSev = 1
                case .yellow, .redStop: spinalSev = 2
                }
            } else {
                spinalSev = 0
            }

            let summary: String
            if zone.id == "pelvic_obliquity" {
                summary = "Oblicuidad pélvica ~8 mm · \(StringsESAR.obliquityClinicalNote(leftDeltaMm: 8.0))"
            } else {
                summary = String(
                    format: "Fatiga: %.0f%% (T₉₀=%.0f h) · Vol: %.1f / %.0f–%.0f MAV (MRV %.0f) · Simetría I/D: %.0f%%",
                    fatiguePct,
                    zone.t90Hours,
                    effSets,
                    zone.mav * 0.8,
                    zone.mav,
                    adjMRV,
                    symPct
                )
            }

            out[zone.id] = BodyZoneRenderMetric(
                fatigueRemainingPct: fatiguePct,
                effectiveSets: effSets,
                adjustedMRV: adjMRV,
                symmetryPct: symPct,
                spinalSeverity: spinalSev,
                summaryText: summary
            )
        }

        cachedMetrics = out
    }
}

private struct BodyMapCanvasView: View, Equatable {
    let dataVersion: Int
    let facingSide: BodyFacingSide
    let zoomRegion: BodyRegionZoom
    let overlayMode: BodyOverlayMode
    let selectedZoneId: String?
    let isOutdoorHighContrast: Bool
    let metrics: [String: BodyZoneRenderMetric]
    let zones: [BodyMuscleZone]

    nonisolated static func == (lhs: BodyMapCanvasView, rhs: BodyMapCanvasView) -> Bool {
        lhs.dataVersion == rhs.dataVersion
            && lhs.facingSide == rhs.facingSide
            && lhs.zoomRegion == rhs.zoomRegion
            && lhs.overlayMode == rhs.overlayMode
            && lhs.selectedZoneId == rhs.selectedZoneId
            && lhs.isOutdoorHighContrast == rhs.isOutdoorHighContrast
    }

    var body: some View {
        Canvas { context, size in
            let baseFit = min(
                size.width / InteractiveBodyMapView.logicalWidth,
                size.height / InteractiveBodyMapView.logicalHeight
            )
            let scale = baseFit * zoomRegion.scale
            let focusX = InteractiveBodyMapView.logicalWidth * 0.5
            let focusY = InteractiveBodyMapView.logicalHeight * zoomRegion.normalizedFocusY

            func mapPoint(_ pt: CGPoint) -> CGPoint {
                CGPoint(
                    x: size.width * 0.5 + (pt.x - focusX) * scale,
                    y: size.height * 0.5 + (pt.y - focusY) * scale
                )
            }

            // Anatomical standing silhouette ("Personita Parada")
            let silhouettePts: [CGPoint] = [
                CGPoint(x: 160, y: 20), CGPoint(x: 184, y: 36), CGPoint(x: 178, y: 68),
                CGPoint(x: 215, y: 84), CGPoint(x: 256, y: 126), CGPoint(x: 274, y: 210),
                CGPoint(x: 262, y: 262), CGPoint(x: 242, y: 258), CGPoint(x: 226, y: 178),
                CGPoint(x: 210, y: 146), CGPoint(x: 202, y: 230), CGPoint(x: 212, y: 300),
                CGPoint(x: 208, y: 410), CGPoint(x: 196, y: 494), CGPoint(x: 174, y: 494),
                CGPoint(x: 172, y: 368), CGPoint(x: 160, y: 306), CGPoint(x: 148, y: 368),
                CGPoint(x: 146, y: 494), CGPoint(x: 124, y: 494), CGPoint(x: 112, y: 410),
                CGPoint(x: 108, y: 300), CGPoint(x: 118, y: 230), CGPoint(x: 110, y: 146),
                CGPoint(x: 94, y: 178), CGPoint(x: 78, y: 258), CGPoint(x: 58, y: 262),
                CGPoint(x: 46, y: 210), CGPoint(x: 64, y: 126), CGPoint(x: 105, y: 84),
                CGPoint(x: 142, y: 68), CGPoint(x: 136, y: 36),
            ]
            var silPath = Path()
            if let first = silhouettePts.first {
                silPath.move(to: mapPoint(first))
                for pt in silhouettePts.dropFirst() {
                    silPath.addLine(to: mapPoint(pt))
                }
                silPath.closeSubpath()
            }
            let silStroke = isOutdoorHighContrast ? Color.black.opacity(0.65) : Color.white.opacity(0.28)
            let silFill = isOutdoorHighContrast ? Color.black.opacity(0.06) : Color.white.opacity(0.05)
            context.fill(silPath, with: .color(silFill))
            context.stroke(silPath, with: .color(silStroke), lineWidth: 1.5)

            for zone in zones {
                var path = Path()
                if let first = zone.normalizedPolygon.first {
                    path.move(to: mapPoint(first))
                    for pt in zone.normalizedPolygon.dropFirst() {
                        path.addLine(to: mapPoint(pt))
                    }
                    path.closeSubpath()
                }
                let isSelected = (zone.id == selectedZoneId)
                let fillColor = zoneColor(for: zone)
                context.fill(path, with: .color(fillColor.opacity(isSelected ? 0.90 : 0.62)))
                context.stroke(
                    path,
                    with: .color(isSelected ? (isOutdoorHighContrast ? Color.black : Color.white) : fillColor),
                    lineWidth: isSelected ? 2.5 : 1.0
                )
            }
        }
    }

    private func zoneColor(for zone: BodyMuscleZone) -> Color {
        let m = metrics[zone.id]
        let green = isOutdoorHighContrast ? Color(hex: "006B26") : Color(hex: "30D158")
        let yellow = Color(hex: "FFD60A")
        let red = isOutdoorHighContrast ? Color(hex: "B00020") : Color(hex: "FF453A")
        let blue = isOutdoorHighContrast ? Color(hex: "0040DD") : Color(hex: "0A84FF")

        switch overlayMode {
        case .fatigue:
            let f = m?.fatigueRemainingPct ?? 0.0
            if f >= 55.0 { return red }
            if f >= 22.0 { return yellow }
            return green
        case .volume:
            let sets = m?.effectiveSets ?? 0.0
            let mrv = m?.adjustedMRV ?? zone.mrv
            if sets >= mrv { return red }
            if sets >= zone.mev { return green }
            return blue
        case .symmetry:
            if zone.id == "pelvic_obliquity" { return yellow }
            let sym = m?.symmetryPct ?? 100.0
            return sym < 90.0 ? yellow : green
        case .spinalFocus:
            let sev = m?.spinalSeverity ?? 0
            if sev >= 2 { return red }
            if sev == 1 { return yellow }
            return blue.opacity(0.45)
        }
    }
}

/// 36 anatomical muscle zones (`19` Front + `17` Back) aligned with `ExerciseCatalog` muscle keys.
public enum BodyMapCatalog {
    private static func box(cx: CGFloat, cy: CGFloat, rx: CGFloat, ry: CGFloat) -> [CGPoint] {
        [
            CGPoint(x: cx - rx, y: cy - ry * 0.75),
            CGPoint(x: cx, y: cy - ry),
            CGPoint(x: cx + rx, y: cy - ry * 0.75),
            CGPoint(x: cx + rx * 0.9, y: cy + ry * 0.8),
            CGPoint(x: cx, y: cy + ry),
            CGPoint(x: cx - rx * 0.9, y: cy + ry * 0.8),
        ]
    }

    public static let allZones: [BodyMuscleZone] = [
        // MARK: Front (19 zones)
        BodyMuscleZone(id: "chest_left", catalogKey: "chest", nameEs: "Pectoral Izquierdo", side: .front, region: .superior, laterality: .left, centroid: CGPoint(x: 138, y: 122), normalizedPolygon: box(cx: 138, cy: 122, rx: 18, ry: 14), t90Hours: 24, mev: 8, mav: 14, mrv: 20),
        BodyMuscleZone(id: "chest_right", catalogKey: "chest", nameEs: "Pectoral Derecho", side: .front, region: .superior, laterality: .right, centroid: CGPoint(x: 182, y: 122), normalizedPolygon: box(cx: 182, cy: 122, rx: 18, ry: 14), t90Hours: 24, mev: 8, mav: 14, mrv: 20),
        BodyMuscleZone(id: "front_delts_left", catalogKey: "front_delts", nameEs: "Deltoides Anterior Izq.", side: .front, region: .superior, laterality: .left, centroid: CGPoint(x: 108, y: 112), normalizedPolygon: box(cx: 108, cy: 112, rx: 11, ry: 13), t90Hours: 21, mev: 6, mav: 12, mrv: 18),
        BodyMuscleZone(id: "front_delts_right", catalogKey: "front_delts", nameEs: "Deltoides Anterior Der.", side: .front, region: .superior, laterality: .right, centroid: CGPoint(x: 212, y: 112), normalizedPolygon: box(cx: 212, cy: 112, rx: 11, ry: 13), t90Hours: 21, mev: 6, mav: 12, mrv: 18),
        BodyMuscleZone(id: "biceps_left", catalogKey: "biceps", nameEs: "Bíceps Izquierdo", side: .front, region: .superior, laterality: .left, centroid: CGPoint(x: 92, y: 162), normalizedPolygon: box(cx: 92, cy: 162, rx: 10, ry: 20), t90Hours: 21, mev: 6, mav: 14, mrv: 20),
        BodyMuscleZone(id: "biceps_right", catalogKey: "biceps", nameEs: "Bíceps Derecho", side: .front, region: .superior, laterality: .right, centroid: CGPoint(x: 228, y: 162), normalizedPolygon: box(cx: 228, cy: 162, rx: 10, ry: 20), t90Hours: 21, mev: 6, mav: 14, mrv: 20),
        BodyMuscleZone(id: "forearms_left", catalogKey: "forearms", nameEs: "Antebrazo Izquierdo", side: .front, region: .superior, laterality: .left, centroid: CGPoint(x: 78, y: 218), normalizedPolygon: box(cx: 78, cy: 218, rx: 9, ry: 22), t90Hours: 16, mev: 4, mav: 10, mrv: 16),
        BodyMuscleZone(id: "forearms_right", catalogKey: "forearms", nameEs: "Antebrazo Derecho", side: .front, region: .superior, laterality: .right, centroid: CGPoint(x: 242, y: 218), normalizedPolygon: box(cx: 242, cy: 218, rx: 9, ry: 22), t90Hours: 16, mev: 4, mav: 10, mrv: 16),
        BodyMuscleZone(id: "rectus_abdominis", catalogKey: "rectus_abdominis", nameEs: "Recto Abdominal / Core", side: .front, region: .core, laterality: .bilateral, centroid: CGPoint(x: 160, y: 196), normalizedPolygon: box(cx: 160, cy: 196, rx: 16, ry: 34), t90Hours: 14, mev: 6, mav: 12, mrv: 18),
        BodyMuscleZone(id: "obliques_left", catalogKey: "obliques", nameEs: "Oblicuo Izquierdo", side: .front, region: .core, laterality: .left, centroid: CGPoint(x: 132, y: 202), normalizedPolygon: box(cx: 132, cy: 202, rx: 10, ry: 26), t90Hours: 14, mev: 4, mav: 10, mrv: 16),
        BodyMuscleZone(id: "obliques_right", catalogKey: "obliques", nameEs: "Oblicuo Derecho", side: .front, region: .core, laterality: .right, centroid: CGPoint(x: 188, y: 202), normalizedPolygon: box(cx: 188, cy: 202, rx: 10, ry: 26), t90Hours: 14, mev: 4, mav: 10, mrv: 16),
        BodyMuscleZone(id: "iliopsoas_left", catalogKey: "iliopsoas", nameEs: "Psoas-Ilíaco Izquierdo", side: .front, region: .core, laterality: .left, centroid: CGPoint(x: 140, y: 246), normalizedPolygon: box(cx: 140, cy: 246, rx: 10, ry: 13), t90Hours: 16, mev: 2, mav: 6, mrv: 10, spinalClinicalNote: "Tracción psoas sobre apófisis transversas L2: evitar elevaciones de piernas colgado/suelo."),
        BodyMuscleZone(id: "iliopsoas_right", catalogKey: "iliopsoas", nameEs: "Psoas-Ilíaco Derecho", side: .front, region: .core, laterality: .right, centroid: CGPoint(x: 180, y: 246), normalizedPolygon: box(cx: 180, cy: 246, rx: 10, ry: 13), t90Hours: 16, mev: 2, mav: 6, mrv: 10, spinalClinicalNote: "Tracción psoas sobre apófisis transversas L2: priorizar Dead Bug / control pélvico."),
        BodyMuscleZone(id: "quads_left", catalogKey: "quads", nameEs: "Cuádriceps Izquierdo", side: .front, region: .inferior, laterality: .left, centroid: CGPoint(x: 132, y: 330), normalizedPolygon: box(cx: 132, cy: 330, rx: 16, ry: 42), t90Hours: 28, mev: 8, mav: 14, mrv: 18, isLowerBody: true),
        BodyMuscleZone(id: "quads_right", catalogKey: "quads", nameEs: "Cuádriceps Derecho", side: .front, region: .inferior, laterality: .right, centroid: CGPoint(x: 188, y: 330), normalizedPolygon: box(cx: 188, cy: 330, rx: 16, ry: 42), t90Hours: 28, mev: 8, mav: 14, mrv: 18, isLowerBody: true),
        BodyMuscleZone(id: "adductors_left", catalogKey: "adductors", nameEs: "Aductor Izquierdo", side: .front, region: .inferior, laterality: .left, centroid: CGPoint(x: 146, y: 310), normalizedPolygon: box(cx: 146, cy: 310, rx: 9, ry: 28), t90Hours: 24, mev: 4, mav: 10, mrv: 14, isLowerBody: true),
        BodyMuscleZone(id: "adductors_right", catalogKey: "adductors", nameEs: "Aductor Derecho", side: .front, region: .inferior, laterality: .right, centroid: CGPoint(x: 174, y: 310), normalizedPolygon: box(cx: 174, cy: 310, rx: 9, ry: 28), t90Hours: 24, mev: 4, mav: 10, mrv: 14, isLowerBody: true),
        BodyMuscleZone(id: "tibialis_left", catalogKey: "calves", nameEs: "Tibial / Pierna Izq.", side: .front, region: .inferior, laterality: .left, centroid: CGPoint(x: 132, y: 432), normalizedPolygon: box(cx: 132, cy: 432, rx: 10, ry: 34), t90Hours: 14, mev: 6, mav: 12, mrv: 16, isLowerBody: true),
        BodyMuscleZone(id: "tibialis_right", catalogKey: "calves", nameEs: "Tibial / Pierna Der.", side: .front, region: .inferior, laterality: .right, centroid: CGPoint(x: 188, y: 432), normalizedPolygon: box(cx: 188, cy: 432, rx: 10, ry: 34), t90Hours: 14, mev: 6, mav: 12, mrv: 16, isLowerBody: true),

        // MARK: Back (17 zones)
        BodyMuscleZone(id: "traps_upper", catalogKey: "traps", nameEs: "Trapecio Superior / Medio", side: .back, region: .superior, laterality: .bilateral, centroid: CGPoint(x: 160, y: 98), normalizedPolygon: box(cx: 160, cy: 98, rx: 28, ry: 18), t90Hours: 21, mev: 6, mav: 12, mrv: 18),
        BodyMuscleZone(id: "rear_delts_left", catalogKey: "rear_delts", nameEs: "Deltoides Posterior Izq.", side: .back, region: .superior, laterality: .left, centroid: CGPoint(x: 108, y: 112), normalizedPolygon: box(cx: 108, cy: 112, rx: 11, ry: 13), t90Hours: 21, mev: 6, mav: 14, mrv: 20),
        BodyMuscleZone(id: "rear_delts_right", catalogKey: "rear_delts", nameEs: "Deltoides Posterior Der.", side: .back, region: .superior, laterality: .right, centroid: CGPoint(x: 212, y: 112), normalizedPolygon: box(cx: 212, cy: 112, rx: 11, ry: 13), t90Hours: 21, mev: 6, mav: 14, mrv: 20),
        BodyMuscleZone(id: "triceps_left", catalogKey: "triceps", nameEs: "Tríceps Izquierdo", side: .back, region: .superior, laterality: .left, centroid: CGPoint(x: 92, y: 162), normalizedPolygon: box(cx: 92, cy: 162, rx: 10, ry: 20), t90Hours: 21, mev: 6, mav: 12, mrv: 18),
        BodyMuscleZone(id: "triceps_right", catalogKey: "triceps", nameEs: "Tríceps Derecho", side: .back, region: .superior, laterality: .right, centroid: CGPoint(x: 228, y: 162), normalizedPolygon: box(cx: 228, cy: 162, rx: 10, ry: 20), t90Hours: 21, mev: 6, mav: 12, mrv: 18),
        BodyMuscleZone(id: "lats_left", catalogKey: "lats", nameEs: "Dorsal Ancho Izquierdo", side: .back, region: .superior, laterality: .left, centroid: CGPoint(x: 134, y: 152), normalizedPolygon: box(cx: 134, cy: 152, rx: 18, ry: 28), t90Hours: 26, mev: 8, mav: 14, mrv: 20),
        BodyMuscleZone(id: "lats_right", catalogKey: "lats", nameEs: "Dorsal Ancho Derecho", side: .back, region: .superior, laterality: .right, centroid: CGPoint(x: 186, y: 152), normalizedPolygon: box(cx: 186, cy: 152, rx: 18, ry: 28), t90Hours: 26, mev: 8, mav: 14, mrv: 20),
        BodyMuscleZone(id: "spinal_erectors", catalogKey: "spinal_erectors", nameEs: "Erectores Espinales Torácicos", side: .back, region: .core, laterality: .bilateral, centroid: CGPoint(x: 160, y: 176), normalizedPolygon: box(cx: 160, cy: 176, rx: 11, ry: 24), t90Hours: 28, mev: 4, mav: 8, mrv: 12),
        BodyMuscleZone(id: "lumbar_l1_l2", catalogKey: "spinal_erectors", nameEs: "Foco L1–L2 (Schmorl / Edema L2)", side: .back, region: .core, laterality: .bilateral, centroid: CGPoint(x: 160, y: 208), normalizedPolygon: box(cx: 160, cy: 208, rx: 14, ry: 12), t90Hours: 31, mev: 2, mav: 6, mrv: 10, spinalClinicalNote: "L1–L2: nódulos de Schmorl + antecedente de edema trabecular/miofibrilar L2. Evitar choque axial y tracción de psoas."),
        BodyMuscleZone(id: "lumbar_l3_s1", catalogKey: "spinal_erectors", nameEs: "Foco L3–S1 (Facetaria / L5 Retrolistesis)", side: .back, region: .core, laterality: .bilateral, centroid: CGPoint(x: 160, y: 232), normalizedPolygon: box(cx: 160, cy: 232, rx: 15, ry: 13), t90Hours: 31, mev: 2, mav: 6, mrv: 10, spinalClinicalNote: "L3–S1: hipertrofia facetaria + retrolistesis grado 1 L5 + discopatía L4–L5/L5–S1. Bloquear hiperextensión lumbar."),
        BodyMuscleZone(id: "pelvic_obliquity", catalogKey: "glute_med", nameEs: "Oblicuidad Pélvica (~8 mm)", side: .back, region: .core, laterality: .left, centroid: CGPoint(x: 160, y: 254), normalizedPolygon: box(cx: 160, cy: 254, rx: 28, ry: 9), t90Hours: 24, mev: 4, mav: 8, mrv: 12, isLowerBody: true, spinalClinicalNote: StringsESAR.obliquityClinicalNote(leftDeltaMm: 8.0)),
        BodyMuscleZone(id: "glutes_left", catalogKey: "glutes", nameEs: "Glúteo Izquierdo", side: .back, region: .inferior, laterality: .left, centroid: CGPoint(x: 136, y: 280), normalizedPolygon: box(cx: 136, cy: 280, rx: 18, ry: 20), t90Hours: 26, mev: 6, mav: 12, mrv: 16, isLowerBody: true),
        BodyMuscleZone(id: "glutes_right", catalogKey: "glutes", nameEs: "Glúteo Derecho", side: .back, region: .inferior, laterality: .right, centroid: CGPoint(x: 184, y: 280), normalizedPolygon: box(cx: 184, cy: 280, rx: 18, ry: 20), t90Hours: 26, mev: 6, mav: 12, mrv: 16, isLowerBody: true),
        BodyMuscleZone(id: "hamstrings_left", catalogKey: "hamstrings", nameEs: "Isquiotibial Izquierdo", side: .back, region: .inferior, laterality: .left, centroid: CGPoint(x: 134, y: 344), normalizedPolygon: box(cx: 134, cy: 344, rx: 14, ry: 34), t90Hours: 29, mev: 6, mav: 12, mrv: 16, isLowerBody: true),
        BodyMuscleZone(id: "hamstrings_right", catalogKey: "hamstrings", nameEs: "Isquiotibial Derecho", side: .back, region: .inferior, laterality: .right, centroid: CGPoint(x: 186, y: 344), normalizedPolygon: box(cx: 186, cy: 344, rx: 14, ry: 34), t90Hours: 29, mev: 6, mav: 12, mrv: 16, isLowerBody: true),
        BodyMuscleZone(id: "calves_left", catalogKey: "calves", nameEs: "Gemelo Izquierdo", side: .back, region: .inferior, laterality: .left, centroid: CGPoint(x: 132, y: 428), normalizedPolygon: box(cx: 132, cy: 428, rx: 11, ry: 30), t90Hours: 14, mev: 6, mav: 12, mrv: 16, isLowerBody: true),
        BodyMuscleZone(id: "calves_right", catalogKey: "calves", nameEs: "Gemelo Derecho", side: .back, region: .inferior, laterality: .right, centroid: CGPoint(x: 188, y: 428), normalizedPolygon: box(cx: 188, cy: 428, rx: 11, ry: 30), t90Hours: 14, mev: 6, mav: 12, mrv: 16, isLowerBody: true),
    ]
}


#if canImport(SceneKit)
/// Calibration metadata embedded in MakeHuman CC0 `.glb` `asset.extras.calibration`.
private struct GLBCalibrationMeta: Sendable {
    let baseHeightCm: Double
    let baseCircumferenceCm: [String: Double]
    let morphDeltaCm: [String: Double]
}

/// Pure-Swift glTF 2.0 (`.glb`) loader for MakeHuman CC0 parametric body meshes with `SCNMorpher`.
private enum GLBBodyMeshLoader {
    struct LoadedMesh: @unchecked Sendable {
        let geometry: SCNGeometry
        let baseSources: [SCNGeometrySource]
        let elements: [SCNGeometryElement]
        let vertexPositions: [Float]
        let vertexNormals: [Float]
        let baseHeightM: Float
        let morpher: SCNMorpher?
        let calibration: GLBCalibrationMeta?
    }

    static func loadMesh(named resourceName: String, material: SCNMaterial) -> LoadedMesh? {
        guard let url = Bundle.main.url(forResource: resourceName, withExtension: "glb"),
              let data = try? Data(contentsOf: url),
              data.count >= 20 else {
            return nil
        }

        let magic = readUInt32(data, at: 0)
        guard magic == 0x46546C67 else { return nil } // "glTF"

        var offset = 12
        var jsonChunk: Data?
        var binChunk: Data?

        while offset + 8 <= data.count {
            let chunkLen = Int(readUInt32(data, at: offset))
            let chunkType = readUInt32(data, at: offset + 4)
            offset += 8
            guard offset + chunkLen <= data.count else { break }
            let slice = data.subdata(in: offset..<(offset + chunkLen))
            if chunkType == 0x4E4F534A { jsonChunk = slice }
            else if chunkType == 0x004E4942 { binChunk = slice }
            offset += chunkLen
        }

        guard let jsonData = jsonChunk,
              let binData = binChunk,
              let root = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
              let accessors = root["accessors"] as? [[String: Any]],
              let bufferViews = root["bufferViews"] as? [[String: Any]],
              let meshes = root["meshes"] as? [[String: Any]],
              let firstMesh = meshes.first,
              let primitives = firstMesh["primitives"] as? [[String: Any]],
              let prim = primitives.first,
              let attrs = prim["attributes"] as? [String: Int],
              let posAccIdx = attrs["POSITION"],
              let idxAccIdx = prim["indices"] as? Int else {
            return nil
        }

        var calibration: GLBCalibrationMeta?
        if let asset = root["asset"] as? [String: Any],
           let assetExtras = asset["extras"] as? [String: Any],
           let cal = assetExtras["calibration"] as? [String: Any] {
            let baseH = (cal["baseHeightCm"] as? NSNumber)?.doubleValue ?? 174.8
            var baseCm: [String: Double] = [:]
            if let rawBase = cal["baseCircumferenceCm"] as? [String: NSNumber] {
                for (k, v) in rawBase { baseCm[k] = v.doubleValue }
            }
            var deltaCm: [String: Double] = [:]
            if let rawDelta = cal["morphDeltaCm"] as? [String: NSNumber] {
                for (k, v) in rawDelta { deltaCm[k] = v.doubleValue }
            }
            calibration = GLBCalibrationMeta(
                baseHeightCm: baseH,
                baseCircumferenceCm: baseCm,
                morphDeltaCm: deltaCm
            )
        }

        func sliceForAccessor(_ idx: Int) -> (data: Data, count: Int)? {
            guard idx >= 0, idx < accessors.count else { return nil }
            let acc = accessors[idx]
            guard let bvIdx = acc["bufferView"] as? Int,
                  let count = acc["count"] as? Int,
                  bvIdx >= 0, bvIdx < bufferViews.count else { return nil }
            let bv = bufferViews[bvIdx]
            let byteOffset = (bv["byteOffset"] as? Int ?? 0) + (acc["byteOffset"] as? Int ?? 0)
            let byteLength = bv["byteLength"] as? Int ?? 0
            guard byteOffset >= 0, byteOffset + byteLength <= binData.count else { return nil }
            return (binData.subdata(in: byteOffset..<(byteOffset + byteLength)), count)
        }

        guard let posSlice = sliceForAccessor(posAccIdx),
              let idxSlice = sliceForAccessor(idxAccIdx) else {
            return nil
        }

        let posSource = SCNGeometrySource(
            data: posSlice.data,
            semantic: .vertex,
            vectorCount: posSlice.count,
            usesFloatComponents: true,
            componentsPerVector: 3,
            bytesPerComponent: 4,
            dataOffset: 0,
            dataStride: 12
        )

        let baseFloats = posSlice.data.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
        var normFloats: [Float] = []
        var sources: [SCNGeometrySource] = [posSource]
        if let normAccIdx = attrs["NORMAL"], let normSlice = sliceForAccessor(normAccIdx) {
            normFloats = normSlice.data.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
            sources.append(SCNGeometrySource(
                data: normSlice.data,
                semantic: .normal,
                vectorCount: normSlice.count,
                usesFloatComponents: true,
                componentsPerVector: 3,
                bytesPerComponent: 4,
                dataOffset: 0,
                dataStride: 12
            ))
        }
        var maxY: Float = 1.65
        var i = 1
        while i < baseFloats.count {
            if baseFloats[i] > maxY { maxY = baseFloats[i] }
            i += 3
        }

        let element = SCNGeometryElement(
            data: idxSlice.data,
            primitiveType: .triangles,
            primitiveCount: idxSlice.count / 3,
            bytesPerIndex: 4
        )
        let geometry = SCNGeometry(sources: sources, elements: [element])
        geometry.materials = [material]

        var morpher: SCNMorpher?
        if let targets = prim["targets"] as? [[String: Int]],
           let extras = firstMesh["extras"] as? [String: Any],
           let targetNames = extras["targetNames"] as? [String] {
            var morphTargets: [SCNGeometry] = []
            for (i, target) in targets.enumerated() where i < targetNames.count {
                guard let dIdx = target["POSITION"], let dSlice = sliceForAccessor(dIdx) else { continue }
                let deltaFloats = dSlice.data.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
                guard deltaFloats.count == baseFloats.count else { continue }
                var displaced = [Float](repeating: 0, count: baseFloats.count)
                for j in 0..<baseFloats.count {
                    displaced[j] = baseFloats[j] + deltaFloats[j]
                }
                let tData = displaced.withUnsafeBytes { Data($0) }
                let tSource = SCNGeometrySource(
                    data: tData,
                    semantic: .vertex,
                    vectorCount: posSlice.count,
                    usesFloatComponents: true,
                    componentsPerVector: 3,
                    bytesPerComponent: 4,
                    dataOffset: 0,
                    dataStride: 12
                )
                let tGeo = SCNGeometry(sources: [tSource], elements: [])
                tGeo.name = targetNames[i]
                morphTargets.append(tGeo)
            }
            if !morphTargets.isEmpty {
                let m = SCNMorpher()
                m.targets = morphTargets
                m.calculationMode = .additive
                morpher = m
            }
        }

        return LoadedMesh(
            geometry: geometry,
            baseSources: sources,
            elements: [element],
            vertexPositions: baseFloats,
            vertexNormals: normFloats,
            baseHeightM: maxY,
            morpher: morpher,
            calibration: calibration
        )
    }

    private static func readUInt32(_ data: Data, at offset: Int) -> UInt32 {
        data.subdata(in: offset..<(offset + 4)).withUnsafeBytes {
            UInt32(littleEndian: $0.load(as: UInt32.self))
        }
    }
}

@MainActor
private enum GLBBodyMeshCache {
    static var cache: [String: GLBBodyMeshLoader.LoadedMesh] = [:]
}

#if canImport(UIKit)
private struct AxisSceneKitRepresentable: UIViewRepresentable {
    let scene: SCNScene
    let isOutdoorHighContrast: Bool
    let spineTrafficLight: SpineTrafficLight
    let measurements: SettingsStore.BodyMeasurementsProfile
    let calibration: GLBCalibrationMeta?
    let loadedMesh: GLBBodyMeshLoader.LoadedMesh?
    let muscleFatigueMap: [AnatomicalMuscleGroup: MuscleGroupStatus]
    let onSelectMuscle: (AnatomicalMuscleGroup, BodySide) -> Void

    @MainActor final class Coordinator: NSObject {
        var loadedMesh: GLBBodyMeshLoader.LoadedMesh?
        var onSelectMuscle: (AnatomicalMuscleGroup, BodySide) -> Void
        init(loadedMesh: GLBBodyMeshLoader.LoadedMesh?, onSelectMuscle: @escaping (AnatomicalMuscleGroup, BodySide) -> Void) {
            self.loadedMesh = loadedMesh
            self.onSelectMuscle = onSelectMuscle
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let scnView = gesture.view as? SCNView else { return }
            let loc = gesture.location(in: scnView)
            let hits = scnView.hitTest(loc, options: [SCNHitTestOption.searchMode: SCNHitTestSearchMode.closest.rawValue])
            guard let hit = hits.first(where: { $0.node.name == "MeshNode" }),
                  let mesh = loadedMesh else { return }
            let local = hit.localCoordinates
            let h = Double(max(1.0, mesh.baseHeightM))
            let n = hit.localNormal
            let classified = MuscleFatigueEngine.classifyVertex3D(
                nx: Double(local.x) / h,
                ny: Double(local.y) / h,
                nz: Double(local.z) / h,
                normZ: Double(n.z)
            )
            if let grp = classified.group {
                onSelectMuscle(grp, classified.side)
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(loadedMesh: loadedMesh, onSelectMuscle: onSelectMuscle)
    }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = scene
        view.preferredFramesPerSecond = 30
        view.antialiasingMode = .multisampling2X
        view.allowsCameraControl = true
        view.autoenablesDefaultLighting = true
        view.isPlaying = true
        view.backgroundColor = isOutdoorHighContrast ? UIColor(white: 0.96, alpha: 1.0) : UIColor.black
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        view.addGestureRecognizer(tap)
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        context.coordinator.loadedMesh = loadedMesh
        context.coordinator.onSelectMuscle = onSelectMuscle
        if uiView.scene !== scene {
            uiView.scene = scene
        }
        uiView.isPlaying = true
        uiView.backgroundColor = isOutdoorHighContrast ? UIColor(white: 0.96, alpha: 1.0) : UIColor.black
        BodySceneKit3DView.applyState(
            to: scene,
            spineTrafficLight: spineTrafficLight,
            measurements: measurements,
            calibration: calibration,
            loadedMesh: loadedMesh,
            muscleFatigueMap: muscleFatigueMap
        )
    }

    static func dismantleUIView(_ uiView: SCNView, coordinator: Coordinator) {
        uiView.isPlaying = false
    }
}
#endif

/// Native 3D auto-rotating anatomical figure using MakeHuman CC0 `.glb` meshes + `SCNMorpher`
/// and an integrated glowing lumbar spine (`L1–S1`) mounted on a minimalist podium (`30 fps`, `2× MSAA`).
private struct BodySceneKit3DView: View {
    let spineTrafficLight: SpineTrafficLight
    let isOutdoorHighContrast: Bool
    let measurements: SettingsStore.BodyMeasurementsProfile
    let sex: AthleteSex
    let muscleFatigueMap: [AnatomicalMuscleGroup: MuscleGroupStatus]
    let onSelectMuscle: (AnatomicalMuscleGroup, BodySide) -> Void

    @State private var cachedScene: SCNScene?
    @State private var loadedMeshState: GLBBodyMeshLoader.LoadedMesh?
    @State private var calibration: GLBCalibrationMeta?
    @State private var loadedSex: AthleteSex = .male

    private func buildScene(loaded: GLBBodyMeshLoader.LoadedMesh?) -> SCNScene {
        let s = SCNScene()
        s.background.contents = isOutdoorHighContrast ? UIColor(white: 0.96, alpha: 1.0) : UIColor.black

        let cameraNode = SCNNode()
        cameraNode.camera = SCNCamera()
        cameraNode.camera?.fieldOfView = 36
        cameraNode.position = SCNVector3(0, 0.92, 3.05)
        cameraNode.look(at: SCNVector3(0, 0.88, 0))
        s.rootNode.addChildNode(cameraNode)

        let keyLight = SCNNode()
        keyLight.light = SCNLight()
        keyLight.light?.type = .omni
        keyLight.light?.intensity = 1050
        keyLight.position = SCNVector3(2.2, 3.0, 3.2)
        s.rootNode.addChildNode(keyLight)

        let rimLight = SCNNode()
        rimLight.light = SCNLight()
        rimLight.light?.type = .omni
        rimLight.light?.color = UIColor(red: 0.35, green: 0.65, blue: 1.0, alpha: 1.0)
        rimLight.light?.intensity = 700
        rimLight.position = SCNVector3(-2.5, 1.5, -2.5)
        s.rootNode.addChildNode(rimLight)

        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 320
        s.rootNode.addChildNode(ambient)

        let podiumGeo = SCNTorus(ringRadius: 0.56, pipeRadius: 0.010)
        let podiumMat = SCNMaterial()
        podiumMat.diffuse.contents = UIColor(red: 0.22, green: 0.56, blue: 1.0, alpha: 0.80)
        podiumMat.emission.contents = UIColor(red: 0.12, green: 0.42, blue: 0.95, alpha: 0.65)
        podiumGeo.materials = [podiumMat]
        let podiumNode = SCNNode(geometry: podiumGeo)
        podiumNode.position = SCNVector3(0, 0.0, 0)
        s.rootNode.addChildNode(podiumNode)

        let bodyRoot = SCNNode()
        bodyRoot.name = "BodyRoot"

        if let loaded {
            let meshNode = SCNNode(geometry: loaded.geometry)
            meshNode.name = "MeshNode"
            meshNode.morpher = loaded.morpher
            bodyRoot.addChildNode(meshNode)
        } else {
            let bodyMat = SCNMaterial()
            bodyMat.diffuse.contents = UIColor(red: 0.27, green: 0.30, blue: 0.36, alpha: 1.0)
            let fallbackGeo = SCNCapsule(capRadius: 0.20, height: 1.45)
            fallbackGeo.materials = [bodyMat]
            let fallbackNode = SCNNode(geometry: fallbackGeo)
            fallbackNode.position = SCNVector3(0, 0.90, 0)
            bodyRoot.addChildNode(fallbackNode)
        }

        let spineMat = SCNMaterial()
        spineMat.name = "SpineMat"
        for i in 0..<5 {
            let sphere = SCNSphere(radius: 0.016)
            sphere.materials = [spineMat]
            let vNode = SCNNode(geometry: sphere)
            vNode.name = "SpineV\(i)"
            vNode.position = SCNVector3(0, 1.06 - Float(i) * 0.036, -0.095)
            bodyRoot.addChildNode(vNode)
        }

        let spin = SCNAction.repeatForever(SCNAction.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 16.0))
        bodyRoot.runAction(spin)
        s.rootNode.addChildNode(bodyRoot)

        Self.applyState(
            to: s,
            spineTrafficLight: spineTrafficLight,
            measurements: measurements,
            calibration: loaded?.calibration,
            loadedMesh: loaded,
            muscleFatigueMap: muscleFatigueMap
        )
        return s
    }

    private static func colorForSideState(_ st: MuscleSideState?) -> (Float, Float, Float) {
        let base: (Float, Float, Float) = (0.83, 0.85, 0.88) // Blanco / neutro base
        guard let st else { return base }
        switch st.visualState {
        case .neutral:
            return base
        case .justRecovered:
            let f = Float(max(0.15, min(1.0, st.greenFade)))
            return (
                base.0 + (0.19 - base.0) * f,
                base.1 + (0.82 - base.1) * f,
                base.2 + (0.35 - base.2) * f
            )
        case .mild:
            return (1.0, 0.84, 0.04) // Amarillo
        case .moderate:
            return (1.0, 0.58, 0.0)  // Naranja
        case .restRequired:
            return (1.0, 0.23, 0.19) // Rojo
        }
    }

    static func applyState(
        to scene: SCNScene,
        spineTrafficLight: SpineTrafficLight,
        measurements m: SettingsStore.BodyMeasurementsProfile,
        calibration: GLBCalibrationMeta?,
        loadedMesh: GLBBodyMeshLoader.LoadedMesh? = nil,
        muscleFatigueMap: [AnatomicalMuscleGroup: MuscleGroupStatus] = [:]
    ) {
        let spineColor: UIColor = {
            switch spineTrafficLight {
            case .green: return UIColor(red: 0.19, green: 0.82, blue: 0.35, alpha: 1.0)
            case .yellow: return UIColor(red: 1.0, green: 0.84, blue: 0.04, alpha: 1.0)
            case .redStop: return UIColor(red: 1.0, green: 0.27, blue: 0.23, alpha: 1.0)
            }
        }()

        guard let bodyRoot = scene.rootNode.childNode(withName: "BodyRoot", recursively: false) else { return }
        for i in 0..<5 {
            if let mat = bodyRoot.childNode(withName: "SpineV\(i)", recursively: false)?.geometry?.firstMaterial {
                mat.diffuse.contents = spineColor
                mat.emission.contents = spineColor.withAlphaComponent(0.75)
            }
        }

        let baseH = calibration?.baseHeightCm ?? 174.8
        let hScale = m.isCustom ? Float(max(0.84, min(1.22, m.heightCm / baseH))) : 1.0
        bodyRoot.scale = SCNVector3(1.0, hScale, 1.0)

        guard let meshNode = bodyRoot.childNode(withName: "MeshNode", recursively: false) else { return }

        if let loadedMesh, !loadedMesh.vertexPositions.isEmpty {
            let vCount = loadedMesh.vertexPositions.count / 3
            var colors = [Float](repeating: 0.85, count: vCount * 3)
            let h = Double(max(1.0, loadedMesh.baseHeightM))
            let hasNorm = loadedMesh.vertexNormals.count == loadedMesh.vertexPositions.count
            for idx in 0..<vCount {
                let pOff = idx * 3
                let nx = Double(loadedMesh.vertexPositions[pOff]) / h
                let ny = Double(loadedMesh.vertexPositions[pOff + 1]) / h
                let nz = Double(loadedMesh.vertexPositions[pOff + 2]) / h
                let normZ = hasNorm ? Double(loadedMesh.vertexNormals[pOff + 2]) : (nz >= 0.03 ? 0.8 : -0.8)
                let (grp, side) = MuscleFatigueEngine.classifyVertex3D(nx: nx, ny: ny, nz: nz, normZ: normZ)
                let sideState: MuscleSideState? = grp.flatMap { g in
                    guard let st = muscleFatigueMap[g] else { return nil }
                    return side == .left ? st.left : st.right
                }
                let rgb = colorForSideState(sideState)
                colors[pOff] = rgb.0
                colors[pOff + 1] = rgb.1
                colors[pOff + 2] = rgb.2
            }
            let cData = colors.withUnsafeBytes { Data($0) }
            let colorSource = SCNGeometrySource(
                data: cData,
                semantic: .color,
                vectorCount: vCount,
                usesFloatComponents: true,
                componentsPerVector: 3,
                bytesPerComponent: 4,
                dataOffset: 0,
                dataStride: 12
            )
            let updatedGeo = SCNGeometry(sources: loadedMesh.baseSources + [colorSource], elements: loadedMesh.elements)
            updatedGeo.materials = meshNode.geometry?.materials ?? []
            meshNode.geometry = updatedGeo
        }

        guard let morpher = meshNode.morpher else { return }

        var weights: [String: CGFloat] = [:]
        if m.isCustom {
            let base = calibration?.baseCircumferenceCm ?? [:]
            let dCm = calibration?.morphDeltaCm ?? [:]

            func solvePair(_ targetCm: Double, zone: String) {
                guard targetCm > 0, let b = base[zone] else { return }
                let delta = targetCm - b
                if delta >= 0, let inc = dCm["\(zone)_incr"], inc > 0 {
                    weights["\(zone)_incr"] = CGFloat(min(1.6, delta / inc))
                } else if delta < 0, let dec = dCm["\(zone)_decr"], dec < 0 {
                    weights["\(zone)_decr"] = CGFloat(min(1.5, abs(delta) / abs(dec)))
                }
            }

            solvePair(m.chestCm, zone: "chest")
            solvePair(m.waistCm, zone: "waist")
            solvePair(m.hipsCm, zone: "hips")
            solvePair(m.thighCm, zone: "thigh")
            solvePair(m.calfCm, zone: "calf")
            if m.armCm > 33.0 { weights["arm_incr"] = CGFloat(min(1.5, (m.armCm - 33.0) / 6.0)) }
            if m.armCm < 33.0 { weights["arm_decr"] = CGFloat(min(1.4, (33.0 - m.armCm) / 5.0)) }
            if m.chestCm > 94.0 { weights["shoulders_incr"] = CGFloat(min(1.2, (m.chestCm - 94.0) / 18.0)) }
            weights["muscle"] = CGFloat(max(0.0, min(1.4, ((m.chestCm - 94.0) + (m.armCm - 33.0) * 1.5) / 22.0)))
        }

        for target in morpher.targets {
            if let name = target.name {
                morpher.setWeight(weights[name] ?? 0.0, forTargetNamed: name)
            }
        }
    }

    private func loadMeshAsync(for targetSex: AthleteSex) {
        let meshName = (targetSex == .female) ? "guzzfit_body_female" : "guzzfit_body_male"
        if let hit = GLBBodyMeshCache.cache[meshName] {
            loadedMeshState = hit
            calibration = hit.calibration
            cachedScene = buildScene(loaded: hit)
            return
        }
        Task {
            let loaded: GLBBodyMeshLoader.LoadedMesh? = await Task.detached(priority: .userInitiated) {
                let bodyMat = SCNMaterial()
                bodyMat.diffuse.contents = UIColor.white
                bodyMat.specular.contents = UIColor(white: 0.45, alpha: 1.0)
                bodyMat.shininess = 0.40
                return GLBBodyMeshLoader.loadMesh(named: meshName, material: bodyMat)
            }.value
            if let loaded {
                GLBBodyMeshCache.cache[meshName] = loaded
            }
            loadedMeshState = loaded
            calibration = loaded?.calibration
            cachedScene = buildScene(loaded: loaded)
        }
    }

    var body: some View {
        Group {
            if let scene = cachedScene {
                #if canImport(UIKit)
                AxisSceneKitRepresentable(
                    scene: scene,
                    isOutdoorHighContrast: isOutdoorHighContrast,
                    spineTrafficLight: spineTrafficLight,
                    measurements: measurements,
                    calibration: calibration,
                    loadedMesh: loadedMeshState,
                    muscleFatigueMap: muscleFatigueMap,
                    onSelectMuscle: onSelectMuscle
                )
                #else
                SceneView(scene: scene, options: [.allowsCameraControl, .autoenablesDefaultLighting])
                #endif
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear {
            if cachedScene == nil {
                loadedSex = sex
                loadMeshAsync(for: sex)
            }
        }
        .onChange(of: sex) { _, newSex in
            if newSex != loadedSex {
                loadedSex = newSex
                loadMeshAsync(for: newSex)
            }
        }
    }
}
#endif
