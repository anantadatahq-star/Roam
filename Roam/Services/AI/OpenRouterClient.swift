import Foundation

/// Direct client for OpenRouter chat completions.
/// Used for Echo's reactive conversation. Llama 3.3 70B Instruct.
actor OpenRouterClient {
    static let shared = OpenRouterClient()

    private let baseURL = URL(string: "https://openrouter.ai/api/v1")!
    private let model = "meta-llama/llama-3.3-70b-instruct"
    private var apiKey: String?
    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        self.session = URLSession(configuration: config)

        // Load API key from bundle or environment
        self.apiKey = Self.loadAPIKey()
    }

    func setAPIKey(_ key: String) {
        self.apiKey = key
    }

    // MARK: - Chat

    struct Message: Codable {
        let role: String  // "system", "user", "assistant"
        let content: String
    }

    struct ChatRequest: Codable {
        let model: String
        let messages: [Message]
        let temperature: Double
        let maxTokens: Int
        let stream: Bool

        enum CodingKeys: String, CodingKey {
            case model, messages, temperature, stream
            case maxTokens = "max_tokens"
        }
    }

    struct ChatResponse: Codable {
        let choices: [Choice]
        struct Choice: Codable {
            let message: Message
        }
    }

    /// Send a chat request and get Echo's reply.
    func chat(
        systemPrompt: String,
        history: [Message],
        userMessage: String,
        context: String? = nil
    ) async throws -> String {
        // Refresh API key from UserDefaults in case it was just set
        if apiKey?.isEmpty ?? true {
            apiKey = UserDefaults.standard.string(forKey: "OPENROUTER_API_KEY")
        }
        guard let apiKey, !apiKey.isEmpty else {
            throw OpenRouterError.missingAPIKey
        }
        print("[OpenRouter] Sending chat request, key length: \(apiKey.count)")

        var messages: [Message] = [
            Message(role: "system", content: systemPrompt)
        ]

        if let context {
            messages.append(Message(role: "system", content: "Current context: \(context)"))
        }

        messages.append(contentsOf: history)
        messages.append(Message(role: "user", content: userMessage))

        let body = ChatRequest(
            model: model,
            messages: messages,
            temperature: 0.85,
            maxTokens: 120,      // Short responses — Echo rules
            stream: false
        )

        var request = URLRequest(url: baseURL.appendingPathComponent("chat/completions"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("https://roam.app", forHTTPHeaderField: "HTTP-Referer")
        request.setValue("Roam iOS", forHTTPHeaderField: "X-Title")

        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw OpenRouterError.invalidResponse
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            let errorBody = String(data: data, encoding: .utf8) ?? "unknown"
            print("[OpenRouter] Error \(httpResponse.statusCode): \(errorBody)")
            throw OpenRouterError.serverError(status: httpResponse.statusCode, body: errorBody)
        }

        let decoded = try JSONDecoder().decode(ChatResponse.self, from: data)
        guard let reply = decoded.choices.first?.message.content else {
            throw OpenRouterError.emptyResponse
        }

        return reply.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Config loading

    private static func loadAPIKey() -> String? {
        // 1. Try Secrets.plist (bundled, gitignored)
        if let url = Bundle.main.url(forResource: "Secrets", withExtension: "plist"),
           let data = try? Data(contentsOf: url),
           let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
           let key = plist["OPENROUTER_API_KEY"] as? String {
            return key
        }
        // 2. Try UserDefaults (for runtime injection in debug builds)
        return UserDefaults.standard.string(forKey: "OPENROUTER_API_KEY")
    }
}

enum OpenRouterError: LocalizedError {
    case missingAPIKey
    case invalidResponse
    case serverError(status: Int, body: String)
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            "Add your OpenRouter API key in Settings → Echo."
        case .invalidResponse:
            "Invalid response from OpenRouter."
        case .serverError(let status, let body):
            "OpenRouter error (\(status)): \(body.prefix(120))"
        case .emptyResponse:
            "Echo had nothing to say."
        }
    }
}
