import UserNotifications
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

    private func assertNonAuthorizedStatusCancelsAllWithoutScheduling(
        _ status: UNAuthorizationStatus,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        let center = MockWeighInNotificationCenter()
        center.status = status
        center.seedPending(["weighin.repeating"])
        let scheduler = WeighInReminderScheduler(center: center)

        await scheduler.sync(reminder(enabled: true, cadence: .daily))

        XCTAssertTrue(
            center.scheduledCalls.isEmpty,
            "Spec (docs/decisions/weigh-in-reminders.md): 'only .authorized delivers'. Status \(status) must " +
                "never schedule anything. Catches: the authorization gate treating a non-authorized status as " +
                "good enough to proceed.",
            file: file, line: line
        )
        XCTAssertEqual(
            center.removedCalls, [["weighin.repeating"]],
            "A non-authorized status must still cancel any stale pending requests, exactly like the disabled " +
                "path.",
            file: file, line: line
        )
    }

    func test_authorizationStatus_forwardsToCenter_expectedFromSpec() async {
        let center = MockWeighInNotificationCenter()
        center.status = .denied
        let scheduler = WeighInReminderScheduler(center: center)

        let status = await scheduler.authorizationStatus()

        XCTAssertEqual(status, .denied, "The scheduler is a thin pass-through onto the injected center.")
        XCTAssertEqual(center.authorizationStatusCallCount, 1)
    }

    func test_requestAuthorization_forwardsToCenter_expectedFromSpec() async {
        let center = MockWeighInNotificationCenter()
        center.requestAuthorizationResult = false
        let scheduler = WeighInReminderScheduler(center: center)

        let granted = await scheduler.requestAuthorization()

        XCTAssertFalse(granted, "The scheduler must surface exactly what the center returns, not hardcode true.")
        XCTAssertEqual(center.requestAuthorizationCallCount, 1)
    }

    func test_sync_disabled_cancelsAllOnly_neverSchedules_expectedFromSpec() async {
        let center = MockWeighInNotificationCenter()
        center.seedPending(["weighin.repeating", "weighin.2026-01-01.0900", "foreign.notification"])
        let scheduler = WeighInReminderScheduler(center: center)

        await scheduler.sync(reminder(enabled: false, cadence: .daily))

        XCTAssertTrue(
            center.scheduledCalls.isEmpty,
            "Spec (docs/features/weight.md Reminders): 'disabled -> cancelAll only'."
        )
        XCTAssertEqual(center.removedCalls.count, 1)
        XCTAssertEqual(
            Set(center.removedCalls[0]), Set(["weighin.repeating", "weighin.2026-01-01.0900"]),
            "Only the weighin.-prefixed identifiers are cancelled; a foreign notification must never be " +
                "touched. Catches: cancelAll passing the unfiltered pending list straight to remove(identifiers:)."
        )
    }

    func test_sync_denied_cancelsAllZeroSchedules_expectedFromSpec() async {
        await assertNonAuthorizedStatusCancelsAllWithoutScheduling(.denied)
    }

    func test_sync_notDetermined_cancelsAllZeroSchedules_expectedFromSpec() async {
        await assertNonAuthorizedStatusCancelsAllWithoutScheduling(.notDetermined)
    }

    func test_sync_provisional_cancelsAllZeroSchedules_expectedFromSpec() async {
        await assertNonAuthorizedStatusCancelsAllWithoutScheduling(.provisional)
    }

    func test_sync_ephemeral_cancelsAllZeroSchedules_expectedFromSpec() async {
        await assertNonAuthorizedStatusCancelsAllWithoutScheduling(.ephemeral)
    }

    func test_sync_repeatingCadence_schedulesExactlyOneRepeatingTrigger_removesStaleOneShots_expectedFromSpec() async {
        let center = MockWeighInNotificationCenter()
        center.seedPending(["weighin.2026-01-01.0900", "weighin.2026-01-04.0900"])
        let scheduler = WeighInReminderScheduler(center: center)

        await scheduler.sync(reminder(cadence: .daily))

        XCTAssertEqual(
            center.scheduledCalls.count, 1,
            "Spec (docs/decisions/weigh-in-reminders.md): 'Hybrid triggers ... use ONE repeating " +
                "UNCalendarNotificationTrigger'."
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

    func test_sync_customCadence_schedulesThirtyOneShots_repeatsFalse_expectedFromSpec() async {
        let center = MockWeighInNotificationCenter()
        let scheduler = WeighInReminderScheduler(center: center)

        await scheduler.sync(reminder(cadence: .everyDays(3)))

        XCTAssertEqual(
            center.scheduledCalls.count, WeighInSchedule.prescheduleLimit,
            "Spec (docs/decisions/weigh-in-reminders.md): 'pre-schedule the next 30 one-shot requests'."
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

    func test_sync_topUpIdempotency_secondSyncWithSamePendingSet_addsNothing_expectedFromSpec() async {
        let center = MockWeighInNotificationCenter()
        let scheduler = WeighInReminderScheduler(center: center)
        let customReminder = reminder(cadence: .everyDays(3))

        await scheduler.sync(customReminder)
        let scheduledAfterFirstSync = center.scheduledCalls.count
        XCTAssertEqual(scheduledAfterFirstSync, WeighInSchedule.prescheduleLimit, "Precondition: the first sync populated the full budget.")

        await scheduler.sync(customReminder)

        XCTAssertEqual(
            center.scheduledCalls.count, scheduledAfterFirstSync,
            "Spec (handoff): 'top-up idempotency (second sync same pending set -> adds nothing)'. Catches: " +
                "syncPrescheduled re-scheduling identifiers that are already pending instead of skipping them " +
                "via the existing-set check."
        )
    }

    func test_sync_timeChange_fullIdSetSwap_removesAllOldAddsAllNew_expectedFromSpec() async {
        let center = MockWeighInNotificationCenter()
        let scheduler = WeighInReminderScheduler(center: center)
        let morningReminder = reminder(cadence: .everyDays(3), hour: 9, minute: 0)
        let eveningReminder = reminder(cadence: .everyDays(3), hour: 18, minute: 30)

        await scheduler.sync(morningReminder)
        let scheduledAfterFirstSync = center.scheduledCalls.count

        await scheduler.sync(eveningReminder)

        XCTAssertEqual(
            center.removedCalls.count, 1,
            "Spec (handoff): 'time change -> full id-set swap (all 30 old removed, all 30 new added) — the " +
                "B2 regression test'. A pure time change makes every old identifier's HHmm suffix stale."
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

    func test_cancelAll_removesOnlyWeighinPrefixedIdentifiers_foreignIdentifierSurvives_expectedFromSpec() async {
        let center = MockWeighInNotificationCenter()
        center.seedPending(["weighin.repeating", "some.other.app.notification"])
        let scheduler = WeighInReminderScheduler(center: center)

        await scheduler.cancelAll()

        XCTAssertEqual(
            center.removedCalls, [["weighin.repeating"]],
            "Spec (docs/decisions/weigh-in-reminders.md): 'removal is always prefix-scoped, never " +
                "removeAllPendingNotificationRequests (future features own their own notifications)'. Catches: " +
                "cancelAll passing the entire unfiltered pending list, which would delete a foreign notification."
        )
    }

    func test_cancelAll_onlyForeignIdentifiersPending_neverCallsRemove_expectedFromSpec() async {
        let center = MockWeighInNotificationCenter()
        center.seedPending(["some.other.app.notification"])
        let scheduler = WeighInReminderScheduler(center: center)

        await scheduler.cancelAll()

        XCTAssertTrue(
            center.removedCalls.isEmpty,
            "Spec: with nothing weighin.-prefixed pending, cancelAll must not call remove(identifiers:) at " +
                "all, not even with an empty array. Catches: the 'guard !scheduled.isEmpty' short-circuit being " +
                "dropped, which would issue a pointless remove call."
        )
    }
}
