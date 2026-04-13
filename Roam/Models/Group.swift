import Foundation

struct RoamGroup: Codable, Identifiable {
    let id: String
    var name: String
    var description: String?
    var ownerId: String
    var members: [GroupMember]
    var activeZone: GroupZone?
    var createdAt: Date

    var memberCount: Int { members.count }
}

struct GroupMember: Codable, Identifiable {
    let id: String
    var userId: String
    var username: String
    var displayName: String?
    var coveragePercent: Double
    var tilesCleared: Int
    var role: GroupRole
}

enum GroupRole: String, Codable {
    case owner
    case member
}

struct GroupZone: Codable, Identifiable {
    let id: String
    var neighborhoodId: String
    var neighborhoodName: String
    var totalTiles: Int
    var combinedClearedTiles: Int
    var createdAt: Date

    var progressPercent: Double {
        guard totalTiles > 0 else { return 0 }
        return Double(combinedClearedTiles) / Double(totalTiles) * 100.0
    }
}
