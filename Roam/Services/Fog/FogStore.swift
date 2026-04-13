import Foundation
import CoreLocation
import Observation

/// In-memory fog + heat map state with SQLite persistence.
@Observable
final class FogStore {
    static let shared = FogStore()

    /// Map of tile → visit count. Visit count of 0 means fog (not cleared yet).
    private(set) var tiles: [TileCoord: Int] = [:]

    /// Tiles cleared in this session that haven't been animated yet.
    private(set) var pendingAnimatedTiles: Set<TileCoord> = []

    /// Total unique tiles that have been cleared.
    var totalCleared: Int { tiles.count }

    private let store = LocalStore.shared

    private init() {
        loadFromDisk()
    }

    func loadFromDisk() {
        let loaded = store.loadTilesWithVisits()
        var dict: [TileCoord: Int] = [:]
        for item in loaded {
            dict[item.tile] = item.visits
        }
        tiles = dict
    }

    /// Mark tiles as visited given a GPS coordinate.
    /// Returns the set of NEWLY cleared tiles (for animation + sync).
    /// Existing tiles get their visit count bumped for the heat map.
    @discardableResult
    func clearFog(at coordinate: CLLocationCoordinate2D) -> Set<TileCoord> {
        let candidateTiles = TileGrid.tilesInRadius(of: coordinate)
        var newTiles = Set<TileCoord>()

        for tile in candidateTiles {
            let wasCleared = tiles[tile] != nil
            tiles[tile, default: 0] += 1
            store.markTileCleared(x: tile.x, y: tile.y)
            if !wasCleared {
                newTiles.insert(tile)
            }
        }

        if !newTiles.isEmpty {
            pendingAnimatedTiles.formUnion(newTiles)
        }
        return newTiles
    }

    @discardableResult
    func clearFog(for coordinates: [CLLocationCoordinate2D]) -> Set<TileCoord> {
        var allNew = Set<TileCoord>()
        for coord in coordinates {
            allNew.formUnion(clearFog(at: coord))
        }
        return allNew
    }

    func consumePendingAnimations() -> Set<TileCoord> {
        let pending = pendingAnimatedTiles
        pendingAnimatedTiles.removeAll()
        return pending
    }

    /// Check if a specific tile is cleared.
    func isCleared(_ tile: TileCoord) -> Bool {
        tiles[tile] != nil
    }

    /// Get the visit count for a tile (0 if not visited).
    func visits(for tile: TileCoord) -> Int {
        tiles[tile] ?? 0
    }

    /// All cleared tiles (for renderer iteration).
    var clearedTiles: Dictionary<TileCoord, Int>.Keys {
        tiles.keys
    }

    func resetFog() {
        tiles.removeAll()
        pendingAnimatedTiles.removeAll()
        store.resetAllFog()
    }
}
