import Foundation
import CoreLocation
import Observation

/// Loads Seattle neighborhoods and performs point-in-polygon lookups.
/// Data bundled in Resources/seattle_neighborhoods.json (~217 KB).
@Observable
final class NeighborhoodService {
    static let shared = NeighborhoodService()

    private(set) var neighborhoods: [Neighborhood] = []

    /// The user's current neighborhood (updates from location changes).
    private(set) var currentNeighborhood: String?

    private init() {
        loadNeighborhoods()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleLocationUpdate(_:)),
            name: .locationDidUpdate,
            object: nil
        )
    }

    // MARK: - Loading

    private func loadNeighborhoods() {
        guard let url = Bundle.main.url(forResource: "seattle_neighborhoods", withExtension: "json") else {
            print("[NeighborhoodService] Missing bundled neighborhoods file")
            return
        }

        do {
            let data = try Data(contentsOf: url)
            let raw = try JSONDecoder().decode([RawNeighborhood].self, from: data)
            neighborhoods = raw.map { r in
                Neighborhood(
                    name: r.name,
                    polygons: r.polygons,
                    boundingBox: Self.boundingBox(for: r.polygons)
                )
            }
            print("[NeighborhoodService] Loaded \(neighborhoods.count) neighborhoods")
        } catch {
            print("[NeighborhoodService] Failed to load: \(error)")
        }
    }

    // MARK: - Coverage

    /// Return the count of cleared tiles inside each neighborhood.
    /// Expensive — iterates every cleared tile. Cache results if called often.
    func coverageByNeighborhood() -> [(name: String, tiles: Int)] {
        let fog = FogStore.shared
        var counts: [String: Int] = [:]

        for tile in fog.clearedTiles {
            let coord = TileGrid.coordinate(for: tile)
            if let n = neighborhood(at: coord) {
                counts[n.name, default: 0] += 1
            }
        }

        return counts
            .map { (name: $0.key, tiles: $0.value) }
            .sorted { $0.tiles > $1.tiles }
    }

    /// Estimated total walkable tiles for a neighborhood (rough — based on bounding box area).
    /// Used for coverage percentage calculations.
    func estimatedTotalTiles(for neighborhood: Neighborhood) -> Int {
        let box = neighborhood.boundingBox
        let widthMeters = haversine(
            (box.minY, box.minX),
            (box.minY, box.maxX)
        )
        let heightMeters = haversine(
            (box.minY, box.minX),
            (box.maxY, box.minX)
        )
        let area = widthMeters * heightMeters
        // ~60% of the bounding box is usually walkable (roads/paths)
        let walkableArea = area * 0.6
        return max(1, Int(walkableArea / (30.0 * 30.0)))
    }

    /// Return the coverage percentage for a given neighborhood (0–100).
    func coveragePercent(for neighborhoodName: String) -> Int {
        guard let n = neighborhoods.first(where: { $0.name == neighborhoodName }) else { return 0 }
        let total = estimatedTotalTiles(for: n)
        guard total > 0 else { return 0 }

        var cleared = 0
        for tile in FogStore.shared.clearedTiles {
            let coord = TileGrid.coordinate(for: tile)
            if neighborhood(at: coord)?.name == neighborhoodName {
                cleared += 1
            }
        }

        let pct = Double(cleared) / Double(total) * 100.0
        return min(100, Int(pct))
    }

    private func haversine(_ a: (lat: Double, lng: Double), _ b: (lat: Double, lng: Double)) -> Double {
        let R = 6371000.0
        let dLat = (b.lat - a.lat) * .pi / 180
        let dLng = (b.lng - a.lng) * .pi / 180
        let lat1 = a.lat * .pi / 180
        let lat2 = b.lat * .pi / 180

        let h = sin(dLat/2) * sin(dLat/2)
              + sin(dLng/2) * sin(dLng/2) * cos(lat1) * cos(lat2)
        return R * 2 * atan2(sqrt(h), sqrt(1 - h))
    }

    // MARK: - Point-in-polygon

    /// Return the neighborhood containing this coordinate, or nil if not found.
    func neighborhood(at coordinate: CLLocationCoordinate2D) -> Neighborhood? {
        let point = (x: coordinate.longitude, y: coordinate.latitude)
        for n in neighborhoods {
            // Quick bounding box check first
            if point.x < n.boundingBox.minX || point.x > n.boundingBox.maxX { continue }
            if point.y < n.boundingBox.minY || point.y > n.boundingBox.maxY { continue }

            // Then full point-in-polygon check (outer ring of first polygon wins)
            for polygon in n.polygons {
                if polygon.isEmpty { continue }
                let outerRing = polygon[0]
                if Self.pointInPolygon(point, polygon: outerRing) {
                    return n
                }
            }
        }
        return nil
    }

    private static func pointInPolygon(_ point: (x: Double, y: Double), polygon: [[Double]]) -> Bool {
        var inside = false
        var j = polygon.count - 1
        for i in 0..<polygon.count {
            let xi = polygon[i][0], yi = polygon[i][1]
            let xj = polygon[j][0], yj = polygon[j][1]

            if ((yi > point.y) != (yj > point.y))
                && (point.x < (xj - xi) * (point.y - yi) / (yj - yi) + xi) {
                inside.toggle()
            }
            j = i
        }
        return inside
    }

    private static func boundingBox(for polygons: [[[[Double]]]]) -> (minX: Double, minY: Double, maxX: Double, maxY: Double) {
        var minX = Double.greatestFiniteMagnitude
        var minY = Double.greatestFiniteMagnitude
        var maxX = -Double.greatestFiniteMagnitude
        var maxY = -Double.greatestFiniteMagnitude

        for polygon in polygons {
            for ring in polygon {
                for coord in ring {
                    if coord.count < 2 { continue }
                    let x = coord[0], y = coord[1]
                    if x < minX { minX = x }
                    if x > maxX { maxX = x }
                    if y < minY { minY = y }
                    if y > maxY { maxY = y }
                }
            }
        }
        return (minX, minY, maxX, maxY)
    }

    // MARK: - Location tracking

    @objc private func handleLocationUpdate(_ notification: Notification) {
        guard let location = notification.userInfo?["location"] as? CLLocation else { return }
        let newNeighborhood = neighborhood(at: location.coordinate)?.name

        if newNeighborhood != currentNeighborhood {
            currentNeighborhood = newNeighborhood
            if let name = newNeighborhood {
                NotificationCenter.default.post(
                    name: .didEnterNeighborhood,
                    object: nil,
                    userInfo: ["neighborhood": name]
                )
            }
        }
    }
}

extension Notification.Name {
    static let didEnterNeighborhood = Notification.Name("roam.didEnterNeighborhood")
}

// MARK: - Models

struct Neighborhood: Identifiable, Hashable {
    var id: String { name }
    let name: String
    let polygons: [[[[Double]]]]  // [polygon][ring][point][coord]
    let boundingBox: (minX: Double, minY: Double, maxX: Double, maxY: Double)

    static func == (lhs: Neighborhood, rhs: Neighborhood) -> Bool {
        lhs.name == rhs.name
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(name)
    }
}

private struct RawNeighborhood: Decodable {
    let name: String
    let polygons: [[[[Double]]]]
}
