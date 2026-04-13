import Foundation
import CoreLocation
import Observation

/// Orchestrates Echo: sends context-aware messages to OpenRouter,
/// speaks responses via TTS, listens to user via STT.
@Observable
final class EchoService {
    static let shared = EchoService()

    /// Conversation history (used as context for the LLM).
    private(set) var messages: [EchoMessage] = []

    /// Are we currently waiting for a response?
    private(set) var isThinking = false

    /// Any last error message.
    private(set) var lastError: String?

    private let client = OpenRouterClient.shared
    private let voice = VoiceService.shared

    private var isProcessingTranscript = false

    private init() {
        // Listen for user transcripts from VoiceService
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleTranscript(_:)),
            name: .echoDidReceiveTranscript,
            object: nil
        )
    }

    // MARK: - Public API

    /// Send a user message to Echo. Echo replies via LLM and speaks out loud.
    @MainActor
    func sendMessage(_ text: String, context: EchoContext? = nil, speakReply: Bool = true) async {
        let userMsg = EchoMessage(id: UUID().uuidString, role: .user, content: text, timestamp: Date())
        messages.append(userMsg)

        isThinking = true
        lastError = nil

        do {
            let history = messages.dropLast().suffix(10).map { msg in
                OpenRouterClient.Message(role: msg.role.rawValue, content: msg.content)
            }

            let reply = try await client.chat(
                systemPrompt: Echo.systemPrompt,
                history: Array(history),
                userMessage: text,
                context: context?.serialized
            )

            let echoMsg = EchoMessage(id: UUID().uuidString, role: .assistant, content: reply, timestamp: Date())
            messages.append(echoMsg)
            isThinking = false

            if speakReply {
                voice.speak(reply)
            }
        } catch {
            isThinking = false
            lastError = error.localizedDescription
            print("[EchoService] Error: \(error)")
        }
    }

    /// Send a proactive greeting/check-in from Echo (no user prompt).
    @MainActor
    func sendProactive(_ text: String) {
        let msg = EchoMessage(id: UUID().uuidString, role: .assistant, content: text, timestamp: Date())
        messages.append(msg)
        voice.speak(text)
    }

    /// Have Echo speak based on an internal prompt (no user message).
    /// Used by EchoProactive to trigger context-aware messages.
    @MainActor
    func sendProactivePrompt(_ instruction: String, context: EchoContext? = nil) async {
        isThinking = true
        lastError = nil

        do {
            let history = messages.suffix(6).map { msg in
                OpenRouterClient.Message(role: msg.role.rawValue, content: msg.content)
            }

            // The "user message" here is an internal instruction to Echo
            let reply = try await client.chat(
                systemPrompt: Echo.systemPrompt,
                history: Array(history),
                userMessage: "[INTERNAL CUE — the user did NOT say this, you are initiating a line during the walk] \(instruction)",
                context: context?.serialized
            )

            let cleaned = reply
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "\""))

            let echoMsg = EchoMessage(id: UUID().uuidString, role: .assistant, content: cleaned, timestamp: Date())
            messages.append(echoMsg)
            isThinking = false
            voice.speak(cleaned)
        } catch {
            isThinking = false
            lastError = error.localizedDescription
            print("[EchoService] Proactive error: \(error)")
        }
    }

    /// Clear conversation history.
    func reset() {
        messages.removeAll()
    }

    /// Start listening to the user via mic.
    @MainActor
    func startListening() async throws {
        try await voice.startListening()
    }

    @MainActor
    func stopListening() {
        voice.stopListening()
    }

    // MARK: - Handlers

    @objc private func handleTranscript(_ notification: Notification) {
        guard let transcript = notification.userInfo?["transcript"] as? String else { return }
        // Guard against double-processing (SFSpeech final + manual stop can race)
        guard !isProcessingTranscript else { return }
        isProcessingTranscript = true
        Task { @MainActor in
            await sendMessage(transcript)
            self.isProcessingTranscript = false
        }
    }
}

// MARK: - Models

struct EchoMessage: Identifiable, Hashable {
    let id: String
    let role: Role
    let content: String
    let timestamp: Date

    enum Role: String {
        case user
        case assistant
    }
}

/// Context passed to Echo for better responses.
struct EchoContext {
    var neighborhood: String?
    var timeOfDay: String?   // "morning", "afternoon", "evening", "night"
    var weather: String?
    var tilesClearedThisSession: Int
    var isWalking: Bool
    var newStreetsThisSession: Int

    var serialized: String {
        var parts: [String] = []
        if let neighborhood { parts.append("walking in \(neighborhood)") }
        if let timeOfDay { parts.append("it is \(timeOfDay)") }
        if let weather { parts.append("weather: \(weather)") }
        if isWalking { parts.append("currently walking") }
        if newStreetsThisSession > 0 {
            parts.append("\(newStreetsThisSession) new streets this walk")
        }
        return parts.joined(separator: "; ")
    }
}
