import Foundation
import AVFoundation
import Speech
import Observation

extension Notification.Name {
    static let echoDidStartSpeaking = Notification.Name("roam.echoDidStartSpeaking")
    static let echoDidStopSpeaking = Notification.Name("roam.echoDidStopSpeaking")
    static let echoDidHearUserStart = Notification.Name("roam.echoDidHearUserStart")
    static let echoDidHearUserStop = Notification.Name("roam.echoDidHearUserStop")
    static let echoDidReceiveTranscript = Notification.Name("roam.echoDidReceiveTranscript")
}

/// Handles text-to-speech (Echo speaking) and speech-to-text (user listening).
@Observable
final class VoiceService: NSObject {
    static let shared = VoiceService()

    // TTS
    private let synthesizer = AVSpeechSynthesizer()
    private(set) var isSpeaking = false

    // STT
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private(set) var isListening = false
    private(set) var currentTranscript: String = ""
    private var hasFinalizedTranscript = false

    // Permissions
    private(set) var speechAuthStatus: SFSpeechRecognizerAuthorizationStatus = .notDetermined
    private(set) var micAuthStatus: AVAudioApplication.recordPermission = .undetermined

    private override init() {
        super.init()
        synthesizer.delegate = self
        speechAuthStatus = SFSpeechRecognizer.authorizationStatus()
        micAuthStatus = AVAudioApplication.shared.recordPermission
    }

    // MARK: - Permissions

    func requestPermissions() async {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { [weak self] status in
                self?.speechAuthStatus = status
                continuation.resume()
            }
        }
        await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { [weak self] granted in
                self?.micAuthStatus = granted ? .granted : .denied
                continuation.resume()
            }
        }
    }

    // MARK: - Text-to-Speech (Echo speaking)

    func speak(_ text: String) {
        print("[VoiceService] speak: \(text)")

        // Stop any in-progress speech first
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        // If the audio engine is running (from listening), stop it so the
        // audio session can switch categories. Otherwise playback is muted.
        if audioEngine.isRunning {
            stopListeningInternal()
        }

        // Configure audio session for playback
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers, .mixWithOthers])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            print("[VoiceService] Audio session setup failed: \(error.localizedDescription)")
        }

        let utterance = AVSpeechUtterance(string: text)

        // Pick the best available en-US voice
        let enVoice = AVSpeechSynthesisVoice.speechVoices()
            .first { $0.language == "en-US" && $0.quality == .enhanced }
            ?? AVSpeechSynthesisVoice(language: "en-US")
        utterance.voice = enVoice

        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.95  // Slightly slower, warmer
        utterance.pitchMultiplier = 1.0
        utterance.volume = 1.0
        utterance.preUtteranceDelay = 0.1

        print("[VoiceService] Using voice: \(enVoice?.name ?? "default")")
        synthesizer.speak(utterance)
    }

    func stopSpeaking() {
        synthesizer.stopSpeaking(at: .immediate)
    }

    // MARK: - Speech-to-Text (Echo listening)

    func startListening() async throws {
        // Don't listen while Echo is speaking
        guard !isSpeaking else { return }

        // Check permissions
        if speechAuthStatus != .authorized || micAuthStatus != .granted {
            await requestPermissions()
            guard speechAuthStatus == .authorized, micAuthStatus == .granted else {
                throw VoiceError.permissionDenied
            }
        }

        // Stop any existing task
        recognitionTask?.cancel()
        recognitionTask = nil

        // Configure audio session for recording
        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
        try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

        // Create recognition request
        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let request = recognitionRequest else {
            throw VoiceError.requestFailed
        }
        request.shouldReportPartialResults = true

        // Install tap on audio input
        let inputNode = audioEngine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
            request.append(buffer)
        }

        // Start the audio engine
        audioEngine.prepare()
        try audioEngine.start()

        isListening = true
        currentTranscript = ""
        hasFinalizedTranscript = false
        NotificationCenter.default.post(name: .echoDidHearUserStart, object: nil)

        // Start recognition
        recognitionTask = speechRecognizer?.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }

            if let result {
                let transcript = result.bestTranscription.formattedString
                self.currentTranscript = transcript

                if result.isFinal {
                    self.finalizeTranscript(transcript)
                }
            }

            if error != nil || (result?.isFinal ?? false) {
                self.stopListeningInternal()
            }
        }
    }

    func stopListening() {
        guard isListening else { return }
        let transcript = currentTranscript
        stopListeningInternal()
        if !transcript.isEmpty {
            finalizeTranscript(transcript)
        }
    }

    private func stopListeningInternal() {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask = nil
        isListening = false
        NotificationCenter.default.post(name: .echoDidHearUserStop, object: nil)
    }

    private func finalizeTranscript(_ transcript: String) {
        // Guard against double-posting: stopListening() and the final SFSpeech
        // callback can both fire for the same utterance.
        guard !hasFinalizedTranscript else { return }
        guard !transcript.isEmpty else { return }
        hasFinalizedTranscript = true
        NotificationCenter.default.post(
            name: .echoDidReceiveTranscript,
            object: nil,
            userInfo: ["transcript": transcript]
        )
    }
}

// MARK: - TTS Delegate

extension VoiceService: AVSpeechSynthesizerDelegate {
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        isSpeaking = true
        NotificationCenter.default.post(name: .echoDidStartSpeaking, object: nil)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        isSpeaking = false
        NotificationCenter.default.post(name: .echoDidStopSpeaking, object: nil)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        isSpeaking = false
        NotificationCenter.default.post(name: .echoDidStopSpeaking, object: nil)
    }
}

enum VoiceError: LocalizedError {
    case permissionDenied
    case requestFailed
    case recognizerUnavailable

    var errorDescription: String? {
        switch self {
        case .permissionDenied: "Microphone or speech recognition permission denied."
        case .requestFailed: "Could not start listening."
        case .recognizerUnavailable: "Speech recognizer is not available."
        }
    }
}
