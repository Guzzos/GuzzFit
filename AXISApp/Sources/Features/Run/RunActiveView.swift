import SwiftUI
import AxisCore
#if canImport(MapKit)
import MapKit
#endif
#if canImport(PhotosUI)
import PhotosUI
#endif
#if canImport(UIKit)
import UIKit
#endif

/// Outdoor High-Contrast active Cardio cockpit (`Correr` · `Caminar` · `Bici`),
/// live moving clock, Mercator proportional offline route `Canvas`, manual pause + auto-pause,
/// touch lock, Low Power Mode alert, `< 165 spm` cadence warning (running only),
/// and full post-workout Map/Photo + GPX export studio (`CardioSummaryExportView`).
public struct RunActiveView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.axisPalette) private var envPalette
    @Environment(\.axisLayout) private var layout
    @Environment(AppContainer.self) private var container
    @Environment(DailyStore.self) private var dailyStore
    @Environment(ActiveRunStore.self) private var activeRunStore
    @Environment(SettingsStore.self) private var settingsStore

    @State private var localOutdoorOverride: Bool = true
    @State private var finishedRecord: CardioSessionRecord?

    public init() {}

    private var activePalette: AxisPalette {
        (localOutdoorOverride || settingsStore.isOutdoorHighContrast) ? .outdoorHighContrast : envPalette
    }

    private var isCadenceLow: Bool {
        guard activeRunStore.activityKind == .running else { return false }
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

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: layout.cardSpacing) {
                    if let record = finishedRecord {
                        CardioSummaryExportView(record: record) {
                            activeRunStore.resetFinishedRun()
                            dismiss()
                        }
                    } else {
                        liveCardioContent
                    }
                }
                .padding(.horizontal, layout.horizontalPadding)
                .padding(.vertical, 10)
            }
            .background(activePalette.canvas)
            .environment(\.axisPalette, activePalette)
            .navigationTitle("Cardio · \(activeRunStore.activityKind.displayName)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if finishedRecord == nil {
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
    private var liveCardioContent: some View {
        if activeRunStore.gpsSignalQuality == .denied {
            AxisCard {
                HStack(spacing: 10) {
                    Image(systemName: "location.slash.fill")
                        .foregroundStyle(activePalette.trafficRed)
                    Text("Sin permiso de ubicación. Habilitá 'Siempre' o 'Al usar la app' en Ajustes → Guzzfit.")
                        .font(AxisTypography.caption)
                        .foregroundStyle(activePalette.textPrimary)
                }
            }
        }

        if activeRunStore.startedAtDate != nil && activeRunStore.acceptedPointsCount > 0 {
            AxisPillBadge(
                "\(activeRunStore.gpsSignalQuality.rawValue) · \(activeRunStore.acceptedPointsCount) pts",
                systemImage: "location.fill",
                tint: activeRunStore.gpsSignalQuality == .weak ? activePalette.trafficYellow : activePalette.trafficGreen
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

        // Hero high-contrast outdoor telemetry + live moving clock
        AxisCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    AxisMetricReadout(
                        label: "Distancia",
                        value: String(format: "%.2f", activeRunStore.distanceKm),
                        unit: "km",
                        formula: FormulaCatalog.minettiRunning,
                        isHero: true
                    )
                    Spacer()
                    TimelineView(.periodic(from: .now, by: 1.0)) { _ in
                        let sec = container.locationRunService.currentMovingSeconds
                        VStack(alignment: .trailing, spacing: 3) {
                            Text("Tiempo en mov.")
                                .font(AxisTypography.caption)
                                .foregroundStyle(activePalette.textSecondary)
                            Text(Self.formatDuration(sec))
                                .font(.title2.weight(.black).monospacedDigit())
                                .foregroundStyle(activePalette.textPrimary)
                            Text(activeRunStore.isManuallyPaused ? "PAUSADO" : (activeRunStore.isPausedByMotion ? "AUTO-PAUSA" : "ACTIVO"))
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(activeRunStore.isPausedByMotion ? activePalette.trafficYellow : activePalette.trafficGreen)
                        }
                    }
                }

                HStack(spacing: 14) {
                    if activeRunStore.activityKind.usesSpeedKmhPrimary {
                        AxisMetricReadout(
                            label: "Velocidad",
                            value: String(format: "%.1f", activeRunStore.currentSpeedKmh),
                            unit: "km/h"
                        )
                        AxisMetricReadout(
                            label: "Vel. Máx",
                            value: String(format: "%.1f", activeRunStore.maxSpeedKmh),
                            unit: "km/h"
                        )
                    } else {
                        AxisMetricReadout(
                            label: "Ritmo",
                            value: Self.formattedPace(activeRunStore.currentPaceSecPerKm),
                            unit: "/km"
                        )
                        AxisMetricReadout(
                            label: "Cadencia",
                            value: activeRunStore.currentCadenceSpm.map { "\(Int($0.rounded()))" } ?? "—",
                            unit: "spm"
                        )
                    }
                    AxisMetricReadout(
                        label: "Desnivel +",
                        value: String(format: "%.0f", activeRunStore.elevationGainM),
                        unit: "m"
                    )
                }

                // Live Mercator proportional route trace
                CardioRouteCanvas(
                    segments: activeRunStore.routeSegments,
                    lineColor: activePalette.accent,
                    showLiveEndpoint: true
                )
                .frame(height: 120)
                .background(activePalette.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }

        // Surface & heel-lift tracking (for running/walking)
        if activeRunStore.activityKind != .cycling {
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
        }

        // Pause / Resume, Touch Lock & Finish controls
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                if activeRunStore.isTouchLocked {
                    AxisPillBadge("Bloqueo táctil activo (mantené presionado para desbloquear)", systemImage: "lock.fill", tint: activePalette.trafficYellow)
                    Text("Desbloquear (mantener 1.0 s)")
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
                    HStack(spacing: 8) {
                        Button {
                            if activeRunStore.isManuallyPaused {
                                container.locationRunService.resumeManually()
                            } else {
                                container.locationRunService.pauseManually()
                            }
                        } label: {
                            Label(
                                activeRunStore.isManuallyPaused ? "Reanudar" : "Pausar",
                                systemImage: activeRunStore.isManuallyPaused ? "play.fill" : "pause.fill"
                            )
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 48)
                        }
                        .buttonStyle(.bordered)

                        Button {
                            activeRunStore.isTouchLocked = true
                        } label: {
                            Image(systemName: "lock.fill")
                                .frame(width: 48, height: 48)
                        }
                        .buttonStyle(.bordered)
                    }

                    AxisPrimaryButton("Finalizar \(activeRunStore.activityKind.displayName)", systemImage: "stop.fill") {
                        finishRun()
                    }
                }
            }
        }
    }

    private func finishRun() {
        let activity = activeRunStore.activityKind
        let segments = container.locationRunService.routeSegments.filter { !$0.isEmpty }
        let distKm = activeRunStore.distanceKm
        let movSec = container.locationRunService.currentMovingSeconds
        let elapSec = container.locationRunService.currentElapsedSeconds
        let gainM = container.locationRunService.cumulativeElevationGainM
        let lossM = container.locationRunService.cumulativeElevationLossM
        let maxKmh = activeRunStore.maxSpeedKmh
        let cadence = activeRunStore.currentCadenceSpm

        _ = container.locationRunService.stopRun()
        container.motionPedometerService.stopActiveRunTelemetry()

        let kcal = container.motionPedometerService.computeCardioKcal(
            activity: activity,
            massKg: dailyStore.snapshot.massKg,
            distanceKm: distKm,
            movingSeconds: movSec,
            elevationGainM: gainM,
            elevationLossM: lossM
        )
        let splits = CardioEngine.computeKilometerSplits(segments: segments)
        let avgSpeedKmh = movSec > 0 ? (distKm / (movSec / 3600.0)) : 0.0
        let avgPace = distKm > 0.05 ? (movSec / distKm) : nil
        let now = Date()

        let record = CardioSessionRecord(
            id: activeRunStore.sessionId ?? UUID().uuidString,
            logicalDate: dailyStore.logicalDate,
            startedAtMs: Int64((activeRunStore.startedAtDate ?? now).timeIntervalSince1970 * 1000.0),
            finishedAtMs: Int64(now.timeIntervalSince1970 * 1000.0),
            activity: activity,
            distanceKm: distKm,
            movingSeconds: movSec,
            elapsedSeconds: elapSec,
            avgPaceSecPerKm: avgPace,
            avgSpeedKmh: avgSpeedKmh,
            maxSpeedKmh: maxKmh,
            elevationGainM: gainM,
            elevationLossM: lossM,
            caloriesKcal: kcal,
            avgCadenceSpm: cadence,
            surface: activeRunStore.surface,
            heelLiftWorn: activeRunStore.heelLiftWorn,
            splits: splits,
            routeSegments: segments
        )
        dailyStore.saveCardioSession(record, now: now)

        Task {
            await container.notificationService.scheduleDelayed24hSpineCheckIn()
        }

        finishedRecord = record
        activeRunStore.isRunning = false
    }

    static func formattedPace(_ secPerKm: Double?) -> String {
        guard let secPerKm, secPerKm.isFinite, secPerKm > 0, secPerKm < 3600 else { return "--:--" }
        let total = Int(secPerKm.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    static func formatDuration(_ seconds: Double) -> String {
        let s = max(0, Int(seconds.rounded()))
        let hrs = s / 3600
        let mins = (s % 3600) / 60
        let secs = s % 60
        if hrs > 0 {
            return String(format: "%d:%02d:%02d", hrs, mins, secs)
        }
        return String(format: "%02d:%02d", mins, secs)
    }
}

/// Mercator-corrected proportional route trace (`cos(midLat)` aspect ratio) supporting multi-segment pauses.
public struct CardioRouteCanvas: View {
    public let segments: [[RunGPSPoint]]
    public let lineColor: Color
    public let showLiveEndpoint: Bool

    public init(segments: [[RunGPSPoint]], lineColor: Color = .blue, showLiveEndpoint: Bool = false) {
        self.segments = segments
        self.lineColor = lineColor
        self.showLiveEndpoint = showLiveEndpoint
    }

    public var body: some View {
        Canvas { context, size in
            let allPts = segments.flatMap { $0 }
            guard allPts.count >= 2 else { return }

            let midLatRad = ((allPts.map(\.lat).min() ?? 0) + (allPts.map(\.lat).max() ?? 0)) * 0.5 * .pi / 180.0
            let lonScale = max(0.2, cos(midLatRad))

            let xs = allPts.map { $0.lon * lonScale }
            let ys = allPts.map(\.lat)
            let minX = xs.min() ?? 0, maxX = xs.max() ?? 1
            let minY = ys.min() ?? 0, maxY = ys.max() ?? 1
            let spanX = max(1e-6, maxX - minX)
            let spanY = max(1e-6, maxY - minY)

            let pad: CGFloat = 14
            let drawW = max(10, size.width - pad * 2)
            let drawH = max(10, size.height - pad * 2)
            let scale = min(drawW / CGFloat(spanX), drawH / CGFloat(spanY))
            let offsetX = (size.width - CGFloat(spanX) * scale) * 0.5
            let offsetY = (size.height - CGFloat(spanY) * scale) * 0.5

            func project(_ pt: RunGPSPoint) -> CGPoint {
                let x = offsetX + CGFloat((pt.lon * lonScale - minX)) * scale
                let y = size.height - offsetY - CGFloat((pt.lat - minY)) * scale
                return CGPoint(x: x, y: y)
            }

            for seg in segments where seg.count >= 2 {
                var path = Path()
                for (idx, pt) in seg.enumerated() {
                    let p = project(pt)
                    if idx == 0 { path.move(to: p) } else { path.addLine(to: p) }
                }
                context.stroke(
                    path,
                    with: .color(lineColor),
                    style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round)
                )
            }

            if let start = allPts.first {
                let p = project(start)
                context.fill(Path(ellipseIn: CGRect(x: p.x - 4.5, y: p.y - 4.5, width: 9, height: 9)), with: .color(.green))
            }
            if let end = allPts.last {
                let p = project(end)
                let endColor: Color = showLiveEndpoint ? .blue : .red
                context.fill(Path(ellipseIn: CGRect(x: p.x - 4.5, y: p.y - 4.5, width: 9, height: 9)), with: .color(endColor))
            }
        }
    }
}

/// Post-Cardio Summary & Export Studio: Map / Photo Overlay / OLED poster,
/// 200 m privacy trim toggle, kilometer splits, PNG image export, and GPX 1.1 export.
public struct CardioSummaryExportView: View {
    public enum PosterStyle: String, CaseIterable, Identifiable {
        case map = "Mapa"
        case photo = "Foto + Ruta"
        case oled = "OLED"
        public var id: String { rawValue }
    }

    @Environment(\.axisPalette) private var palette
    public let record: CardioSessionRecord
    public let onClose: () -> Void

    @State private var posterStyle: PosterStyle = .map
    @State private var applyPrivacyTrim: Bool = true
    #if canImport(PhotosUI)
    @State private var selectedPhotoItem: PhotosPickerItem?
    #endif
    #if canImport(UIKit)
    @State private var backgroundUIImage: UIImage?
    @State private var exportedImageURL: URL?
    #endif
    @State private var exportedGPXURL: URL?

    public init(record: CardioSessionRecord, onClose: @escaping () -> Void) {
        self.record = record
        self.onClose = onClose
    }

    private var displayedSegments: [[RunGPSPoint]] {
        guard applyPrivacyTrim else { return record.routeSegments }
        let flat = record.routeSegments.flatMap { $0 }
        let trimmed = SpeedEngine.trimExportRoute(flat, trimMeters: 200.0)
        guard !trimmed.isEmpty else { return [] }
        let allowedTs = Set(trimmed.map(\.timestampMs))
        return record.routeSegments.compactMap { seg in
            let kept = seg.filter { allowedTs.contains($0.timestampMs) }
            return kept.isEmpty ? nil : kept
        }
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Resumen · \(record.activity.displayName)")
                    .font(AxisTypography.sectionTitle)
                    .foregroundStyle(palette.textPrimary)

                Picker("Estilo", selection: $posterStyle) {
                    ForEach(PosterStyle.allCases) { st in
                        Text(st.rawValue).tag(st)
                    }
                }
                .pickerStyle(.segmented)

                #if canImport(PhotosUI)
                if posterStyle == .photo {
                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        Label("Elegir foto del recorrido", systemImage: "photo.on.rectangle.angled")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .onChange(of: selectedPhotoItem) { _, newItem in
                        Task {
                            if let data = try? await newItem?.loadTransferable(type: Data.self) {
                                #if canImport(UIKit)
                                backgroundUIImage = UIImage(data: data)
                                renderExportPNG()
                                #endif
                            }
                        }
                    }
                }
                #endif

                posterCardView
                    .frame(height: 360)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(palette.hairline, lineWidth: 1))

                Toggle("Recorte de privacidad (±200 m origen/fin)", isOn: $applyPrivacyTrim)
                    .font(.caption.weight(.semibold))
                    .onChange(of: applyPrivacyTrim) { _, _ in
                        prepareExports()
                    }

                // Splits table
                if !record.splits.isEmpty {
                    AxisCard {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Parciales por km")
                                .font(AxisTypography.cardTitle)
                                .foregroundStyle(palette.textPrimary)
                            ForEach(record.splits) { sp in
                                HStack {
                                    Text("Km \(sp.id)")
                                        .font(.caption.weight(.bold).monospacedDigit())
                                    Spacer()
                                    Text(record.activity.usesSpeedKmhPrimary
                                         ? String(format: "%.1f km/h", sp.speedKmh)
                                         : "\(RunActiveView.formattedPace(sp.paceSecPerKm)) /km")
                                        .font(.caption.weight(.bold).monospacedDigit())
                                    Text(String(format: "%+.0fm", sp.elevationDeltaM))
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(palette.textSecondary)
                                        .frame(width: 48, alignment: .trailing)
                                }
                            }
                        }
                    }
                }

                HStack(spacing: 10) {
                    #if canImport(UIKit)
                    if let imgURL = exportedImageURL {
                        ShareLink(item: imgURL) {
                            Label("Exportar Imagen", systemImage: "photo.fill")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity, minHeight: 46)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    #endif
                    if let gpxURL = exportedGPXURL {
                        ShareLink(item: gpxURL) {
                            Label("Exportar GPX", systemImage: "map.fill")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity, minHeight: 46)
                        }
                        .buttonStyle(.bordered)
                    }
                }

                AxisPrimaryButton("Cerrar", systemImage: "checkmark", action: onClose)
            }
            .padding()
        }
        .background(palette.canvas)
        .onAppear { prepareExports() }
        .onChange(of: posterStyle) { _, _ in prepareExports() }
    }

    @ViewBuilder
    private var posterCardView: some View {
        ZStack(alignment: .bottomLeading) {
            Group {
                switch posterStyle {
                case .map:
                    #if canImport(MapKit)
                    let flat = displayedSegments.flatMap { $0 }
                    if flat.count >= 2 {
                        Map {
                            ForEach(Array(displayedSegments.enumerated()), id: \.offset) { _, seg in
                                MapPolyline(coordinates: seg.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) })
                                    .stroke(Color.blue, lineWidth: 4)
                            }
                        }
                    } else {
                        CardioRouteCanvas(segments: displayedSegments, lineColor: .blue)
                            .background(Color(white: 0.08))
                    }
                    #else
                    CardioRouteCanvas(segments: displayedSegments, lineColor: .blue)
                        .background(Color(white: 0.08))
                    #endif

                case .photo:
                    #if canImport(UIKit)
                    if let img = backgroundUIImage {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Color(white: 0.12)
                    }
                    #else
                    Color(white: 0.12)
                    #endif

                case .oled:
                    Color(red: 0.015, green: 0.02, blue: 0.035)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if posterStyle != .map {
                CardioRouteCanvas(segments: displayedSegments, lineColor: .green)
                    .padding(24)
                    .padding(.bottom, 76)
            }

            // Top-right Formula 1 Circuit Telemetry Inset
            F1CircuitOverlayCard(
                segments: displayedSegments.isEmpty ? record.routeSegments : displayedSegments,
                distanceKm: record.distanceKm,
                elevationGainM: record.elevationGainM
            )
            .frame(width: 146, height: 138)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            .padding(14)

            LinearGradient(
                colors: [Color.black.opacity(0.0), Color.black.opacity(0.84)],
                startPoint: .center,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("GUZZFIT · \(record.activity.displayName.uppercased())")
                        .font(.caption.weight(.black))
                        .tracking(1.1)
                        .foregroundStyle(Color.green)
                    Spacer()
                    Text(record.logicalDate)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(Color.white.opacity(0.75))
                }
                HStack(spacing: 14) {
                    posterStat("Distancia", String(format: "%.2f km", record.distanceKm))
                    posterStat("Tiempo", RunActiveView.formatDuration(record.movingSeconds))
                    posterStat(
                        record.activity.usesSpeedKmhPrimary ? "Velocidad" : "Ritmo",
                        record.activity.usesSpeedKmhPrimary
                        ? String(format: "%.1f km/h", record.avgSpeedKmh)
                        : "\(RunActiveView.formattedPace(record.avgPaceSecPerKm)) /km"
                    )
                    posterStat("Desnivel", String(format: "+%.0fm", record.elevationGainM))
                }
            }
            .padding(16)
        }
    }

    private func posterStat(_ label: String, _ val: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(.caption2).foregroundStyle(Color.white.opacity(0.72))
            Text(val).font(.subheadline.weight(.black).monospacedDigit()).foregroundStyle(Color.white)
        }
    }

    private func prepareExports() {
        let gpx = CardioEngine.exportGPX(session: record, privacyTrimMeters: applyPrivacyTrim ? 200.0 : 0.0)
        let gpxURL = FileManager.default.temporaryDirectory.appendingPathComponent("guzzfit_\(record.id).gpx")
        try? gpx.write(to: gpxURL, atomically: true, encoding: .utf8)
        exportedGPXURL = gpxURL
        #if canImport(UIKit)
        renderExportPNG()
        #endif
    }

    #if canImport(UIKit)
    private func renderExportPNG() {
        let renderer = ImageRenderer(content: posterCardView.frame(width: 540, height: 675))
        renderer.scale = 2.0 // 1080 x 1350
        if let uiImg = renderer.uiImage, let data = uiImg.pngData() {
            let imgURL = FileManager.default.temporaryDirectory.appendingPathComponent("guzzfit_\(record.id).png")
            try? data.write(to: imgURL)
            exportedImageURL = imgURL
        }
    }
    #endif
}

/// Top-right motorsport F1 circuit silhouette card showing S1 / S2 / S3 sectors and start/finish gantry.
private struct F1CircuitOverlayCard: View {
    let segments: [[RunGPSPoint]]
    let distanceKm: Double
    let elevationGainM: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            headerRow

            Canvas { context, size in
                drawCircuit(in: &context, size: size)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            footerRow
        }
        .padding(8)
        .background(Color(red: 0.04, green: 0.06, blue: 0.11).opacity(0.88))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.18), lineWidth: 1)
        )
    }

    private var headerRow: some View {
        HStack {
            Text("CIRCUITO · F1")
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .foregroundStyle(Color.white.opacity(0.9))
            Spacer()
            HStack(spacing: 3) {
                Circle().fill(Color(red: 1.0, green: 0.23, blue: 0.36)).frame(width: 5, height: 5)
                Circle().fill(Color(red: 0.22, green: 0.74, blue: 0.97)).frame(width: 5, height: 5)
                Circle().fill(Color(red: 0.19, green: 0.82, blue: 0.35)).frame(width: 5, height: 5)
            }
        }
    }

    private var footerRow: some View {
        HStack {
            Text(String(format: "%.2f KM", distanceKm))
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(Color.white.opacity(0.82))
            Spacer()
            Text(String(format: "+%.0fM", elevationGainM))
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(Color(red: 0.19, green: 0.82, blue: 0.35))
        }
    }

    private func drawCircuit(in context: inout GraphicsContext, size: CGSize) {
        let allPts: [RunGPSPoint] = segments.flatMap { $0 }
        guard allPts.count >= 3 else { return }

        let lats: [Double] = allPts.map(\.lat)
        let minLat: Double = lats.min() ?? 0.0
        let maxLat: Double = lats.max() ?? 1.0
        let midLatRad: Double = (minLat + maxLat) * 0.5 * .pi / 180.0
        let lonScale: Double = max(0.2, cos(midLatRad))

        let xs: [Double] = allPts.map { $0.lon * lonScale }
        let minX: Double = xs.min() ?? 0.0
        let maxX: Double = xs.max() ?? 1.0
        let minY: Double = minLat
        let maxY: Double = maxLat
        let spanX: Double = max(1e-6, maxX - minX)
        let spanY: Double = max(1e-6, maxY - minY)

        let pad: CGFloat = 10.0
        let scaleX: CGFloat = (size.width - pad * 2.0) / CGFloat(spanX)
        let scaleY: CGFloat = (size.height - pad * 2.0) / CGFloat(spanY)
        let scale: CGFloat = min(scaleX, scaleY)
        let ox: CGFloat = (size.width - CGFloat(spanX) * scale) * 0.5
        let oy: CGFloat = (size.height - CGFloat(spanY) * scale) * 0.5

        func proj(_ pt: RunGPSPoint) -> CGPoint {
            let xOffset: CGFloat = CGFloat(pt.lon * lonScale - minX) * scale
            let yOffset: CGFloat = CGFloat(pt.lat - minY) * scale
            return CGPoint(x: ox + xOffset, y: size.height - oy - yOffset)
        }

        // Asphalt circuit ribbon
        var full = Path()
        for (i, pt) in allPts.enumerated() {
            let p = proj(pt)
            if i == 0 { full.move(to: p) } else { full.addLine(to: p) }
        }
        let asphaltColor = Color(red: 0.14, green: 0.18, blue: 0.27)
        let asphaltStyle = StrokeStyle(lineWidth: 6.5, lineCap: .round, lineJoin: .round)
        context.stroke(full, with: .color(asphaltColor), style: asphaltStyle)

        // 3 F1 Sectors (S1 crimson, S2 cyan, S3 green)
        let n: Int = allPts.count
        let s1End: Int = max(2, n / 3)
        let s2End: Int = max(s1End + 1, (2 * n) / 3)
        let sectorRanges: [(Range<Int>, Color)] = [
            (0..<s1End, Color(red: 1.0, green: 0.23, blue: 0.36)),
            ((s1End - 1)..<s2End, Color(red: 0.22, green: 0.74, blue: 0.97)),
            ((s2End - 1)..<n, Color(red: 0.19, green: 0.82, blue: 0.35)),
        ]
        let sectorStyle = StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round)
        for (range, color) in sectorRanges {
            var sp = Path()
            for (offset, idx) in range.enumerated() {
                let p = proj(allPts[idx])
                if offset == 0 { sp.move(to: p) } else { sp.addLine(to: p) }
            }
            context.stroke(sp, with: .color(color), style: sectorStyle)
        }

        // Start/Finish marker
        if let first = allPts.first {
            let p = proj(first)
            let rect = CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8)
            context.fill(Path(rect), with: .color(.white))
        }
    }
}
