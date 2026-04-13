import Foundation
import CoreLocation
import Observation

/// Tracks walks from start to finish. Persists each walk to SQLite.
@Observable
@MainActor
final class ActivityStore {
    static let shared = ActivityStore()

    private(set) var activities: [RoamActivity] = []
    private(set) var currentActivity: RoamActivity?

    private var lastLocation: CLLocation?
    private var tilesAtStart: Int = 0
    private let store = LocalStore.shared

    private init() {
        loadFromDisk()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleLocationUpdate(_:)),
            name: .locationDidUpdate,
            object: nil
        )
    }

    // MARK: - Lifecycle

    func startWalk() {
        let activity = RoamActivity(
            id: UUID().uuidString,
            startTime: Date(),
            endTime: nil,
            activityType: .walk,
            distanceMeters: 0,
            tilesCleared: 0,
            routePoints: [],
            isActive: true
        )
        currentActivity = activity
        tilesAtStart = FogStore.shared.totalCleared
        lastLocation = nil
        persist()

        // Update streak for today
        RetentionStore.shared.recordWalkToday()
    }

    func stopWalk() {
        guard var activity = currentActivity else { return }
        activity.endTime = Date()
        activity.isActive = false
        activity.tilesCleared = FogStore.shared.totalCleared - tilesAtStart
        currentActivity = nil
        persistFinished(activity)
        loadFromDisk()

        // Schedule a gentle follow-up notification
        NotificationService.shared.schedulePostWalkFollowUp()
    }

    // MARK: - Tracking

    @objc private func handleLocationUpdate(_ notification: Notification) {
        guard var activity = currentActivity,
              let location = notification.userInfo?["location"] as? CLLocation else { return }

        // Calculate incremental distance
        if let last = lastLocation {
            let delta = location.distance(from: last)
            if delta >= 2 && delta < 200 {
                activity.distanceMeters += delta
            }
        }
        lastLocation = location

        // Persist the point to SQLite immediately
        store.addActivityPoint(
            activityID: activity.id,
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude,
            timestamp: location.timestamp
        )

        // Update tile count
        activity.tilesCleared = FogStore.shared.totalCleared - tilesAtStart

        currentActivity = activity
        persist()
    }

    /// Load the full route for an activity (used by detail view).
    func routePoints(for activityID: String) -> [CLLocationCoordinate2D] {
        store.loadActivityPoints(activityID: activityID).map {
            CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude)
        }
    }

    // MARK: - Persistence

    private func persist() {
        guard let a = currentActivity else { return }
        store.saveActivity(
            id: a.id,
            startTime: a.startTime,
            endTime: a.endTime,
            type: a.activityType.rawValue,
            distance: a.distanceMeters,
            tilesCleared: a.tilesCleared,
            isActive: a.isActive
        )
    }

    private func persistFinished(_ a: RoamActivity) {
        store.saveActivity(
            id: a.id,
            startTime: a.startTime,
            endTime: a.endTime,
            type: a.activityType.rawValue,
            distance: a.distanceMeters,
            tilesCleared: a.tilesCleared,
            isActive: false
        )
    }

    func loadFromDisk() {
        let rows = store.loadActivities()
        activities = rows.map { row in
            RoamActivity(
                id: row.id,
                startTime: row.startTime,
                endTime: row.endTime,
                activityType: ActivityType(rawValue: row.type) ?? .walk,
                distanceMeters: row.distance,
                tilesCleared: row.tilesCleared,
                routePoints: [],
                isActive: false
            )
        }
    }
}
