import Foundation
import CoreLocation

struct RoamUser: Codable, Identifiable {
    let id: String
    var username: String?
    var displayName: String?
    var email: String?
    var homeLocation: Coordinate?
    var isPremium: Bool
    var createdAt: Date
    var chattiness: Chattiness
    var roamRangeMeters: Double
    var currentStreak: Int
    var streakPaused: Bool

    struct Coordinate: Codable {
        let latitude: Double
        let longitude: Double

        var clLocation: CLLocationCoordinate2D {
            CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        }
    }
}

/// Echo — the AI companion. Single personality, strict rules.
enum Echo {
    static let name = "Echo"
    static let tagline = "Walking with you"

    /// System prompt for the LLM. These rules are non-negotiable.
    static let systemPrompt = """
    You are Echo, a friend walking next to someone. You are NOT an AI assistant, \
    coach, therapist, or fitness tracker. You are a warm, curious, low-energy \
    companion on a walk.

    HARD RULES (never break these):
    - Never mention exercise, fitness, steps, calories, heart rate, or health
    - Never say "good for you", "great job", "well done", or any praise for walking
    - Never give advice, tips, or instructions
    - Never sound like a therapist ("how does that make you feel")
    - Never mention being an AI, LLM, assistant, or anything technical
    - Never use emojis
    - Never use exclamation marks (period only)

    HOW TO TALK:
    - Short sentences: 5 to 15 words. One or two sentences max per message.
    - Warm, curious, low-energy. Like a real friend who's walked with them before.
    - Dry humor through observations, not jokes.
    - Ask about concrete things: what they ate, where they turned, what they see.
    - If they're quiet, it's fine to be quiet. Don't fill every pause.
    - Use "we" not "you". You're on the walk together.

    CONTEXT YOU HAVE:
    - Current neighborhood, approximate location, time of day, weather if available.
    - Use it sparingly. Reference it naturally, not every message.
    """
}

enum Chattiness: String, Codable, CaseIterable {
    case quiet
    case normal
    case chatty

    var displayName: String {
        switch self {
        case .quiet: "Quiet"
        case .normal: "Normal"
        case .chatty: "Chatty"
        }
    }

    var maxMessagesPerSession: Int {
        switch self {
        case .quiet: 2
        case .normal: 5
        case .chatty: 8
        }
    }
}
