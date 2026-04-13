import Foundation
import CoreLocation
import MapKit

/// Mirrors the backend 30m grid system so client and server stay in sync.
/// Uses equirectangular projection — simple, fast, and consistent with the Go service.
enum TileGrid {
    static let tileSize: Double = 30.0          // meters per tile
    static let earthRadius: Double = 6371000.0  // meters
    static let clearingRadius: Double = 30.0    // meters — how far fog clears per GPS point

    /// Convert a lat/lng to a tile grid coordinate.
    static func tile(for coordinate: CLLocationCoordinate2D) -> TileCoord {
        let lat = coordinate.latitude
        let lng = coordinate.longitude

        let yMeters = lat * (.pi / 180.0) * earthRadius
        let xMeters = lng * (.pi / 180.0) * earthRadius * cos(lat * .pi / 180.0)

        return TileCoord(
            x: Int(floor(xMeters / tileSize)),
            y: Int(floor(yMeters / tileSize))
        )
    }

    /// Convert a tile back to the lat/lng of its center point.
    static func coordinate(for tile: TileCoord) -> CLLocationCoordinate2D {
        let yMeters = (Double(tile.y) + 0.5) * tileSize
        let lat = yMeters / (earthRadius * .pi / 180.0)

        let xMeters = (Double(tile.x) + 0.5) * tileSize
        let lng = xMeters / (earthRadius * .pi / 180.0 * cos(lat * .pi / 180.0))

        return CLLocationCoordinate2D(latitude: lat, longitude: lng)
    }

    /// Get the map rect for a specific tile (used by the overlay renderer).
    static func mapRect(for tile: TileCoord) -> MKMapRect {
        let center = coordinate(for: tile)
        let centerPoint = MKMapPoint(center)

        // Calculate the map point offset for a 30m tile.
        // MKMapPointsPerMeterAtLatitude gives points/meter at this latitude.
        let pointsPerMeter = MKMapPointsPerMeterAtLatitude(center.latitude)
        let halfSize = (tileSize / 2.0) * pointsPerMeter

        return MKMapRect(
            x: centerPoint.x - halfSize,
            y: centerPoint.y - halfSize,
            width: halfSize * 2,
            height: halfSize * 2
        )
    }

    /// Return all tiles whose centers are within a given radius of the coordinate.
    static func tilesInRadius(of coordinate: CLLocationCoordinate2D, radius: Double = clearingRadius) -> [TileCoord] {
        let center = tile(for: coordinate)
        let gridRadius = Int(ceil(radius / tileSize))

        var tiles: [TileCoord] = []
        let centerLocation = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)

        for dx in -gridRadius...gridRadius {
            for dy in -gridRadius...gridRadius {
                let candidate = TileCoord(x: center.x + dx, y: center.y + dy)
                let candidateCoord = self.coordinate(for: candidate)
                let candidateLocation = CLLocation(latitude: candidateCoord.latitude, longitude: candidateCoord.longitude)

                if centerLocation.distance(from: candidateLocation) <= radius {
                    tiles.append(candidate)
                }
            }
        }
        return tiles
    }
}

struct TileCoord: Hashable, Codable, Sendable {
    let x: Int
    let y: Int
}
