import XCTest
@testable import Caloriest

@MainActor
final class WeighInReminderSchedulerTests: BaseTestCase {

    private let anchor = CalendarDay(year: 2026, month: 6, day: 10)

    private func reminder(
        enabled: Bool = true,
        cadence: WeighInReminder.Cadence,
        hour: Int = 9,
        minute: Int = 0
    ) -> WeighInReminder {
        WeighInReminder(enabled: enabled, cadence: cadence, hour: hour, minute: minute, anchorDay: anchor)
    }

    func test_disabledReminder_isCancelled_andOtherNotificationsStay() async {
        let center = MockWeighInNotificationCenter()
        center.seedPending(["weighin.repeating", "weighin.2026-01-01.0900", "foreign.notification"])
        let scheduler = WeighInReminderScheduler(center: center)

        await scheduler.sync(reminder(enabled: false, cadence: .daily))

        XCTAssertTrue(
            center.scheduledCalls.isEmpty,
            "A disabled reminder only cancels, it schedules nothing."
        )
        XCTAssertEqual(center.removedCalls.count, 1)
        XCTAssertEqual(
            Set(center.removedCalls[0]), Set(["weighin.repeating", "weighin.2026-01-01.0900"]),
            "Only the weighin.-prefixed identifiers are cancelled; a foreign notification must never be " +
                "touched. Catches: cancelAll passing the unfiltered pending list straight to remove(identifiers:)."
        )
    }

    func test_dailyReminder_isOneRepeatingNotification_andOldSingleOnesGo() async {
        let center = MockWeighInNotificationCenter()
        center.seedPending(["weighin.2026-01-01.0900", "weighin.2026-01-04.0900"])
        let scheduler = WeighInReminderScheduler(center: center)

        await scheduler.sync(reminder(cadence: .daily))

        XCTAssertEqual(
            center.scheduledCalls.count, 1,
            "A daily, weekly or monthly reminder uses ONE repeating UNCalendarNotificationTrigger."
        )
        XCTAssertEqual(center.scheduledCalls[0].identifier, WeighInSchedule.repeatingIdentifier)
        XCTAssertTrue(
            center.scheduledCalls[0].repeats,
            "Catches: the repeating request being scheduled with repeats: false, which would fire only once."
        )
        XCTAssertEqual(
            Set(center.removedCalls.flatMap(\.self)), Set(["weighin.2026-01-01.0900", "weighin.2026-01-04.0900"]),
            "Leftover one-shot requests from a prior custom cadence must be swept away when switching to a " +
                "repeating cadence. Catches: stale one-shot ids surviving alongside the new repeating trigger."
        )
    }

    func test_reminderEveryThreeDays_isThirtySingleNotifications() async {
        let center = MockWeighInNotificationCenter()
        let scheduler = WeighInReminderScheduler(center: center)

        await scheduler.sync(reminder(cadence: .everyDays(3)))

        XCTAssertEqual(
            center.scheduledCalls.count, WeighInSchedule.prescheduleLimit,
            "A custom cadence pre-schedules the next 30 one-shot requests."
        )
        XCTAssertTrue(
            center.scheduledCalls.allSatisfy { !$0.repeats },
            "Catches: a one-shot request scheduled with repeats: true, which would re-fire forever at the " +
                "first occurrence's time instead of following the striding schedule."
        )
        let identifiers = Set(center.scheduledCalls.map(\.identifier))
        XCTAssertEqual(
            identifiers.count, WeighInSchedule.prescheduleLimit, "All 30 scheduled identifiers must be distinct."
        )
        XCTAssertTrue(
            identifiers.allSatisfy { $0.hasPrefix(WeighInSchedule.identifierPrefix) && $0 != WeighInSchedule.repeatingIdentifier }
        )
    }

    func test_newTime_replacesEveryScheduledNotification() async {
        let center = MockWeighInNotificationCenter()
        let scheduler = WeighInReminderScheduler(center: center)
        let morningReminder = reminder(cadence: .everyDays(3), hour: 9, minute: 0)
        let eveningReminder = reminder(cadence: .everyDays(3), hour: 18, minute: 30)

        await scheduler.sync(morningReminder)
        let scheduledAfterFirstSync = center.scheduledCalls.count

        await scheduler.sync(eveningReminder)

        XCTAssertEqual(
            center.removedCalls.count, 1,
            "Regression: a time change swaps the full id set (all 30 old removed, all 30 new added). A pure time " +
                "change makes every old identifier's HHmm suffix stale."
        )
        XCTAssertEqual(
            center.removedCalls[0].count, WeighInSchedule.prescheduleLimit, "All 30 old identifiers must be removed in one call."
        )
        XCTAssertEqual(
            center.scheduledCalls.count - scheduledAfterFirstSync, WeighInSchedule.prescheduleLimit,
            "All 30 new identifiers (with the new HHmm suffix) must be scheduled fresh."
        )
        XCTAssertEqual(
            center.pendingStore.count, WeighInSchedule.prescheduleLimit,
            "The pending set after the swap must contain exactly the 30 new ids."
        )
        XCTAssertTrue(
            center.pendingStore.allSatisfy { $0.hasSuffix(".1830") },
            "Every surviving pending id must carry the new 18:30 suffix; none of the stale 09:00 ids may remain."
        )
    }

    func test_dayWithAWeight_isNotReminded_butTheNextDaysAre() async {
        let center = MockWeighInNotificationCenter()
        let scheduler = WeighInReminderScheduler(center: center)
        let daily = reminder(cadence: .daily, hour: 23, minute: 59)
        await scheduler.sync(daily)
        XCTAssertEqual(center.pendingStore, ["weighin.repeating"])

        await scheduler.sync(daily, loggedToday: true)

        let today = CalendarDay.today().iso
        XCTAssertEqual(center.pendingStore.count, 30)
        XCTAssertFalse(center.pendingStore.contains("weighin.repeating"))
        XCTAssertFalse(center.pendingStore.contains("weighin.\(today).2359"))
    }

    func test_dayWithoutAWeight_goesBackToTheEndlessReminder() async {
        let center = MockWeighInNotificationCenter()
        let scheduler = WeighInReminderScheduler(center: center)
        await scheduler.sync(reminder(cadence: .daily), loggedToday: true)

        await scheduler.sync(reminder(cadence: .daily), loggedToday: false)

        XCTAssertEqual(center.pendingStore, ["weighin.repeating"])
    }
}
