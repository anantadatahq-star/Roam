import Foundation
import UserNotifications
import Observation

/// Handles local notifications in Echo's voice — daily reminders, streak savers,
/// post-walk follow-ups. No APNs / no remote push required.
@Observable
@MainActor
final class NotificationService {
    static let shared = NotificationService()

    private let center = UNUserNotificationCenter.current()
    private let defaults = UserDefaults.standard

    // Settings
    var dailyReminderEnabled: Bool {
        get { defaults.object(forKey: "notif.dailyReminder") as? Bool ?? true }
        set {
            defaults.set(newValue, forKey: "notif.dailyReminder")
            if newValue { scheduleDailyReminder() } else { cancelDailyReminder() }
        }
    }

    var streakSaverEnabled: Bool {
        get { defaults.object(forKey: "notif.streakSaver") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "notif.streakSaver") }
    }

    var dailyReminderHour: Int {
        get { defaults.object(forKey: "notif.dailyReminderHour") as? Int ?? 10 }
        set {
            defaults.set(newValue, forKey: "notif.dailyReminderHour")
            if dailyReminderEnabled { scheduleDailyReminder() }
        }
    }

    private(set) var authStatus: UNAuthorizationStatus = .notDetermined

    private init() {
        Task { await refreshAuthStatus() }
    }

    // MARK: - Permissions

    func requestPermission() async -> Bool {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            await refreshAuthStatus()
            return granted
        } catch {
            return false
        }
    }

    func refreshAuthStatus() async {
        let settings = await center.notificationSettings()
        authStatus = settings.authorizationStatus
    }

    // MARK: - Daily reminder

    /// Schedule a daily notification in Echo's voice.
    func scheduleDailyReminder() {
        cancelDailyReminder()
        guard dailyReminderEnabled else { return }

        let content = UNMutableNotificationContent()
        content.title = "Echo"
        content.body = Self.randomReminderText()
        content.sound = .default
        content.threadIdentifier = "echo.daily"

        var comps = DateComponents()
        comps.hour = dailyReminderHour
        comps.minute = 0

        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let request = UNNotificationRequest(
            identifier: "echo.daily.reminder",
            content: content,
            trigger: trigger
        )
        center.add(request)
    }

    func cancelDailyReminder() {
        center.removePendingNotificationRequests(withIdentifiers: ["echo.daily.reminder"])
    }

    // MARK: - Streak saver

    /// Schedule a one-time "don't break your streak" nudge if the user is on an active streak
    /// but hasn't walked in 5+ days. Called opportunistically from other code paths.
    func scheduleStreakSaverIfNeeded() {
        guard streakSaverEnabled else { return }
        let streak = RetentionStore.shared.currentStreak
        guard streak >= 2 else { return }

        // Schedule for tomorrow 11am
        var comps = DateComponents()
        comps.hour = 11
        comps.minute = 0
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        let triggerDate = Calendar.current.date(bySettingHour: 11, minute: 0, second: 0, of: tomorrow) ?? tomorrow

        let content = UNMutableNotificationContent()
        content.title = "Echo"
        content.body = "Still up for a walk this week. No pressure."
        content.sound = .default
        content.threadIdentifier = "echo.streak"

        let trigger = UNCalendarNotificationTrigger(
            dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: triggerDate),
            repeats: false
        )
        let request = UNNotificationRequest(
            identifier: "echo.streak.saver",
            content: content,
            trigger: trigger
        )
        center.add(request)
    }

    // MARK: - Post-walk follow-up

    /// After a walk, schedule a small follow-up notification ~20 hours later.
    func schedulePostWalkFollowUp() {
        let content = UNMutableNotificationContent()
        content.title = "Echo"
        content.body = "Yesterday was a good walk. Up for another?"
        content.sound = .default
        content.threadIdentifier = "echo.follow"

        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: 20 * 3600,  // 20 hours
            repeats: false
        )
        let request = UNNotificationRequest(
            identifier: "echo.follow.\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )
        center.add(request)
    }

    // MARK: - Copy

    private static func randomReminderText() -> String {
        let options = [
            "I'm around if you feel like a walk.",
            "Feels like a walking day.",
            "No agenda. Just a loop if you want one.",
            "I'll be here when you're ready.",
            "Small walk today?",
            "Fresh air is free."
        ]
        return options.randomElement() ?? options[0]
    }
}
