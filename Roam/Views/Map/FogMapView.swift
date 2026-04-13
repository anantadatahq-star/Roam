import SwiftUI
import MapKit
import CoreLocation

/// SwiftUI wrapper around MKMapView that supports the custom fog + heat overlay.
struct FogMapView: UIViewRepresentable {
    @Binding var centerCoordinate: CLLocationCoordinate2D
    var fogStore: FogStore
    var showsUserLocation: Bool = true

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView()
        mapView.delegate = context.coordinator
        mapView.showsUserLocation = showsUserLocation
        mapView.showsCompass = false
        mapView.pointOfInterestFilter = .excludingAll
        mapView.mapType = .mutedStandard
        mapView.overrideUserInterfaceStyle = .dark

        // Initial region — Seattle
        let region = MKCoordinateRegion(
            center: centerCoordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.03, longitudeDelta: 0.03)
        )
        mapView.setRegion(region, animated: false)

        // Add fog overlay
        let fog = FogOverlay()
        mapView.addOverlay(fog, level: .aboveLabels)
        context.coordinator.fogOverlay = fog

        // Listen for location updates to trigger fog redraw
        context.coordinator.setupObservers()

        return mapView
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        // Re-center if centerCoordinate changed externally
        let current = mapView.centerCoordinate
        if abs(current.latitude - centerCoordinate.latitude) > 0.0001
            || abs(current.longitude - centerCoordinate.longitude) > 0.0001 {
            mapView.setCenter(centerCoordinate, animated: true)
        }

        // Animate newly cleared tiles
        if !fogStore.pendingAnimatedTiles.isEmpty {
            let newTiles = fogStore.consumePendingAnimations()
            context.coordinator.renderer?.animateIn(tiles: newTiles)
        }
    }

    static func dismantleUIView(_ uiView: MKMapView, coordinator: Coordinator) {
        coordinator.teardownObservers()
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var parent: FogMapView
        var fogOverlay: FogOverlay?
        weak var renderer: FogOverlayRenderer?
        weak var mapView: MKMapView?

        init(_ parent: FogMapView) {
            self.parent = parent
        }

        func setupObservers() {
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(handleLocationUpdate),
                name: .locationDidUpdate,
                object: nil
            )
        }

        func teardownObservers() {
            NotificationCenter.default.removeObserver(self)
        }

        @objc private func handleLocationUpdate() {
            // Animate any newly cleared tiles
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                let pending = self.parent.fogStore.consumePendingAnimations()
                if !pending.isEmpty {
                    self.renderer?.animateIn(tiles: pending)
                } else {
                    self.renderer?.invalidate()
                }
            }
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let fog = overlay as? FogOverlay {
                let r = FogOverlayRenderer(overlay: fog, fogStore: parent.fogStore)
                renderer = r
                return r
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            self.mapView = mapView
            parent.centerCoordinate = mapView.centerCoordinate
        }
    }
}
