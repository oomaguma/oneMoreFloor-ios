// NotificationManager.swift
// Local notifications only (nothing leaves the device). Three kinds:
//   • "hero fell"   — the offline sim predicts a death while you're away.
//   • "camp report" — the hero climbed for the whole offline window (4h, or
//     24h with Night Watch) and offline progress has stopped. A positive
//     "come see what you got" ping rather than a guilt trip, so it fits the
//     engagement chart's "no guilt mechanics" rule.
//   • "last door"   — a hero on a journey will reach THE LAST FLOOR and wait
//     there, because nobody should sleep through their own ending.
// Only one of those is ever scheduled per trip to the background (see GameView).
//
// Players who said yes to reminders also get up to three invitations to come
// back, days later. Their wording, timing and rules live in AwayReminders.swift;
// this file only hands them to iOS.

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

    // MARK: - Reminders

    /// True when the player has told iOS no. Asking again does nothing then:
    /// only the iPhone's own Settings app can turn notifications back on.
    func isBlockedByIOS() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    /// The player said yes to reminders. If iOS has never asked, its dialog comes
    /// up now; if it already said yes, this passes straight through. The yes only
    /// counts if iOS agrees, so the switch in Settings never claims something
    /// that can't happen. Returns whether reminders are now on.
    func turnOnReminders() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let neverAsked = await canAskForPermission()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        // Same event as the other NOTIFY ME buttons, and only for a real answer.
        if neverAsked { Analytics.notificationAskAnswered(granted: granted) }
        UserDefaults.standard.set(granted, forKey: AwayReminders.optedInKey)
        return granted
    }

    /// Hand the planned reminders to iOS.
    func scheduleReminders(_ planned: [AwayReminders.Planned]) {
        for (index, reminder) in planned.enumerated() {
            let content = UNMutableNotificationContent()
            content.title = reminder.kind.title
            content.body = reminder.kind.body
            content.sound = .default

            var trigger: UNNotificationTrigger =
                UNCalendarNotificationTrigger(dateMatching: reminder.when, repeats: false)
            #if DEBUG
            // -debugReminderSeconds 10: 10, 20 and 30 seconds instead of days.
            let seconds = UserDefaults.standard.double(forKey: "debugReminderSeconds")
            if seconds > 0 {
                trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds * Double(index + 1), repeats: false)
            }
            #endif
            UNUserNotificationCenter.current().add(
                UNNotificationRequest(identifier: reminder.kind.notificationID, content: content, trigger: trigger))
        }
    }

    // MARK: - Hero alerts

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
    /// Scheduled for when offline progress stops (or the morning after), so the
    /// ping is true when it arrives ("the camp is full", not "please come back").
    /// `climbed` is how long the hero climbed, which a night's wait doesn't change.
    func scheduleCampReport(in seconds: Double, climbed: Double, characterName: String) {
        guard seconds > 1 else { return }

        let hours = Int((climbed / 3600).rounded())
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

    // MARK: - Coming back

    /// Clears every kind; called whenever the player comes back. Reminders that
    /// already arrived leave Notification Center too: they've done their job.
    func cancelPendingNotifications() {
        let reminderIDs = AwayReminders.Kind.allCases.map(\.notificationID)
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [deathNotificationID, campReportID, lastDoorID] + reminderIDs)
        center.removeDeliveredNotifications(withIdentifiers: reminderIDs)
    }
}
