import Foundation
import CoreLocation
import Observation

/// Tracks retention metrics: Roam Range, streaks, neighborhood milestones.
/// All data persisted in UserDefaults (simple) and SQLite (per-neighborhood).
@Observable
@MainActor
final class RetentionStore {
    static let shared = RetentionStore()

    // MARK: - Roam Range

    /// The user's home location (lat, lng). Set automatically on first walk.
    private(set) var homeLatitude: Double?
    private(set) var homeLongitude: Double?

    /// Farthest distance in meters from home ever walked. One-way ratchet.
    private(set) var roamRangeMeters: Double = 0

    // MARK: - Streaks

    /// Current weekly streak count.
    private(set) var currentStreak: Int = 0
    /// Whether the streak is paused (walked last week — nope — but not broken).
    private(set) var streakPaused: Bool = false
    /// Last calendar week the user walked, stored as "YYYY-WW".
    private(set) var lastActiveWeek: String?

    // MARK: - Milestones

    /// Set of "Neighborhood-25", "Neighborhood-50" etc. that have been announced.
    private(set) var achievedMilestones: Set<String> = []

    private let defaults = UserDefaults.standard
    private let kHomeLat = "roam.homeLatitude"
    private let kHomeLng = "roam.homeLongitude"
    private let kRoamRange = "roam.roamRangeMeters"
    private let kStreak = "roam.currentStreak"
    private let kStreakPaused = "roam.streakPaused"
    private let kLastWeek = "roam.lastActiveWeek"
    private let kMilestones = "roam.achievedMilestones"

    private init() {
        loadFromDefaults()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleLocationUpdate(_:)),
            name: .locationDidUpdate,
            object: nil
        )
    }

    // MARK: - Load / save

    private func loadFromDefaults() {
        if defaults.object(forKey: kHomeLat) != nil {
            homeLatitude = defaults.double(forKey: kHomeLat)
            homeLongitude = defaults.double(forKey: kHomeLng)
        }
        roamRangeMeters = defaults.double(forKey: kRoamRange)
        currentStreak = defaults.integer(forKey: kStreak)
        streakPaused = defaults.bool(forKey: kStreakPaused)
        lastActiveWeek = defaults.string(forKey: kLastWeek)
        achievedMilestones = Set(defaults.stringArray(forKey: kMilestones) ?? [])
    }

    private func save() {
        if let lat = homeLatitude { defaults.set(lat, forKey: kHomeLat) }
        if let lng = homeLongitude { defaults.set(lng, forKey: kHomeLng) }
        defaults.set(roamRangeMeters, forKey: kRoamRange)
        defaults.set(currentStreak, forKey: kStreak)
        defaults.set(streakPaused, forKey: kStreakPaused)
        if let week = lastActiveWeek { defaults.set(week, forKey: kLastWeek) }
        defaults.set(Array(achievedMilestones), forKey: kMilestones)
    }

    // MARK: - Public API

    /// Set home location (called automatically on first walk).
    func setHomeIfNeeded(_ coordinate: CLLocationCoordinate2D) {
        if homeLatitude == nil {
            homeLatitude = coordinate.latitude
            homeLongitude = coordinate.longitude
            save()
        }
    }

    /// Mark today as a walking day (updates streak).
    func recordWalkToday() {
        let thisWeek = Self.weekKey(for: Date())
        if lastActiveWeek == thisWeek {
            // Already counted this week
            return
        }

        // Check if the last active week is consecutive
        if let last = lastActiveWeek {
            let prevWeek = Self.weekKey(for: Calendar.current.date(byAdding: .weekOfYear, value: -1, to: Date()) ?? Date())
            if last == prevWeek {
                currentStreak += 1
                streakPaused = false
            } else {
                // Skipped one or more weeks — pause, not break
                streakPaused = true
                currentStreak = max(1, currentStreak)
            }
        } else {
            currentStreak = 1
            streakPaused = false
        }

        lastActiveWeek = thisWeek
        save()
    }

    /// Attempt to claim a milestone. Returns true if newly achieved.
    func claimMilestone(neighborhood: String, percent: Int) -> Bool {
        let key = "\(neighborhood)-\(percent)"
        if achievedMilestones.contains(key) { return false }
        achievedMilestones.insert(key)
        save()
        return true
    }

    /// Roam Range in miles for display.
    var roamRangeMiles: Double {
        roamRangeMeters / 1609.344
    }

    // MARK: - Location updates

    @objc private func handleLocationUpdate(_ notification: Notification) {
        guard let location = notification.userInfo?["location"] as? CLLocation else { return }

        // Set home on first location if not already set
        setHomeIfNeeded(location.coordinate)

        // Update Roam Range (one-way ratchet)
        guard let homeLat = homeLatitude, let homeLng = homeLongitude else { return }
        let home = CLLocation(latitude: homeLat, longitude: homeLng)
        let distance = location.distance(from: home)
        if distance > roamRangeMeters {
            roamRangeMeters = distance
            save()
        }
    }

    // MARK: - Helpers

    static func weekKey(for date: Date) -> String {
        let cal = Calendar.current
        let comps = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return "\(comps.yearForWeekOfYear ?? 0)-\(comps.weekOfYear ?? 0)"
    }
}
