import Foundation
import Observation

/// In-memory groups store for the MVP demo. Real backend sync comes later.
@Observable
@MainActor
final class GroupStore {
    static let shared = GroupStore()

    private(set) var groups: [RoamGroup] = []

    private init() {
        seedDemo()
    }

    // MARK: - Public

    func createGroup(name: String, description: String?) -> RoamGroup {
        let group = RoamGroup(
            id: UUID().uuidString,
            name: name,
            description: description,
            ownerId: "me",
            members: [
                GroupMember(
                    id: UUID().uuidString,
                    userId: "me",
                    username: "you",
                    displayName: "You",
                    coveragePercent: Double(FogStore.shared.totalCleared) / 500.0,
                    tilesCleared: FogStore.shared.totalCleared,
                    role: .owner
                )
            ],
            activeZone: nil,
            createdAt: Date()
        )
        groups.append(group)
        return group
    }

    func invite(username: String, to groupID: String) {
        guard let idx = groups.firstIndex(where: { $0.id == groupID }) else { return }
        let member = GroupMember(
            id: UUID().uuidString,
            userId: UUID().uuidString,
            username: username,
            displayName: username.capitalized,
            coveragePercent: Double.random(in: 5...40),
            tilesCleared: Int.random(in: 50...500),
            role: .member
        )
        groups[idx].members.append(member)
    }

    func deleteGroup(id: String) {
        groups.removeAll { $0.id == id }
    }

    // MARK: - Seed

    private func seedDemo() {
        // No demo groups — user starts empty
    }
}
