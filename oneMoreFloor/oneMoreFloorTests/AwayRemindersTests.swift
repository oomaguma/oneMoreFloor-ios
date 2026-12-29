//
//  AwayRemindersTests.swift
//  oneMoreFloorTests
//
//  The rules for the "come back" notifications. Getting these wrong wouldn't
//  crash anything, it would just annoy players at the wrong hour, so nobody
//  would ever file a bug. All pure functions: no real notifications are sent.
//

import Foundation
import Testing
@testable import oneMoreFloor

struct AwayRemindersTests {

    // MARK: - Helpers

    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/New_York")!
        return cal
    }

    private func date(_ month: Int, _ day: Int, _ hour: Int, year: Int = 2026) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    // MARK: - Timing

    @Test func threeRemindersThenSilence() {
        let plan = AwayReminders.plan(leavingAt: date(6, 10, 21), heroAlertAt: nil, calendar: calendar)
        #expect(plan.map(\.kind) == [.crate, .threeDays, .week])
        #expect(plan.map(\.when.day) == [11, 13, 17])
    }

    /// Whatever hour you leave, even just after midnight, nothing lands at night
    /// and no two reminders share a day.
    @Test(arguments: 0..<24) func alwaysEarlyEveningAndNeverTwoADay(hour: Int) {
        let plan = AwayReminders.plan(leavingAt: date(6, 10, hour), heroAlertAt: nil, calendar: calendar)
        #expect(plan.allSatisfy { $0.when.hour == 18 })
        #expect(Set(plan.map(\.when.day)).count == plan.count)
        // Never on the day the player was last here.
        #expect(plan.allSatisfy { $0.when.day != 10 })
    }

    @Test func remindersCrossIntoTheNewYear() {
        let plan = AwayReminders.plan(leavingAt: date(12, 30, 12), heroAlertAt: nil, calendar: calendar)
        #expect(plan.map(\.when.year) == [2026, 2027, 2027])
        #expect(plan.map(\.when.day) == [31, 2, 6])
    }

    /// No time zone in the plan means iOS uses wherever the phone is by then.
    @Test func remindersFollowThePhonesClock() {
        let plan = AwayReminders.plan(leavingAt: date(6, 10, 12), heroAlertAt: nil, calendar: calendar)
        #expect(plan.allSatisfy { $0.when.timeZone == nil })
    }

    // MARK: - Sharing a day with a hero alert

    @Test func aHeroAlertReplacesThatDaysReminder() {
        // Night Watch: the camp report comes 24 hours later, on crate day.
        let left = date(6, 10, 12)
        let plan = AwayReminders.plan(leavingAt: left, heroAlertAt: left.addingTimeInterval(24 * 3600), calendar: calendar)
        #expect(plan.map(\.kind) == [.threeDays, .week])
    }

    @Test func aHeroAlertTodayLeavesTheRemindersAlone() {
        let left = date(6, 10, 12)
        let plan = AwayReminders.plan(leavingAt: left, heroAlertAt: left.addingTimeInterval(3600), calendar: calendar)
        #expect(plan.count == 3)
    }

    // MARK: - Quiet hours

    @Test func nightAlertsWaitForTheMorning() {
        func held(_ d: Date) -> Date { AwayReminders.heldUntilMorning(d, calendar: calendar) }
        #expect(held(date(6, 10, 22)) == date(6, 11, 8))   // late evening: next morning
        #expect(held(date(6, 11, 3)) == date(6, 11, 8))    // small hours: same morning
        #expect(held(date(6, 11, 8)) == date(6, 11, 8))    // the edges are daytime
        #expect(held(date(6, 11, 21)) == date(6, 11, 21))
    }

    /// Falls at 11 PM, told at 8 AM: that's tomorrow's one notification.
    @Test func aHeldAlertCountsForTheDayItArrives() {
        let arrives = AwayReminders.heldUntilMorning(date(6, 10, 23), calendar: calendar)
        let plan = AwayReminders.plan(leavingAt: date(6, 10, 20), heroAlertAt: arrives, calendar: calendar)
        #expect(plan.map(\.kind) == [.threeDays, .week])
    }

    // MARK: - Asking

    @Test func weOnlyAskWhenAYesCanWorkAndNobodyHasAnswered() {
        func ask(optedIn: Bool = false, declined: Bool = false, on: Bool = true, blocked: Bool = false) -> Bool {
            AwayReminders.shouldAsk(optedIn: optedIn, declined: declined, notificationsOn: on, blockedByIOS: blocked)
        }
        #expect(ask())
        #expect(!ask(optedIn: true))
        #expect(!ask(declined: true))
        #expect(!ask(on: false))
        #expect(!ask(blocked: true))
    }
}
