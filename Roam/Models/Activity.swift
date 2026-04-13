import Foundation
import CoreLocation

struct RoamActivity: Codable, Identifiable {
    let id: String
    var startTime: Date
    var endTime: Date?
    var activityType: ActivityType
    var distanceMeters: Double
    var tilesCleared: Int
    var routePoints: [RoutePoint]
    var isActive: Bool

    var duration: TimeInterval {
        (endTime ?? Date()).timeIntervalSince(startTime)
    }

    var distanceKm: Double {
        distanceMeters / 1000.0
    }

    var distanceMiles: Double {
        distanceMeters / 1609.344
    }

    struct RoutePoint: Codable {
        let latitude: Double
        let longitude: Double
        let timestamp: Date
    }
}

enum ActivityType: String, Codable {
    case walk
    case run
    case unknown

    var displayName: String {
        switch self {
        case .walk: "Walk"
        case .run: "Run"
        case .unknown: "Activity"
        }
    }

    var iconName: String {
        switch self {
        case .walk: "figure.walk"
        case .run: "figure.run"
        case .unknown: "figure.walk"
        }
    }
}
