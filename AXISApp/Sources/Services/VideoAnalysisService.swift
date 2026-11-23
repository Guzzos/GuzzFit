import Foundation
import AVFoundation
import Observation
import AxisCore
#if canImport(UIKit)
import UIKit
#endif

public enum VideoAnalysisError: Error, Sendable, Equatable {
    case cameraUnavailable
    case configurationFailed(String)
    case invalidVideoTrack
    case frameExtractionFailed
}

public struct VideoFrameMetadata: Sendable, Equatable {
    public let nominalFrameRate: Double
    public let totalFrames: Int
    public let durationSeconds: Double
    public let millisecondsPerFrame: Double
}

private final class CaptureSessionCoordinator: NSObject, AVCaptureMetadataOutputObjectsDelegate, AVCaptureFileOutputRecordingDelegate, @unchecked Sendable {
    let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.axisfi.axis.camera.session")

    private var videoDevice: AVCaptureDevice?
    private var movieOutput: AVCaptureMovieFileOutput?
    private var metadataOutput: AVCaptureMetadataOutput?

    var onBarcodeDetected: (@Sendable (String) -> Void)?
    var onRecordingFinished: (@Sendable (Result<URL, Error>) -> Void)?

    func configureHighSpeedCapture(preferredFPS: Double) -> Result<Double, VideoAnalysisError> {
        sessionQueue.sync {
            guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
                return .failure(.cameraUnavailable)
            }

            session.beginConfiguration()
            defer { session.commitConfiguration() }
            session.sessionPreset = .inputPriority

            for input in session.inputs {
                session.removeInput(input)
            }
            for output in session.outputs {
                session.removeOutput(output)
            }

            do {
                let input = try AVCaptureDeviceInput(device: device)
                guard session.canAddInput(input) else {
                    return .failure(.configurationFailed("No se pudo agregar entrada de video."))
                }
                session.addInput(input)

                let movie = AVCaptureMovieFileOutput()
                guard session.canAddOutput(movie) else {
                    return .failure(.configurationFailed("No se pudo agregar salida de grabación."))
                }
                session.addOutput(movie)

                let targetFPS = try selectBestHighSpeedFormat(for: device, targetFPS: preferredFPS)
                let timescale = CMTimeScale(max(60, Int32(targetFPS.rounded())))
                let frameDuration = CMTime(value: 1, timescale: timescale)

                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                device.activeVideoMinFrameDuration = frameDuration
                device.activeVideoMaxFrameDuration = frameDuration

                self.videoDevice = device
                self.movieOutput = movie
                self.metadataOutput = nil
                return .success(targetFPS)
            } catch {
                return .failure(.configurationFailed(error.localizedDescription))
            }
        }
    }

    private func selectBestHighSpeedFormat(for device: AVCaptureDevice, targetFPS: Double) throws -> Double {
        let candidates = device.formats.compactMap { format -> (AVCaptureDevice.Format, Double, Int32)? in
            let maxRate = format.videoSupportedFrameRateRanges.map(\.maxFrameRate).max() ?? 0.0
            let dims = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
            guard maxRate >= 120.0 else { return nil }
            return (format, maxRate, dims.width * dims.height)
        }

        // Prefer 240 fps format first, otherwise highest >= 120 fps fallback.
        if let best240 = candidates
            .filter({ $0.1 >= targetFPS })
            .sorted(by: { $0.2 > $1.2 })
            .first {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }
            device.activeFormat = best240.0
            return min(targetFPS, best240.1)
        }

        if let fallback120 = candidates.sorted(by: { ($0.1, $0.2) > ($1.1, $1.2) }).first {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }
            device.activeFormat = fallback120.0
            return fallback120.1
        }

        return 60.0
    }

    func configureBarcodeScanner() -> Result<Void, VideoAnalysisError> {
        sessionQueue.sync {
            guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
                return .failure(.cameraUnavailable)
            }

            session.beginConfiguration()
            defer { session.commitConfiguration() }
            session.sessionPreset = .high

            for input in session.inputs {
                session.removeInput(input)
            }
            for output in session.outputs {
                session.removeOutput(output)
            }

            do {
                let input = try AVCaptureDeviceInput(device: device)
                guard session.canAddInput(input) else {
                    return .failure(.configurationFailed("No se pudo agregar cámara al escáner."))
                }
                session.addInput(input)

                let metadata = AVCaptureMetadataOutput()
                guard session.canAddOutput(metadata) else {
                    return .failure(.configurationFailed("No se pudo agregar AVCaptureMetadataOutput."))
                }
                session.addOutput(metadata)
                metadata.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
                let desiredTypes: [AVMetadataObject.ObjectType] = [.ean13, .ean8, .upce]
                metadata.metadataObjectTypes = desiredTypes.filter {
                    metadata.availableMetadataObjectTypes.contains($0)
                }

                self.videoDevice = device
                self.metadataOutput = metadata
                self.movieOutput = nil
                return .success(())
            } catch {
                return .failure(.configurationFailed(error.localizedDescription))
            }
        }
    }

    func setMacroZoomFactor(_ factor: CGFloat) -> Result<CGFloat, VideoAnalysisError> {
        sessionQueue.sync {
            guard let device = videoDevice else {
                return .failure(.cameraUnavailable)
            }
            let clamped = min(max(1.0, factor), min(2.0, device.activeFormat.videoMaxZoomFactor))
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                device.videoZoomFactor = clamped
                return .success(clamped)
            } catch {
                return .failure(.configurationFailed(error.localizedDescription))
            }
        }
    }

    func toggleTorch(_ enabled: Bool) -> Result<Bool, VideoAnalysisError> {
        sessionQueue.sync {
            guard let device = videoDevice, device.hasTorch else {
                return .success(false)
            }
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                device.torchMode = enabled ? .on : .off
                return .success(enabled)
            } catch {
                return .failure(.configurationFailed(error.localizedDescription))
            }
        }
    }

    func startSession() {
        sessionQueue.async {
            if !self.session.isRunning {
                self.session.startRunning()
            }
        }
    }

    func stopSession() {
        sessionQueue.async {
            if let device = self.videoDevice, device.hasTorch, device.torchMode != .off {
                do {
                    try device.lockForConfiguration()
                    device.torchMode = .off
                    device.unlockForConfiguration()
                } catch {
                    // Best-effort torch off during session teardown
                }
            }
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    func startRecording(to outputURL: URL) -> Bool {
        sessionQueue.sync {
            guard let movieOutput, !movieOutput.isRecording else { return false }
            movieOutput.startRecording(to: outputURL, recordingDelegate: self)
            return true
        }
    }

    func stopRecording() -> Bool {
        sessionQueue.sync {
            guard let movieOutput, movieOutput.isRecording else { return false }
            movieOutput.stopRecording()
            return true
        }
    }

    func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        guard let readable = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let code = readable.stringValue else {
            return
        }
        onBarcodeDetected?(code)
    }

    func fileOutput(
        _ output: AVCaptureFileOutput,
        didFinishRecordingTo outputFileURL: URL,
        from connections: [AVCaptureConnection],
        error: Error?
    ) {
        if let error {
            onRecordingFinished?(.failure(error))
        } else {
            onRecordingFinished?(.success(outputFileURL))
        }
    }
}

/// Dual-mode `AVFoundation` service:
/// 1. `240 fps` high-speed capture (`MyJump 2` / `MySprint`) with `120 fps` fallback and frame-exact scrubber (`CMTime`).
/// 2. Live `EAN-13` / `EAN-8` barcode scanner with `1.0x/1.5x/2.0x` macro zoom and torch control.
@MainActor
@Observable
public final class VideoAnalysisService: NSObject {
    public private(set) var isSessionRunning: Bool = false
    public private(set) var isRecording: Bool = false
    public private(set) var activeCaptureFPS: Double = 240.0
    public private(set) var currentZoomFactor: CGFloat = 1.0
    public private(set) var isTorchEnabled: Bool = false
    public private(set) var lastScannedBarcode: String?
    public private(set) var lastErrorMessage: String?

    public var onBarcodeDetected: (@MainActor @Sendable (String) -> Void)?
    public var onRecordingFinished: (@MainActor @Sendable (URL) -> Void)?

    private let coordinator = CaptureSessionCoordinator()

    nonisolated public var captureSession: AVCaptureSession {
        coordinator.session
    }

    public override init() {
        super.init()
        coordinator.onBarcodeDetected = { [weak self] code in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.lastScannedBarcode = code
                self.onBarcodeDetected?(code)
            }
        }
        coordinator.onRecordingFinished = { [weak self] result in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isRecording = false
                switch result {
                case let .success(outputURL):
                    self.onRecordingFinished?(outputURL)
                case let .failure(error):
                    self.lastErrorMessage = error.localizedDescription
                }
            }
        }
    }

    // MARK: - 240 fps Capture Configuration (with 120 fps & Unavailable Fallback)

    public func configureHighSpeedCapture(preferredFPS: Double = 240.0) -> Result<Double, VideoAnalysisError> {
        let result = coordinator.configureHighSpeedCapture(preferredFPS: preferredFPS)
        switch result {
        case let .success(fps):
            activeCaptureFPS = fps
            lastErrorMessage = nil
        case let .failure(err):
            switch err {
            case .cameraUnavailable:
                lastErrorMessage = "Cámara trasera no disponible; podés importar un video a 240 fps desde Fotos."
            case let .configurationFailed(msg):
                lastErrorMessage = msg
            case .invalidVideoTrack, .frameExtractionFailed:
                lastErrorMessage = "Error configurando captura de video."
            }
        }
        return result
    }

    // MARK: - Barcode Scanner (`EAN-13`, `EAN-8`, `UPC-E`)

    public func configureBarcodeScanner() -> Result<Void, VideoAnalysisError> {
        let result = coordinator.configureBarcodeScanner()
        switch result {
        case .success:
            lastErrorMessage = nil
        case let .failure(err):
            switch err {
            case .cameraUnavailable:
                lastErrorMessage = "Cámara trasera no disponible para lector de código de barras."
            case let .configurationFailed(msg):
                lastErrorMessage = msg
            case .invalidVideoTrack, .frameExtractionFailed:
                lastErrorMessage = "Error configurando escáner de códigos."
            }
        }
        return result
    }

    public func setMacroZoomFactor(_ factor: CGFloat) {
        switch coordinator.setMacroZoomFactor(factor) {
        case let .success(clamped):
            currentZoomFactor = clamped
        case let .failure(err):
            if case let .configurationFailed(msg) = err {
                lastErrorMessage = msg
            }
        }
    }

    public func toggleTorch(_ enabled: Bool) {
        switch coordinator.toggleTorch(enabled) {
        case let .success(state):
            isTorchEnabled = state
        case let .failure(err):
            if case let .configurationFailed(msg) = err {
                lastErrorMessage = msg
            }
        }
    }

    public func startSession() {
        guard !isSessionRunning else { return }
        coordinator.startSession()
        isSessionRunning = true
    }

    public func stopSession() {
        coordinator.stopSession()
        isSessionRunning = false
        isTorchEnabled = false
    }

    public func startRecordingToTemporaryFile() {
        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("axis_240fps_\(UUID().uuidString).mov")
        if coordinator.startRecording(to: outputURL) {
            isRecording = true
        }
    }

    public func stopRecording() {
        if coordinator.stopRecording() {
            isRecording = false
        }
    }

    // MARK: - Offline Video Frame Scrubbing & AxisCore Integration

    nonisolated public static func inspectVideoMetadata(at url: URL) async throws -> VideoFrameMetadata {
        let asset = AVURLAsset(url: url)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        guard let track = tracks.first else {
            throw VideoAnalysisError.invalidVideoTrack
        }
        let nominalRate = Double(try await track.load(.nominalFrameRate))
        let duration = try await asset.load(.duration)
        let durationSeconds = CMTimeGetSeconds(duration)
        let fps = nominalRate > 0 ? nominalRate : 240.0
        let totalFrames = max(1, Int((durationSeconds * fps).rounded()))
        return VideoFrameMetadata(
            nominalFrameRate: fps,
            totalFrames: totalFrames,
            durationSeconds: durationSeconds,
            millisecondsPerFrame: 1000.0 / fps
        )
    }

    #if canImport(UIKit)
    nonisolated public static func extractExactFrameImage(
        from url: URL,
        frameIndex: Int,
        fps: Double
    ) async throws -> UIImage {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero

        let timescale = CMTimeScale(max(60, Int32(fps.rounded())))
        let time = CMTime(value: CMTimeValue(max(0, frameIndex)), timescale: timescale)
        let cgImage = try await withCheckedThrowingContinuation { (cont: CheckedContinuation<CGImage, Error>) in
            generator.generateCGImagesAsynchronously(forTimes: [NSValue(time: time)]) { _, image, _, result, error in
                if let image, result == .succeeded {
                    cont.resume(returning: image)
                } else {
                    cont.resume(throwing: error ?? VideoAnalysisError.frameExtractionFailed)
                }
            }
        }
        return UIImage(cgImage: cgImage)
    }
    #endif

    nonisolated public static func evaluate240fpsJump(
        takeoffFrame: Int,
        landingFrame: Int,
        extendedLandingConfirmed: Bool,
        fps: Double = 240.0
    ) -> Jump240FPSResult {
        JumpPowerEngine.compute240fpsJump(
            takeoffFrame: takeoffFrame,
            landingFrame: landingFrame,
            extendedLandingConfirmed: extendedLandingConfirmed,
            fps: fps
        )
    }

    nonisolated public static func evaluate240fpsSprint(
        distanceMeters: Double,
        startFrame: Int,
        endFrame: Int,
        fps: Double = 240.0
    ) -> Sprint240FPSResult {
        SpeedEngine.compute240fpsSprint(
            distanceMeters: distanceMeters,
            startFrame: startFrame,
            endFrame: endFrame,
            fps: fps
        )
    }
}
