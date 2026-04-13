import Foundation
import MapKit
import UIKit

/// An overlay covering Seattle with fog + heat map layer.
final class FogOverlay: NSObject, MKOverlay {
    let coordinate: CLLocationCoordinate2D
    let boundingMapRect: MKMapRect

    override init() {
        let sw = CLLocationCoordinate2D(latitude: 47.45, longitude: -122.50)
        let ne = CLLocationCoordinate2D(latitude: 47.80, longitude: -122.18)

        let swPoint = MKMapPoint(sw)
        let nePoint = MKMapPoint(ne)

        self.boundingMapRect = MKMapRect(
            x: min(swPoint.x, nePoint.x),
            y: min(swPoint.y, nePoint.y),
            width: abs(nePoint.x - swPoint.x),
            height: abs(nePoint.y - swPoint.y)
        )
        self.coordinate = CLLocationCoordinate2D(latitude: 47.6062, longitude: -122.3321)
        super.init()
    }
}

/// Two-pass renderer with animated tile reveal:
/// 1. Dark fog layer.
/// 2. Heat map gradient for visited tiles.
/// Newly cleared tiles fade in over 500ms.
final class FogOverlayRenderer: MKOverlayRenderer {
    private let fogStore: FogStore
    private let fogColor: CGColor
    private let fogAlpha: CGFloat
    private let heatMap: RoamHeatMapAppearance

    // Tracks tiles that are currently fading in. Value = progress 0→1.
    private var animatingTiles: [TileCoord: Double] = [:]
    private var animationTimer: Timer?

    // Animation config
    private let animationDuration: Double = 0.5
    private let animationStepInterval: Double = 1.0 / 30.0  // 30 FPS

    init(overlay: MKOverlay, fogStore: FogStore = .shared) {
        self.fogStore = fogStore
        let theme = ThemeManager.shared
        self.fogColor = UIColor(theme.fog.color).cgColor
        self.fogAlpha = CGFloat(theme.fog.opacity)
        self.heatMap = theme.heatMap
        super.init(overlay: overlay)
    }

    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in context: CGContext) {
        // Pass 1: Fog layer
        let fogRect = rect(for: mapRect)
        context.saveGState()
        context.setFillColor(fogColor)
        context.setAlpha(fogAlpha)
        context.fill(fogRect)
        context.restoreGState()

        // Pass 2: Erase fog where tiles are cleared
        let visibleTiles = tilesIntersecting(mapRect: mapRect)
        context.saveGState()
        context.setBlendMode(.destinationOut)
        for tile in visibleTiles {
            let tileMapRect = TileGrid.mapRect(for: tile)
            if mapRect.intersects(tileMapRect) {
                let cgRect = rect(for: tileMapRect).insetBy(dx: -0.5, dy: -0.5)

                // For animating tiles, use partial alpha based on progress
                let progress = animatingTiles[tile] ?? 1.0
                context.setFillColor(UIColor(white: 1, alpha: progress).cgColor)
                context.fill(cgRect)
            }
        }
        context.restoreGState()

        // Pass 3: Heat colors on cleared tiles
        context.saveGState()
        context.setBlendMode(.normal)
        for tile in visibleTiles {
            let visits = fogStore.visits(for: tile)
            guard visits > 0 else { continue }
            let tileMapRect = TileGrid.mapRect(for: tile)
            if mapRect.intersects(tileMapRect) {
                let cgRect = rect(for: tileMapRect).insetBy(dx: -0.5, dy: -0.5)
                let color = UIColor(heatMap.color(for: visits)).cgColor
                let progress = animatingTiles[tile] ?? 1.0
                context.setFillColor(color)
                context.setAlpha(CGFloat(heatMap.opacity) * CGFloat(progress))
                context.fill(cgRect)
            }
        }
        context.restoreGState()
    }

    private func tilesIntersecting(mapRect: MKMapRect) -> [TileCoord] {
        let sw = MKMapPoint(x: mapRect.minX, y: mapRect.maxY).coordinate
        let ne = MKMapPoint(x: mapRect.maxX, y: mapRect.minY).coordinate

        let swTile = TileGrid.tile(for: sw)
        let neTile = TileGrid.tile(for: ne)

        let xRange = min(swTile.x, neTile.x)...max(swTile.x, neTile.x)
        let yRange = min(swTile.y, neTile.y)...max(swTile.y, neTile.y)

        return fogStore.clearedTiles.filter { xRange.contains($0.x) && yRange.contains($0.y) }
    }

    /// Start animating a set of newly cleared tiles from 0 → 1 over 500ms.
    func animateIn(tiles: Set<TileCoord>) {
        guard !tiles.isEmpty else { return }
        for tile in tiles {
            animatingTiles[tile] = 0.0
        }
        startAnimationTimerIfNeeded()
    }

    /// Invalidate (fully redraw) without animation.
    func invalidate() {
        setNeedsDisplay()
    }

    // MARK: - Animation

    private func startAnimationTimerIfNeeded() {
        guard animationTimer == nil else { return }

        let startTime = CACurrentMediaTime()
        animationTimer = Timer.scheduledTimer(withTimeInterval: animationStepInterval, repeats: true) { [weak self] timer in
            guard let self else { return }
            let elapsed = CACurrentMediaTime() - startTime

            var stillAnimating = false
            for tile in self.animatingTiles.keys {
                let progress = min(1.0, elapsed / self.animationDuration)
                self.animatingTiles[tile] = progress
                if progress < 1.0 {
                    stillAnimating = true
                }
            }

            // Request redraw on main thread
            DispatchQueue.main.async {
                self.setNeedsDisplay()
            }

            if !stillAnimating {
                timer.invalidate()
                self.animationTimer = nil
                // Clean up completed tiles
                self.animatingTiles = self.animatingTiles.filter { $0.value < 1.0 }
            }
        }
    }
}
