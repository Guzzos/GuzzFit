import Foundation
import AVFoundation
import Speech
import Observation
import AxisCore

public enum AudioCoachError: Error, Sendable, Equatable {
    case microphonePermissionDenied
    case speechPermissionDenied
    case speechRecognizerUnavailable(String)
    case audioEngineFailed(String)
}

private final class WeakSpeechRequestBox: @unchecked Sendable {
    weak var request: SFSpeechAudioBufferRecognitionRequest?

    init(_ request: SFSpeechAudioBufferRecognitionRequest) {
        self.request = request
    }
}

/// Manages spoken coaching cues (km splits, `< 165 spm` cadence warning, sprint starter beep,
/// rest timer completion) with `.playback` + `[.duckOthers, .mixWithOthers]` so background music
/// ducks cleanly and restores immediately via `.notifyOthersOnDeactivation`.
/// Also provides offline Rioplatense voice dictation (`es-AR` -> `es-419` -> `es-ES`) feeding `CoachNLPEngine`.
@MainActor
@Observable
public final class AudioCoachService: NSObject {
    public private(set) var isSpeaking: Bool = false
    public private(set) var isListening: Bool = false
    public private(set) var liveTranscript: String = ""
    public private(set) var activeLocaleIdentifier: String?
    public private(set) var statusMessage: String?

    public static let preferredLocales: [String] = ["es-AR", "es-419", "es-ES"]

    private let synthesizer = AVSpeechSynthesizer()
    private var audioEngine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var speechRecognizer: SFSpeechRecognizer?
    private var starterSequenceTask: Task<Void, Never>?
    private var isStarterSequencePending: Bool = false
    private var isPlayingTone: Bool = false

    public override init() {
        super.init()
        synthesizer.delegate = self
    }

    // MARK: - Locale Fallback Chain (`es-AR` -> `es-419` -> `es-ES`)

    public static func resolveSynthesisVoice(
        preferred: [String] = preferredLocales
    ) -> AVSpeechSynthesisVoice? {
        for identifier in preferred {
            if let voice = AVSpeechSynthesisVoice(language: identifier) {
                return voice
            }
        }
        return AVSpeechSynthesisVoice(language: "es")
    }

    public static func resolveSpeechRecognizer(
        preferred: [String] = preferredLocales
    ) -> (recognizer: SFSpeechRecognizer, localeId: String)? {
        for identifier in preferred {
            let candidate = SFSpeechRecognizer(locale: Locale(identifier: identifier))
            if let candidate, candidate.isAvailable {
                return (candidate, identifier)
            }
        }
        return nil
    }

    // MARK: - Ducking Audio Session & Spoken Cues

    public func speakCue(_ text: String, rate: Float = AVSpeechUtteranceDefaultSpeechRate) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        cancelStarterSequenceIfNeeded()
        speakCueInternal(trimmed, rate: rate)
    }

    private func speakCueInternal(_ trimmed: String, rate: Float) {
        stopListeningIfNeeded()
        configurePlaybackDuckingSession(active: true)

        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = Self.resolveSynthesisVoice()
        utterance.rate = rate
        utterance.volume = 1.0
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    public func speakLowCadenceWarningIfNeeded(cadenceSpm: Double) {
        guard cadenceSpm > 0, cadenceSpm < 165.0 else { return }
        speakCue("Cadencia baja, buscá pasos más cortos sobre ciento sesenta y cinco.")
    }

    public func playSprintStarterSequence() {
        cancelStarterSequenceIfNeeded()
        isStarterSequencePending = true
        speakCueInternal("Listos", rate: AVSpeechUtteranceDefaultSpeechRate)
        starterSequenceTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard let self, !Task.isCancelled else { return }
            self.isStarterSequencePending = false
            self.playToneBeep(frequencyHz: 1000.0, durationSeconds: 0.15)
        }
    }

    public func playToneBeep(frequencyHz: Double = 1000.0, durationSeconds: Double = 0.15) {
        configurePlaybackDuckingSession(active: true)

        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        let sampleRate = 44_100.0
        let frameCount = AVAudioFrameCount(sampleRate * durationSeconds)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else {
            isPlayingTone = false
            deactivateAudioSessionIfIdle()
            return
        }

        buffer.frameLength = frameCount
        if let channelData = buffer.floatChannelData?[0] {
            let omega = 2.0 * Double.pi * frequencyHz / sampleRate
            for idx in 0..<Int(frameCount) {
                let envelope: Double = idx < 220 ? Double(idx) / 220.0 : 1.0
                channelData[idx] = Float(sin(omega * Double(idx)) * 0.45 * envelope)
            }
        }

        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)

        do {
            try engine.start()
            self.audioEngine = engine
            self.playerNode = player
            self.isPlayingTone = true
            player.scheduleBuffer(buffer) { [weak self] in
                Task { @MainActor [weak self] in
                    self?.stopToneEngineAndRestoreMusic()
                }
            }
            player.play()
        } catch {
            self.isPlayingTone = false
            deactivateAudioSessionIfIdle()
        }
    }

    private func cancelStarterSequenceIfNeeded() {
        starterSequenceTask?.cancel()
        starterSequenceTask = nil
        isStarterSequencePending = false
    }

    private func stopToneEngineAndRestoreMusic() {
        playerNode?.stop()
        audioEngine?.stop()
        playerNode = nil
        audioEngine = nil
        isPlayingTone = false
        deactivateAudioSessionIfIdle()
    }

    private func configurePlaybackDuckingSession(active: Bool) {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(
                .playback,
                mode: .spokenAudio,
                options: [.duckOthers, .mixWithOthers]
            )
            if active {
                try session.setActive(true)
            }
        } catch {
            statusMessage = "AudioSession error: \(error.localizedDescription)"
        }
    }

    private func deactivateAudioSessionIfIdle() {
        guard !isSpeaking && !isListening && !isPlayingTone && !isStarterSequencePending else {
            return
        }
        deactivateAudioSession()
    }

    private func deactivateAudioSession() {
        try? AVAudioSession.sharedInstance().setActive(
            false,
            options: .notifyOthersOnDeactivation
        )
    }

    // MARK: - Rioplatense Voice Dictation -> CoachNLPEngine

    public func requestDictationPermissions() async -> Result<Void, AudioCoachError> {
        let micGranted = await AVAudioApplication.requestRecordPermission()
        guard micGranted else {
            return .failure(.microphonePermissionDenied)
        }

        let speechAuth: SFSpeechRecognizerAuthorizationStatus = await withCheckedContinuation { cont in
            SFSpeechRecognizer.requestAuthorization { status in
                cont.resume(returning: status)
            }
        }
        guard speechAuth == .authorized else {
            return .failure(.speechPermissionDenied)
        }
        return .success(())
    }

    public func startDictation() async -> Result<Void, AudioCoachError> {
        let perm = await requestDictationPermissions()
        if case let .failure(err) = perm {
            statusMessage = "Usá el dictado del teclado iOS como alternativa sin conexión."
            return .failure(err)
        }

        guard let resolved = Self.resolveSpeechRecognizer() else {
            let msg = "Reconocimiento de voz no disponible para es-AR/es-419/es-ES. Usá dictado del teclado."
            statusMessage = msg
            return .failure(.speechRecognizerUnavailable(msg))
        }

        cancelStarterSequenceIfNeeded()
        stopListeningIfNeeded()
        speechRecognizer = resolved.recognizer
        activeLocaleIdentifier = resolved.localeId

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(
                .playAndRecord,
                mode: .measurement,
                options: [.mixWithOthers, .duckOthers, .defaultToSpeaker, .allowBluetooth]
            )
            try session.setActive(true)
        } catch {
            return .failure(.audioEngineFailed(error.localizedDescription))
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if resolved.recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        recognitionRequest = request

        let engine = AVAudioEngine()
        let inputNode = engine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        let requestBox = WeakSpeechRequestBox(request)
        Self.installRecognitionTap(on: inputNode, format: format, requestBox: requestBox)

        do {
            engine.prepare()
            try engine.start()
            audioEngine = engine
            isListening = true
            liveTranscript = ""
        } catch {
            inputNode.removeTap(onBus: 0)
            recognitionRequest?.endAudio()
            recognitionRequest = nil
            recognitionTask?.cancel()
            recognitionTask = nil
            isListening = false
            deactivateAudioSessionIfIdle()
            return .failure(.audioEngineFailed(error.localizedDescription))
        }

        recognitionTask = resolved.recognizer.recognitionTask(with: request) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let hasError = (error != nil)
            Task { @MainActor [weak self] in
                guard let self else { return }
                if let text {
                    self.liveTranscript = text
                }
                if isFinal || hasError {
                    self.stopListeningIfNeeded()
                }
            }
        }

        return .success(())
    }

    nonisolated private static func installRecognitionTap(
        on inputNode: AVAudioInputNode,
        format: AVAudioFormat,
        requestBox: WeakSpeechRequestBox
    ) {
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            requestBox.request?.append(buffer)
        }
    }

    @discardableResult
    public func stopDictationAndParse() -> CoachNLPParseResult {
        stopListeningIfNeeded()
        return CoachNLPEngine.parse(liveTranscript)
    }

    private func stopListeningIfNeeded() {
        if let engine = audioEngine, isListening {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
            audioEngine = nil
        }
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        if isListening {
            isListening = false
            deactivateAudioSessionIfIdle()
        }
    }
}

extension AudioCoachService: AVSpeechSynthesizerDelegate {
    nonisolated public func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didFinish utterance: AVSpeechUtterance
    ) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.isSpeaking = false
            self.deactivateAudioSessionIfIdle()
        }
    }

    nonisolated public func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didCancel utterance: AVSpeechUtterance
    ) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.isSpeaking = false
            self.deactivateAudioSessionIfIdle()
        }
    }
}
