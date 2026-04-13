import Foundation
import CoreLocation
import CoreMotion

extension Notification.Name {
    static let locationDidUpdate = Notification.Name("roam.locationDidUpdate")
    static let activityTypeDidChange = Notification.Name("roam.activityTypeDidChange")
}

@Observable
final class LocationManager: NSObject {
    static let shared = LocationManager()

    private let clManager = CLLocationManager()
    private let motionManager = CMMotionActivityManager()

    // State
    var currentLocation: CLLocation?
    var authorizationStatus: CLAuthorizationStatus = .notDetermined
    var isTracking = false
    var currentActivityType: ActivityType = .unknown

    // GPS buffer for batched processing
    private(set) var gpsBuffer: [CLLocation] = []

    private override init() {
        super.init()
        clManager.delegate = self
        clManager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        clManager.distanceFilter = 5.0 // Only report location if moved 5+ meters
        clManager.allowsBackgroundLocationUpdates = true
        clManager.pausesLocationUpdatesAutomatically = true
        clManager.activityType = .fitness
        authorizationStatus = clManager.authorizationStatus
    }

    func requestPermission() {
        switch authorizationStatus {
        case .notDetermined:
            clManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse:
            clManager.requestAlwaysAuthorization()
        default:
            break
        }
    }

    func startTracking() {
        guard authorizationStatus == .authorizedAlways || authorizationStatus == .authorizedWhenInUse else {
            requestPermission()
            return
        }
        isTracking = true
        clManager.startUpdatingLocation()
        startActivityDetection()
    }

    func stopTracking() {
        isTracking = false
        clManager.stopUpdatingLocation()
        motionManager.stopActivityUpdates()
    }

    func startPassiveMonitoring() {
        clManager.startMonitoringSignificantLocationChanges()
    }

    func flushGPSBuffer() -> [CLLocation] {
        let buffer = gpsBuffer
        gpsBuffer.removeAll()
        return buffer
    }

    private func startActivityDetection() {
        guard CMMotionActivityManager.isActivityAvailable() else { return }
        motionManager.startActivityUpdates(to: .main) { [weak self] activity in
            guard let activity else { return }
            let previous = self?.currentActivityType
            let newType: ActivityType
            if activity.running {
                newType = .run
            } else if activity.walking {
                newType = .walk
            } else {
                newType = .unknown
            }
            self?.currentActivityType = newType
            if previous != newType {
                NotificationCenter.default.post(name: .activityTypeDidChange, object: nil, userInfo: ["type": newType])
            }
        }
    }
}

extension LocationManager: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        currentLocation = location
        gpsBuffer.append(contentsOf: locations)

        // Post notification so views can react (e.g., clear fog)
        NotificationCenter.default.post(
            name: .locationDidUpdate,
            object: nil,
            userInfo: ["location": location]
        )
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("[LocationManager] Error: \(error.localizedDescription)")
    }
}
