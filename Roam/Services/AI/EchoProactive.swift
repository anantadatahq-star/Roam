import Foundation
import CoreLocation
import Observation

/// Proactive Echo — watches the session and triggers spoken messages at key moments.
/// Uses the LLM with a "speaking prompt" rather than canned strings, so every message
/// feels fresh but still follows Echo's rules.
@MainActor
@Observable
final class EchoProactive {
    static let shared = EchoProactive()

    private let echo = EchoService.shared
    private let voice = VoiceService.shared

    // Session state
    private var sessionActive = false
    private var sessionStartAt: Date?
    private var tilesAtSessionStart: Int = 0
    private var newTilesThisSession: Int = 0
    private var lastMessageAt: Date?
    private var lastTriggerByType: [TriggerType: Date] = [:]

    // Track events that happened during the session
    private var hasGreeted = false
    private var hasMentionedFirstDiscovery = false
    private var milestonesAnnounced: Set<Int> = []
    private var neighborhoodsVisitedThisSession: Set<String> = []
    private var lastKnownNeighborhood: String?
    private var hasAnnouncedTerraIncognita = false
    private var lastTerraIncognitaCheckAt: Date?

    // Rate limit: minimum seconds between proactive messages (varies by chattiness)
    private var minIntervalSeconds: TimeInterval {
        switch currentChattiness {
        case .quiet: 120   // one every 2 minutes max
        case .normal: 45
        case .chatty: 20
        }
    }

    private var currentChattiness: Chattiness {
        if let raw = UserDefaults.standard.string(forKey: "echoChattiness"),
           let c = Chattiness(rawValue: raw) {
            return c
        }
        return .normal
    }

    /// Max proactive messages allowed per session based on chattiness.
    private var maxMessagesPerSession: Int {
        currentChattiness.maxMessagesPerSession
    }

    private var messagesThisSession: Int = 0

    private init() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleLocationUpdate(_:)),
            name: .locationDidUpdate,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleNeighborhoodChange(_:)),
            name: .didEnterNeighborhood,
            object: nil
        )
    }

    // MARK: - Session lifecycle

    func startSession() {
        sessionActive = true
        sessionStartAt = Date()
        tilesAtSessionStart = FogStore.shared.totalCleared
        newTilesThisSession = 0
        messagesThisSession = 0
        hasGreeted = false
        hasMentionedFirstDiscovery = false
        hasAnnouncedTerraIncognita = false
        milestonesAnnounced = []
        neighborhoodsVisitedThisSession = []
        lastKnownNeighborhood = NeighborhoodService.shared.currentNeighborhood
        if let hood = lastKnownNeighborhood {
            neighborhoodsVisitedThisSession.insert(hood)
        }
        lastMessageAt = nil
        lastTriggerByType = [:]

        // Fetch weather for Echo's context
        Task {
            if let loc = LocationManager.shared.currentLocation {
                await WeatherService.shared.fetchIfNeeded(at: loc.coordinate)
            } else {
                let seattle = CLLocationCoordinate2D(latitude: 47.6062, longitude: -122.3321)
                await WeatherService.shared.fetchIfNeeded(at: seattle)
            }
        }

        // Greeting happens after a short delay
        Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            await triggerIfAllowed(.greeting)
        }
    }

    func stopSession() {
        guard sessionActive else { return }
        sessionActive = false

        // Wrap-up message
        Task {
            await triggerIfAllowed(.wrapUp, force: true)
        }
    }

    @objc private func handleNeighborhoodChange(_ notification: Notification) {
        guard sessionActive else { return }
        guard let name = notification.userInfo?["neighborhood"] as? String else { return }

        // Don't announce the first neighborhood (that's the starting point)
        // Only announce when we cross INTO a new one during the walk
        if lastKnownNeighborhood != nil, !neighborhoodsVisitedThisSession.contains(name) {
            neighborhoodsVisitedThisSession.insert(name)
            lastKnownNeighborhood = name
            Task { await triggerIfAllowed(.neighborhoodEntered(name: name)) }
        } else {
            neighborhoodsVisitedThisSession.insert(name)
            lastKnownNeighborhood = name
        }
    }

    // MARK: - Location updates

    @objc private func handleLocationUpdate(_ notification: Notification) {
        guard sessionActive else { return }
        guard let location = notification.userInfo?["location"] as? CLLocation else { return }

        let currentTiles = FogStore.shared.totalCleared
        let newTiles = currentTiles - tilesAtSessionStart
        let delta = newTiles - newTilesThisSession
        newTilesThisSession = newTiles

        // First new tile of the session
        if delta > 0 && !hasMentionedFirstDiscovery && newTilesThisSession >= 2 {
            hasMentionedFirstDiscovery = true
            Task { await triggerIfAllowed(.firstDiscovery) }
        }

        // Milestone: every 25 new tiles
        for milestone in [25, 50, 100, 200] {
            if newTilesThisSession >= milestone && !milestonesAnnounced.contains(milestone) {
                milestonesAnnounced.insert(milestone)
                Task { await triggerIfAllowed(.milestone(count: milestone)) }
                break
            }
        }

        // Neighborhood milestone check
        if delta > 0, let currentHood = NeighborhoodService.shared.currentNeighborhood {
            let pct = NeighborhoodService.shared.coveragePercent(for: currentHood)
            for threshold in [25, 50, 75, 100] {
                if pct >= threshold {
                    let claimed = RetentionStore.shared.claimMilestone(neighborhood: currentHood, percent: threshold)
                    if claimed {
                        Task { await triggerIfAllowed(.milestoneReached(neighborhood: currentHood, percent: threshold)) }
                        break
                    }
                }
            }
        }

        // Terra Incognita check — only once per session, after user has been walking for a bit
        if !hasAnnouncedTerraIncognita && newTilesThisSession >= 5 {
            let canCheck: Bool = {
                guard let last = lastTerraIncognitaCheckAt else { return true }
                return Date().timeIntervalSince(last) > 60
            }()
            if canCheck {
                lastTerraIncognitaCheckAt = Date()
                if let hint = detectTerraIncognita(around: location.coordinate) {
                    hasAnnouncedTerraIncognita = true
                    Task { await triggerIfAllowed(.terraIncognita(direction: hint)) }
                }
            }
        }
    }

    /// Look for clusters of unexplored tiles within ~200m. Returns a rough compass direction.
    private func detectTerraIncognita(around coord: CLLocationCoordinate2D) -> String? {
        let fog = FogStore.shared
        let centerTile = TileGrid.tile(for: coord)

        // Check 4 directions (N, E, S, W), count unexplored tiles in each
        let searchRadius = 6  // ~180m radius (6 × 30m)
        var counts: [String: Int] = ["north": 0, "east": 0, "south": 0, "west": 0]

        for dx in -searchRadius...searchRadius {
            for dy in -searchRadius...searchRadius {
                let tile = TileCoord(x: centerTile.x + dx, y: centerTile.y + dy)
                if fog.isCleared(tile) { continue }

                // Classify direction
                if dy > 2 && abs(dx) < dy {
                    counts["north", default: 0] += 1
                } else if dy < -2 && abs(dx) < -dy {
                    counts["south", default: 0] += 1
                } else if dx > 2 && abs(dy) < dx {
                    counts["east", default: 0] += 1
                } else if dx < -2 && abs(dy) < -dx {
                    counts["west", default: 0] += 1
                }
            }
        }

        // Pick the direction with the most unexplored tiles
        guard let best = counts.max(by: { $0.value < $1.value }),
              best.value > 10 else { return nil }

        return best.key
    }

    // MARK: - Trigger

    private func triggerIfAllowed(_ trigger: TriggerType, force: Bool = false) async {
        guard sessionActive || trigger.category == .wrapUp else { return }

        let now = Date()

        // Respect per-session cap (except for wrap-up which is always allowed)
        if !force && trigger.category != .wrapUp {
            if messagesThisSession >= maxMessagesPerSession {
                return
            }
        }

        // Rate limit
        if !force, let last = lastMessageAt, now.timeIntervalSince(last) < minIntervalSeconds {
            return
        }

        // Don't trigger while Echo is already speaking or listening
        if voice.isSpeaking || voice.isListening {
            return
        }

        // Build speaking prompt
        let prompt = buildPrompt(for: trigger)

        // Fire the LLM with an "internal" system instruction
        await echo.sendProactivePrompt(prompt, context: currentContext())

        lastMessageAt = now
        lastTriggerByType[trigger] = now
        messagesThisSession += 1

        if case .greeting = trigger {
            hasGreeted = true
        }
    }

    private func buildPrompt(for trigger: TriggerType) -> String {
        switch trigger {
        case .greeting:
            return "The user just started walking. Say hi — short, warm, low-key. Don't ask a question yet, just acknowledge being out here together."
        case .firstDiscovery:
            return "The user just cleared their first new fog in this walk. Make a small observation about being on a new street. One sentence, dry humor allowed."
        case .milestone(let count):
            return "The user has now cleared \(count) new tiles in this walk. Note it casually, without praise or celebration. One short sentence."
        case .neighborhoodEntered(let name):
            return "The user just walked into \(name). Make a casual observation about being in \(name) — anything true-feeling about the neighborhood, or just note that we crossed over. One short sentence."
        case .terraIncognita(let direction):
            return "There's a pocket of streets we've never walked to the \(direction). Suggest it offhand — like 'there's stuff we've never seen over to the \(direction)'. Not a command. One short sentence."
        case .milestoneReached(let neighborhood, let percent):
            if percent == 100 {
                return "The user just finished walking every block of \(neighborhood). Acknowledge it — low-key, warm, no celebration words. One short sentence."
            } else {
                return "The user just crossed \(percent)% coverage of \(neighborhood). Note it casually, like a quiet observation. No praise, no 'good job'. One short sentence."
            }
        case .wrapUp:
            return "The walk is ending. Say goodbye casually, one sentence, warm but not sappy. Don't mention distance or fitness."
        }
    }

    private func currentContext() -> EchoContext {
        let hour = Calendar.current.component(.hour, from: Date())
        let timeOfDay: String
        switch hour {
        case 5..<12: timeOfDay = "morning"
        case 12..<17: timeOfDay = "afternoon"
        case 17..<21: timeOfDay = "evening"
        default: timeOfDay = "night"
        }

        return EchoContext(
            neighborhood: NeighborhoodService.shared.currentNeighborhood,
            timeOfDay: timeOfDay,
            weather: WeatherService.shared.current?.summary,
            tilesClearedThisSession: newTilesThisSession,
            isWalking: sessionActive,
            newStreetsThisSession: newTilesThisSession
        )
    }
}

enum TriggerType: Hashable {
    case greeting
    case firstDiscovery
    case milestone(count: Int)
    case neighborhoodEntered(name: String)
    case terraIncognita(direction: String)
    case milestoneReached(neighborhood: String, percent: Int)
    case wrapUp

    enum Category {
        case greeting
        case discovery
        case milestone
        case neighborhood
        case terraIncognita
        case milestoneReached
        case wrapUp
    }

    var category: Category {
        switch self {
        case .greeting: .greeting
        case .firstDiscovery: .discovery
        case .milestone: .milestone
        case .neighborhoodEntered: .neighborhood
        case .terraIncognita: .terraIncognita
        case .milestoneReached: .milestoneReached
        case .wrapUp: .wrapUp
        }
    }
}
