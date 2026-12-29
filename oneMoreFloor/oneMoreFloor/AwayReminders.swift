// AwayReminders.swift
// The gentle "come back" notifications: one when tomorrow's supply crate is in,
// one after three days, one after a week, and then silence.
//
// These are different from the hero alerts in NotificationManager. An alert is
// news about something that just happened ("your hero fell"). A reminder is an
// invitation, and Apple's guideline 4.5.4 treats that kind as promotional: the
// player has to say yes to it in words that describe it, and has to be able to
// switch it off inside the game. So reminders have their own yes (`optedInKey`),
// given on the supply crate card or in Settings. Someone who only asked to hear
// when their hero falls never gets one.
//
// Everything is scheduled on the phone. Nothing is sent anywhere.

import Foundation

enum AwayReminders {

    // MARK: - The three reminders

    enum Kind: String, CaseIterable {
        case crate, threeDays, week

        /// How many calendar days after leaving it arrives.
        var daysAway: Int {
            switch self {
            case .crate:     1
            case .threeDays: 3
            case .week:      7
            }
        }

        var notificationID: String { "reminder.\(rawValue)" }

        // The wording has to be true whatever happened in the meantime: the hero
        // may have fallen, be waiting at the last door, or still be climbing. So
        // it only talks about what's certain: any day after you left has an
        // unopened crate, and banked gold is never lost.
        var title: String {
            switch self {
            case .crate:     "A new supply crate is in"
            case .threeDays: "One more floor?"
            case .week:      "It's gone quiet down here"
            }
        }

        var body: String {
            switch self {
            case .crate:     "Free gold, no strings attached. Well, one rope. It's a crate."
            case .threeDays: "The dungeon hasn't moved. Today's supply crate is waiting at the entrance."
            case .week:      "The monsters are getting comfortable. Your banked gold is safe, and this is our last knock."
            }
        }
    }

    // MARK: - When they arrive

    /// Early evening on the player's own clock: after work or school, and
    /// nowhere near anybody's night.
    static let hour = 18

    struct Planned: Equatable {
        let kind: Kind
        /// Year, month, day and hour with no time zone attached, so a player who
        /// flies somewhere still gets it at six in the evening, local time.
        let when: DateComponents
    }

    /// What to schedule for a player who leaves at `now`. Each reminder has a day
    /// of its own, so there is never more than one a day. If a hero alert is due
    /// on that same day it wins, because real news beats an invitation.
    /// Pure (dates passed in), so every rule here can be unit tested.
    static func plan(leavingAt now: Date, heroAlertAt: Date?, calendar: Calendar = .current) -> [Planned] {
        Kind.allCases.compactMap { kind in
            guard let day = calendar.date(byAdding: .day, value: kind.daysAway, to: now) else { return nil }
            if let heroAlertAt, calendar.isDate(heroAlertAt, inSameDayAs: day) { return nil }
            var when = calendar.dateComponents([.year, .month, .day], from: day)
            when.hour = hour
            return Planned(kind: kind, when: when)
        }
    }

    // MARK: - Quiet hours

    /// Hero alerts come whenever their moment comes, which used to include three
    /// in the morning. From 10 PM to 8 AM they wait: nothing in them is urgent,
    /// and a game that wakes people up gets its notifications switched off.
    static let nightStarts = 22
    static let morning = 8

    /// `date` itself in the daytime, or 8 AM of the coming morning at night.
    static func heldUntilMorning(_ date: Date, calendar: Calendar = .current) -> Date {
        let hour = calendar.component(.hour, from: date)
        guard hour >= nightStarts || hour < morning else { return date }
        return calendar.nextDate(after: date, matching: DateComponents(hour: morning, minute: 0),
                                 matchingPolicy: .nextTime) ?? date
    }

    // MARK: - The player's answer

    /// True once the player has said yes to reminders. Off until then.
    static let optedInKey = "com.oneMoreFloor.remindersOptedIn"
    /// They tapped NO THANKS on the crate card. We never ask there again;
    /// the switch in Settings stays.
    static let declinedKey = "com.oneMoreFloor.remindersDeclined"

    /// Whether the crate card may ask. Not if they've already answered, not if
    /// all notifications are switched off in Settings, and not if iOS has been
    /// told no, because then our button couldn't do anything.
    static func shouldAsk(optedIn: Bool, declined: Bool, notificationsOn: Bool, blockedByIOS: Bool) -> Bool {
        !optedIn && !declined && notificationsOn && !blockedByIOS
    }
}
