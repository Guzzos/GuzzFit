import SwiftUI
import AxisCore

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

    @Binding public var isExpanded: Bool

    @State private var facingSide: BodyFacingSide = .front
    @State private var podiumRotationDeg: Double = 0.0
    @State private var zoomRegion: BodyRegionZoom = .todo
    @State private var overlayMode: BodyOverlayMode = .fatigue
    @State private var selectedZoneId: String?
    @State private var cachedVersion: Int = -1
    @State private var cachedMetrics: [String: BodyZoneRenderMetric] = [:]

    public static let logicalWidth: CGFloat = 320.0
    public static let logicalHeight: CGFloat = 520.0
    public static let hitRadiusPt: CGFloat = 44.0

    public init(isExpanded: Binding<Bool> = .constant(true)) {
        self._isExpanded = isExpanded
    }

    public var body: some View {
        let dataVersion = dailyStore.bodyMapDataVersion
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                headerRow

                controlsBar

                GeometryReader { geo in
                    let canvasSize = geo.size
                    ZStack(alignment: .bottom) {
                        // Subtle 3D podium base ring
                        Ellipse()
                            .stroke(
                                palette.accent.opacity(0.45),
                                style: StrokeStyle(lineWidth: 2, dash: [6, 4])
                            )
                            .frame(width: min(canvasSize.width * 0.56, 170), height: 22)
                            .padding(.bottom, 10)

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
                        .gesture(
                            DragGesture(minimumDistance: 20)
                                .onEnded { value in
                                    // Strict horizontal filter so vertical scroll is never hijacked (PM-UI-01)
                                    if abs(value.translation.width) > 1.5 * abs(value.translation.height) {
                                        rotatePodium3D()
                                    }
                                }
                        )
                        .simultaneousGesture(
                            SpatialTapGesture()
                                .onEnded { value in
                                    handleTap(at: value.location, in: canvasSize)
                                }
                        )
                    }
                    .frame(width: canvasSize.width, height: canvasSize.height)
                    .clipped()
                }
                .frame(height: isExpanded ? 340 : 165)
                .background(palette.canvas.opacity(palette.isOutdoorHighContrast ? 0.04 : 0.7))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(palette.hairline, lineWidth: 1)
                )

                selectedZoneDetailStrip
            }
        }
        .onAppear {
            recomputeMetricsIfNeeded(for: dataVersion)
        }
        .onChange(of: dataVersion) { _, newVersion in
            recomputeMetricsIfNeeded(for: newVersion)
        }
    }

    private var headerRow: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Mapa Anatómico")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)
                Text("\(BodyMapCatalog.allZones.count) zonas · \(overlayMode.rawValue)")
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer()
            Button {
                // 3D Podium rotation preserving overlayMode and zoomRegion without L/R mirroring
                rotatePodium3D()
            } label: {
                Label(
                    "↻ 360°",
                    systemImage: "rotate.3d"
                )
                .font(.caption.weight(.bold))
                .foregroundStyle(palette.accent)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(minHeight: layout.minTapTarget)
                .background(palette.surfaceElevated)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Girar podio 3D entre Frente y Espalda")

            Button {
                isExpanded.toggle()
            } label: {
                Text(isExpanded ? "Contraer" : "Expandir")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .frame(minHeight: layout.minTapTarget)
                    .background(palette.surfaceElevated)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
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

    static func == (lhs: BodyMapCanvasView, rhs: BodyMapCanvasView) -> Bool {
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
