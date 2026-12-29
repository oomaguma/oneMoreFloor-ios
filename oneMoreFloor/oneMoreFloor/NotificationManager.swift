// NotificationManager.swift
// Local notifications only (nothing leaves the device). Three kinds:
//   • "hero fell"   — the offline sim predicts a death while you're away.
//   • "camp report" — the hero climbed for the whole offline window (4h, or
//     24h with Night Watch) and offline progress has stopped. A positive
//     "come see what you got" ping rather than a guilt trip, so it fits the
//     engagement chart's "no guilt mechanics" rule.
//   • "last door"   — a hero on a journey will reach THE LAST FLOOR and wait
//     there, because nobody should sleep through their own ending.
// Only one is ever scheduled per trip to the background (see GameView).

import UserNotifications

final class NotificationManager {
    static let shared = NotificationManager()
    private let deathNotificationID = "hero.death"
    private let campReportID = "hero.campReport"
    private let lastDoorID = "hero.lastDoor"

    private init() {}

    func requestPermission() {
        // The only callers are the NOTIFY ME soft asks, so the answer to iOS's
        // dialog tells us whether the soft ask actually converts.
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
            Analytics.notificationAskAnswered(granted: granted)
        }
    }

    /// True while iOS has never asked for notification permission. iOS shows its
    /// system dialog only once per install, so we only offer our own soft ask
    /// ("Want a heads-up next time?") while a "yes" can still reach that dialog.
    func canAskForPermission() async -> Bool {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus == .notDetermined
    }

    func scheduleDeathNotification(in seconds: Double, characterName: String) {
        guard seconds > 1 else { return }

        let content = UNMutableNotificationContent()
        // Informative, not guilt-tripping: say what happened and that their
        // banked progress is safe (the engagement chart's "guilt mechanics" row).
        content.title = "\(characterName) fell in the dungeon"
        content.body = "Banked gold and upgrades are safe. Jump back in whenever you're ready."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        let request = UNNotificationRequest(identifier: deathNotificationID, content: content, trigger: trigger)

        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [deathNotificationID])
        center.add(request)
    }

    /// The hero's offline window is full: everything earned is waiting.
    /// Scheduled for exactly when offline progress stops, so the ping is true
    /// when it arrives ("the camp is full", not "please come back").
    func scheduleCampReport(in seconds: Double, characterName: String) {
        guard seconds > 1 else { return }

        let hours = Int((seconds / 3600).rounded())
        let content = UNMutableNotificationContent()
        content.title = "\(characterName)'s camp report is ready"
        content.body = "\(hours) hours of climbing while you were away. Your gold is banked and waiting."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        let request = UNNotificationRequest(identifier: campReportID, content: content, trigger: trigger)

        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [campReportID])
        center.add(request)
    }

    /// The hero gets to THE LAST FLOOR while the app is closed, and stops there.
    func scheduleLastDoor(in seconds: Double, characterName: String) {
        guard seconds > 1 else { return }

        let content = UNMutableNotificationContent()
        content.title = "\(characterName) has reached the last door"
        content.body = "They won't go in without you."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        let request = UNNotificationRequest(identifier: lastDoorID, content: content, trigger: trigger)

        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [lastDoorID])
        center.add(request)
    }

    /// Clears every kind; called whenever the player comes back.
    func cancelPendingNotifications() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [deathNotificationID, campReportID, lastDoorID])
    }
}
