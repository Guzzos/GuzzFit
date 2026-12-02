import SwiftUI
import UniformTypeIdentifiers
import AxisCore
#if canImport(UIKit)
import UIKit
#endif

/// `240 fps` (`4.17 ms/frame`) Athletics Lab uniting MyJump 2, Sargent Wall Test,
/// Phase 3–4 Drop Jump / Samozino F-V gates, MySprint + Audio Starter + ATP-PCr timer,
/// 10-second Finger-Tap CNS test, and Kouri FFMI / Casey Butt / WHtR anthropometry.
public struct AthleticsLabView: View {
    @Environment(\.axisPalette) private var palette
    @Environment(\.axisLayout) private var layout
    @Environment(AppContainer.self) private var container
    @Environment(DailyStore.self) private var dailyStore

    // 240 fps Video Scrubber State
    @State private var selectedVideoURL: URL?
    @State private var videoMeta: VideoFrameMetadata = VideoFrameMetadata(
        nominalFrameRate: 240.0,
        totalFrames: 480,
        durationSeconds: 2.0,
        millisecondsPerFrame: 4.17
    )
    @State private var showVideoImporter: Bool = false
    @State private var takeoffFrame: Int = 48
    @State private var landingFrame: Int = 168
    @State private var extendedLandingConfirmed: Bool = false
    @State private var jumpType: JumpType = .cmj
    @State private var pushOffHeightM: Double = 0.42
    @State private var lastSJHeightCm: Double = 34.0
    #if canImport(UIKit)
    @State private var extractedFrameImage: UIImage?
    #endif

    // Sargent Wall Test
    @State private var standingReachCm: Double = 221.0
    @State private var touchCm: Double = 262.0

    // MySprint 240 fps & ATP-PCr
    @State private var sprintDistanceM: Double = 20.0
    @State private var sprintStartFrame: Int = 30
    @State private var sprintEndFrame: Int = 780
    @State private var sprintSource: SprintSource = .video240fps
    @State private var atpEndsAtEpochMs: Int64?

    // 10s Finger-Tap CNS Test
    @State private var tapTestActive: Bool = false
    @State private var tapStartedAt: Date?
    @State private var tapTimestampsSec: [Double] = []
    @State private var fingerTapResult: FingerTapResult?

    // Anthropometry
    @State private var bodyFatMethod: BodyFatMethod = .usNavy
    @State private var bodyFatPct: Double = 14.0
    @State private var wristCm: Double = 16.5
    @State private var ankleCm: Double = 21.5
    @State private var waistCm: Double = 76.0

    public init() {}

    private var jumpAuditCMJ: JumpAuditResult {
        JumpPowerEngine.auditJumpTest(.cmj, phase: dailyStore.snapshot.phase, clearance: dailyStore.snapshot.clearance)
    }

    private var dropJumpAudit: JumpAuditResult {
        JumpPowerEngine.auditJumpTest(.dropJumpRSI, phase: dailyStore.snapshot.phase, clearance: dailyStore.snapshot.clearance)
    }

    private var samozinoFVAudit: JumpAuditResult {
        JumpPowerEngine.auditJumpTest(.samozinoFVProfile, phase: dailyStore.snapshot.phase, clearance: dailyStore.snapshot.clearance)
    }

    private var sargentAudit: JumpAuditResult {
        JumpPowerEngine.auditJumpTest(.sargent, phase: dailyStore.snapshot.phase, clearance: dailyStore.snapshot.clearance)
    }

    private var jump240Result: Jump240FPSResult {
        VideoAnalysisService.evaluate240fpsJump(
            takeoffFrame: takeoffFrame,
            landingFrame: landingFrame,
            extendedLandingConfirmed: extendedLandingConfirmed,
            fps: videoMeta.nominalFrameRate
        )
    }

    private var sargentHeightCm: Double {
        JumpPowerEngine.sargentHeight(touchCm: touchCm, standingReachCm: standingReachCm)
    }

    private var activeJumpHeightCm: Double {
        jump240Result.heightCm ?? sargentHeightCm
    }

    private var sayersResult: SayersPowerResult {
        JumpPowerEngine.sayersPower(
            heightCm: activeJumpHeightCm,
            massKg: dailyStore.snapshot.massKg,
            jumpType: jumpType
        )
    }

    private var samozinoWatts: Double {
        JumpPowerEngine.samozinoMeanPower(
            massKg: dailyStore.snapshot.massKg,
            heightM: activeJumpHeightCm / 100.0,
            pushOffHeightM: pushOffHeightM
        )
    }

    private var eurValue: Double {
        JumpPowerEngine.elasticUtilizationRatio(cmjCm: activeJumpHeightCm, sjCm: lastSJHeightCm)
    }

    private var sprintValidation: SprintMeasurementValidation {
        SpeedEngine.validateSprintMeasurement(distanceMeters: sprintDistanceM, source: sprintSource)
    }

    private var sprint240Result: Sprint240FPSResult {
        VideoAnalysisService.evaluate240fpsSprint(
            distanceMeters: sprintDistanceM,
            startFrame: sprintStartFrame,
            endFrame: sprintEndFrame,
            fps: videoMeta.nominalFrameRate
        )
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: layout.cardSpacing) {
                highSpeedVideoCard
                myJump2Card
                sargentWallCard
                phase34MedicalGatesCard
                mySprintCard
                fingerTapCNSCard
                anthropometryCard
            }
            .padding(.horizontal, layout.horizontalPadding)
            .padding(.vertical, 10)
        }
        .background(palette.canvas)
        .navigationTitle("Athletics Lab · 240 fps")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(
            isPresented: $showVideoImporter,
            allowedContentTypes: [.movie, .mpeg4Movie, .quickTimeMovie],
            allowsMultipleSelection: false
        ) { result in
            handleImportedVideo(result)
        }
        .onAppear {
            container.videoAnalysisService.onRecordingFinished = { url in
                Task { await loadVideoMetadata(from: url) }
            }
        }
    }

    private var highSpeedVideoCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Video Alta Velocidad (240 fps · 4.17 ms/frame)")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    AxisPillBadge(String(format: "%.0f fps", videoMeta.nominalFrameRate), systemImage: "video.fill")
                }

                #if canImport(UIKit)
                if let extractedFrameImage {
                    Image(uiImage: extractedFrameImage)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 160)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                #endif

                HStack(spacing: 8) {
                    Button {
                        _ = container.videoAnalysisService.configureHighSpeedCapture(preferredFPS: 240.0)
                        container.videoAnalysisService.startSession()
                        if container.videoAnalysisService.isRecording {
                            container.videoAnalysisService.stopRecording()
                        } else {
                            container.videoAnalysisService.startRecordingToTemporaryFile()
                        }
                    } label: {
                        Label(
                            container.videoAnalysisService.isRecording ? "Detener 240 fps" : "Grabar 240 fps",
                            systemImage: container.videoAnalysisService.isRecording ? "stop.circle.fill" : "record.circle"
                        )
                        .font(.caption.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(container.videoAnalysisService.isRecording ? palette.trafficRed : palette.accent)

                    Button {
                        showVideoImporter = true
                    } label: {
                        Label("Importar Video", systemImage: "folder.badge.plus")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                }

                if let err = container.videoAnalysisService.lastErrorMessage {
                    Text(err)
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.trafficYellow)
                }
            }
        }
    }

    private var myJump2Card: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("MyJump 2 · Vuelo 240 fps")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    AxisPillBadge(
                        jumpAuditCMJ.allowed ? "Habilitado" : "Fase 1: Referencia",
                        systemImage: jumpAuditCMJ.allowed ? "checkmark.shield" : "lock.fill",
                        tint: jumpAuditCMJ.allowed ? palette.trafficGreen : palette.trafficYellow
                    )
                }

                Text(jumpAuditCMJ.reason)
                    .font(AxisTypography.caption)
                    .foregroundStyle(jumpAuditCMJ.allowed ? palette.trafficGreen : palette.trafficYellow)

                Toggle("Aterrizaje con rodillas y tobillos extendidos confirmado", isOn: $extendedLandingConfirmed)
                    .tint(palette.trafficGreen)

                Stepper("Frame despegue: \(takeoffFrame)", value: $takeoffFrame, in: 0...max(1, videoMeta.totalFrames - 1))
                    .onChange(of: takeoffFrame) { _, newVal in refreshExtractedFrame(frameIndex: newVal) }
                Stepper("Frame aterrizaje: \(landingFrame)", value: $landingFrame, in: 0...max(1, videoMeta.totalFrames - 1))
                    .onChange(of: landingFrame) { _, newVal in refreshExtractedFrame(frameIndex: newVal) }

                Picker("Tipo de salto", selection: $jumpType) {
                    Text("CMJ").tag(JumpType.cmj)
                    Text("SJ").tag(JumpType.sj)
                }
                .pickerStyle(.segmented)

                if let height = jump240Result.heightCm, let flight = jump240Result.flightTimeSeconds {
                    HStack(spacing: 14) {
                        AxisMetricReadout(
                            label: "Altura 240 fps",
                            value: String(format: "%.1f", height),
                            unit: "cm"
                        )
                        AxisMetricReadout(
                            label: "Sayers (±300 W)",
                            value: String(format: "%.0f", sayersResult.watts),
                            unit: "W",
                            formula: FormulaCatalog.sayersJump
                        )
                        AxisMetricReadout(
                            label: "Samozino P̄",
                            value: String(format: "%.0f", samozinoWatts),
                            unit: "W",
                            formula: FormulaCatalog.samozinoJump
                        )
                    }
                    Text(String(format: "Tiempo de vuelo: %.3f s · EUR (CMJ/SJ): %.2f", flight, eurValue))
                        .font(AxisTypography.caption.monospacedDigit())
                        .foregroundStyle(palette.textSecondary)
                } else if let reason = jump240Result.reason {
                    Text(reason)
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.trafficYellow)
                }
            }
        }
    }

    private var sargentWallCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Test de Sargent en Pared")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    AxisPillBadge("Habilitado Fase 1", systemImage: "checkmark.circle.fill", tint: palette.trafficGreen)
                }

                Text(sargentAudit.reason)
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)

                Stepper(value: $standingReachCm, in: 160...280, step: 0.5) {
                    Text(String(format: "Alcance de pie: %.1f cm", standingReachCm))
                        .monospacedDigit()
                }
                Stepper(value: $touchCm, in: 180...360, step: 0.5) {
                    Text(String(format: "Marca salto: %.1f cm", touchCm))
                        .monospacedDigit()
                }

                AxisMetricReadout(
                    label: "Salto Sargent",
                    value: String(format: "%.1f", sargentHeightCm),
                    unit: "cm",
                    formula: FormulaCatalog.sayersJump
                )
            }
        }
    }

    private var phase34MedicalGatesCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Compuertas Médicas Fase 3–4 (Drop Jump / Perfil F-V)")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                HStack {
                    Label("Drop Jump / RSI", systemImage: dropJumpAudit.allowed ? "checkmark.circle.fill" : "lock.fill")
                        .foregroundStyle(dropJumpAudit.allowed ? palette.trafficGreen : palette.trafficRed)
                    Spacer()
                    Text(dropJumpAudit.allowed ? "Habilitado" : "Bloqueado Fase 3–4")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(dropJumpAudit.allowed ? palette.trafficGreen : palette.trafficRed)
                }

                HStack {
                    Label("Perfil F-V Samozino", systemImage: samozinoFVAudit.allowed ? "checkmark.circle.fill" : "lock.fill")
                        .foregroundStyle(samozinoFVAudit.allowed ? palette.trafficGreen : palette.trafficRed)
                    Spacer()
                    Text(samozinoFVAudit.allowed ? "Habilitado" : "Bloqueado Fase 3–4")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(samozinoFVAudit.allowed ? palette.trafficGreen : palette.trafficRed)
                }

                Text(dropJumpAudit.reason)
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)
            }
        }
    }

    private var mySprintCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("MySprint · Cronometría 240 fps & Starter")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                Picker("Fuente de medición", selection: $sprintSource) {
                    Text("Video 240 fps").tag(SprintSource.video240fps)
                    Text("GPS (≥100 m)").tag(SprintSource.gps)
                    Text("Cronómetro (≥40 m)").tag(SprintSource.manualStopwatch)
                }
                .pickerStyle(.segmented)

                Picker("Distancia", selection: $sprintDistanceM) {
                    Text("10 m").tag(10.0)
                    Text("20 m").tag(20.0)
                    Text("30 m").tag(30.0)
                    Text("40 m").tag(40.0)
                }
                .pickerStyle(.segmented)

                if !sprintValidation.allowed {
                    Text(sprintValidation.reason)
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.trafficRed)
                }

                Stepper("Frame inicio: \(sprintStartFrame)", value: $sprintStartFrame, in: 0...2000)
                Stepper("Frame cruce: \(sprintEndFrame)", value: $sprintEndFrame, in: 1...4000)

                if sprintValidation.allowed && sprint240Result.isValid {
                    HStack(spacing: 16) {
                        AxisMetricReadout(
                            label: "Tiempo 240 fps",
                            value: String(format: "%.3f", sprint240Result.timeSeconds),
                            unit: "s"
                        )
                        AxisMetricReadout(
                            label: "Velocidad",
                            value: String(format: "%.2f", sprint240Result.velocityMps),
                            unit: "m/s"
                        )
                        AxisMetricReadout(
                            label: "Km/h",
                            value: String(format: "%.1f", sprint240Result.speedKmh),
                            unit: "km/h"
                        )
                    }
                }

                HStack(spacing: 8) {
                    Button {
                        container.audioCoachService.playSprintStarterSequence()
                    } label: {
                        Label("Audio Starter", systemImage: "speaker.wave.2.fill")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        let nowMs = Int64(Date().timeIntervalSince1970 * 1000.0)
                        atpEndsAtEpochMs = nowMs + 240_000 // 4 min ATP-PCr neural recovery
                        Task {
                            await container.notificationService.scheduleRestTimerNotification(
                                identifier: NotificationService.Identifier.atpPcrTimer,
                                title: "ATP-PCr recuperado (4 min)",
                                body: "Listo para la siguiente pasada de velocidad.",
                                afterSeconds: 240
                            )
                        }
                    } label: {
                        Label("Timer ATP-PCr 4 min", systemImage: "timer")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                }

                if let atpEnds = atpEndsAtEpochMs {
                    TimelineView(.periodic(from: .now, by: 1.0)) { ctx in
                        let nowMs = Int64(ctx.date.timeIntervalSince1970 * 1000.0)
                        let rem = max(0, Int((atpEnds - nowMs) / 1000))
                        Text(String(format: "Recuperación neural ATP-PCr: %02d:%02d", rem / 60, rem % 60))
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(palette.accent)
                    }
                }
            }
        }
    }

    private var fingerTapCNSCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Test SNC Finger-Tap (10 s)")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                TimelineView(.periodic(from: .now, by: 0.1)) { ctx in
                    let elapsed = tapStartedAt.map { ctx.date.timeIntervalSince($0) } ?? 0.0
                    let remaining = max(0.0, 10.0 - elapsed)

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(tapTestActive ? String(format: "Tiempo restante: %.1f s", remaining) : "Tocá Iniciar y tapeá lo más rápido posible durante 10 s")
                                .font(AxisTypography.caption.monospacedDigit())
                                .foregroundStyle(palette.textSecondary)
                            Spacer()
                            Text("\(tapTimestampsSec.count) taps")
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(palette.accent)
                        }

                        Button {
                            handleFingerTap(at: ctx.date)
                        } label: {
                            Text(tapTestActive ? "¡TAP! (\(tapTimestampsSec.count))" : "Iniciar Finger-Tap 10 s")
                                .font(.headline)
                                .foregroundStyle(Color.white)
                                .frame(maxWidth: .infinity, minHeight: 72)
                                .background(tapTestActive ? palette.trafficGreen : palette.accent)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }
                }

                if let res = fingerTapResult {
                    Text(String(format: "Ratio SNC: %.0f%% · CV intervalos: %.2f · Caída 2ª mitad: %.1f%%", res.cnsReadinessRatio * 100.0, res.intervalCV, res.fatigueDropOffPct))
                        .font(AxisTypography.caption.monospacedDigit())
                        .foregroundStyle(res.cnsReadinessRatio >= 0.90 ? palette.trafficGreen : palette.trafficYellow)
                }
            }
        }
    }

    private var anthropometryCard: some View {
        let ffmi = HypertrophyEngine.normalizedFFMI(
            weightKg: dailyStore.snapshot.massKg,
            heightM: dailyStore.snapshot.heightCm / 100.0,
            bodyFatPct: bodyFatPct,
            method: bodyFatMethod
        )
        let casey = HypertrophyEngine.caseyButtCeiling(
            heightCm: dailyStore.snapshot.heightCm,
            wristCm: wristCm,
            ankleCm: ankleCm,
            bodyFatPct: bodyFatPct
        )
        let whtr = HypertrophyEngine.whtr(waistCm: waistCm, heightCm: dailyStore.snapshot.heightCm)

        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Antropometría & Potencial Natural")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                Picker("Método % Grasa", selection: $bodyFatMethod) {
                    Text("US Navy (±0.9)").tag(BodyFatMethod.usNavy)
                    Text("ISAK Pliegues").tag(BodyFatMethod.isakSkinfolds)
                    Text("DEXA").tag(BodyFatMethod.dexa)
                }
                .pickerStyle(.segmented)

                Stepper(value: $bodyFatPct, in: 5...35, step: 0.5) {
                    Text(String(format: "Grasa corporal estimada: %.1f%%", bodyFatPct)).monospacedDigit()
                }
                Stepper(value: $waistCm, in: 55...130, step: 0.5) {
                    Text(String(format: "Cintura: %.1f cm", waistCm)).monospacedDigit()
                }
                Stepper(value: $wristCm, in: 13...22, step: 0.25) {
                    Text(String(format: "Muñeca: %.2f cm · Tobillo: %.2f cm", wristCm, ankleCm)).monospacedDigit()
                }

                HStack(spacing: 14) {
                    AxisMetricReadout(
                        label: "FFMI Norm (6.3)",
                        value: String(format: "%.1f ± %.1f", ffmi.ffmiNormalized, ffmi.uncertaintyBand),
                        formula: FormulaCatalog.ffmiKouri
                    )
                    AxisMetricReadout(
                        label: "Techo LBM (Casey)",
                        value: String(format: "%.1f", casey.maxLbmKg),
                        unit: "kg",
                        formula: FormulaCatalog.caseyButt
                    )
                    AxisMetricReadout(
                        label: "WHtR",
                        value: String(format: "%.2f", whtr)
                    )
                }
            }
        }
    }

    private func handleFingerTap(at now: Date) {
        if !tapTestActive {
            tapTestActive = true
            tapStartedAt = now
            tapTimestampsSec = [0.0]
            fingerTapResult = nil
            return
        }
        guard let start = tapStartedAt else { return }
        let elapsed = now.timeIntervalSince(start)
        if elapsed <= 10.0 {
            tapTimestampsSec.append(elapsed)
        } else {
            tapTestActive = false
            let evaluated = FingerTapTest.evaluate(
                tapTimestampsSec: tapTimestampsSec,
                baselineTaps: dailyStore.baselineFingerTaps
            )
            fingerTapResult = evaluated
            dailyStore.recordFingerTapResult(evaluated, now: now)
        }
    }

    private func handleImportedVideo(_ result: Result<[URL], Error>) {
        guard case let .success(urls) = result, let url = urls.first else { return }
        Task { await loadVideoMetadata(from: url) }
    }

    private func loadVideoMetadata(from url: URL) async {
        let granted = url.startAccessingSecurityScopedResource()
        defer {
            if granted { url.stopAccessingSecurityScopedResource() }
        }
        selectedVideoURL = url
        if let meta = try? await VideoAnalysisService.inspectVideoMetadata(at: url) {
            videoMeta = meta
            takeoffFrame = min(takeoffFrame, max(0, meta.totalFrames - 2))
            landingFrame = min(landingFrame, max(1, meta.totalFrames - 1))
            refreshExtractedFrame(frameIndex: takeoffFrame)
        }
    }

    private func refreshExtractedFrame(frameIndex: Int) {
        #if canImport(UIKit)
        guard let url = selectedVideoURL else { return }
        let fps = videoMeta.nominalFrameRate
        Task {
            if let img = try? await VideoAnalysisService.extractExactFrameImage(from: url, frameIndex: frameIndex, fps: fps) {
                extractedFrameImage = img
            }
        }
        #endif
    }
}
