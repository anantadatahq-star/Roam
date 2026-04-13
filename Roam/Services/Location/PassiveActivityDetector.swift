import Foundation
import CoreLocation
import CoreMotion
import Observation

extension Notification.Name {
    static let passiveWalkDidStart = Notification.Name("roam.passiveWalkDidStart")
    static let passiveWalkDidStop = Notification.Name("roam.passiveWalkDidStop")
}

/// Automatically detects when the user starts walking (without tapping "Start walking")
/// and triggers a full active tracking session. Uses CoreMotion's activity classifier
/// plus Core Location for the actual GPS.
///
/// Flow:
///   1. On app launch → register for significant location changes (low power)
///   2. CMMotionActivityManager continuously monitors for walking activity
///   3. When "walking" confidence becomes high → auto-start the tracking session
///   4. When stationary for 2+ minutes → auto-stop
@Observable
@MainActor
final class PassiveActivityDetector {
    static let shared = PassiveActivityDetector()

    private let motionManager = CMMotionActivityManager()
    private let locationManager = LocationManager.shared

    /// Whether passive detection is currently enabled.
    /// Defaults to ON. User can toggle in Settings.
    var isEnabled: Bool {
        get { UserDefaults.standard.object(forKey: "passiveDetectionEnabled") as? Bool ?? true }
        set {
            UserDefaults.standard.set(newValue, forKey: "passiveDetectionEnabled")
            if newValue {
                start()
            } else {
                stop()
            }
        }
    }

    /// True while the detector is actively monitoring.
    private(set) var isMonitoring = false

    /// True when a walk is currently auto-started (so we don't double-start).
    private(set) var hasAutoStartedSession = false

    // Debounce: require walking to be detected for N seconds before starting
    private var walkingDetectedAt: Date?
    private let walkingConfirmSeconds: TimeInterval = 15

    // Stop detection: require stationary for N seconds before stopping
    private var stationaryDetectedAt: Date?
    private let stationaryConfirmSeconds: TimeInterval = 120  // 2 minutes

    private init() {}

    // MARK: - Lifecycle

    /// Start passive monitoring. Call on app launch if enabled.
    func start() {
        guard isEnabled else { return }
        guard CMMotionActivityManager.isActivityAvailable() else {
            print("[Passive] CoreMotion not available")
            return
        }
        guard !isMonitoring else { return }

        isMonitoring = true
        locationManager.startPassiveMonitoring()

        motionManager.startActivityUpdates(to: .main) { [weak self] activity in
            guard let self, let activity else { return }
            self.handleActivity(activity)
        }

        print("[Passive] Monitoring started")
    }

    func stop() {
        motionManager.stopActivityUpdates()
        isMonitoring = false
        walkingDetectedAt = nil
        stationaryDetectedAt = nil
        print("[Passive] Monitoring stopped")
    }

    // MARK: - Activity handling

    private func handleActivity(_ activity: CMMotionActivity) {
        let now = Date()

        // Check if we're walking
        let isWalking = (activity.walking || activity.running)
                     && (activity.confidence == .medium || activity.confidence == .high)

        let isStationary = activity.stationary && (activity.confidence == .medium || activity.confidence == .high)

        if isWalking {
            // Reset stationary timer
            stationaryDetectedAt = nil

            if walkingDetectedAt == nil {
                walkingDetectedAt = now
            } else if !hasAutoStartedSession,
                      let walkStart = walkingDetectedAt,
                      now.timeIntervalSince(walkStart) >= walkingConfirmSeconds {
                // Confirmed walking — auto-start session
                autoStart()
            }
        } else if isStationary && hasAutoStartedSession {
            // Reset walking timer
            walkingDetectedAt = nil

            if stationaryDetectedAt == nil {
                stationaryDetectedAt = now
            } else if let stopStart = stationaryDetectedAt,
                      now.timeIntervalSince(stopStart) >= stationaryConfirmSeconds {
                // Confirmed stationary — auto-stop session
                autoStop()
            }
        }
    }

    // MARK: - Session hooks

    private func autoStart() {
        guard !hasAutoStartedSession else { return }
        hasAutoStartedSession = true
        print("[Passive] Auto-starting walk session")

        // Trigger the same flow as tapping "Start walking"
        locationManager.startTracking()
        EchoProactive.shared.startSession()
        ActivityStore.shared.startWalk()

        NotificationCenter.default.post(name: .passiveWalkDidStart, object: nil)
    }

    private func autoStop() {
        guard hasAutoStartedSession else { return }
        hasAutoStartedSession = false
        stationaryDetectedAt = nil
        walkingDetectedAt = nil
        print("[Passive] Auto-stopping walk session")

        locationManager.stopTracking()
        EchoProactive.shared.stopSession()
        ActivityStore.shared.stopWalk()

        NotificationCenter.default.post(name: .passiveWalkDidStop, object: nil)
    }

    /// Called when user manually starts a walk — tells passive detector to defer.
    func manualSessionStarted() {
        hasAutoStartedSession = true  // Treat as if we auto-started
    }

    /// Called when user manually stops.
    func manualSessionStopped() {
        hasAutoStartedSession = false
        walkingDetectedAt = nil
        stationaryDetectedAt = nil
    }
}
