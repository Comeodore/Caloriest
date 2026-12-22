import XCTest
@testable import Caloriest

@MainActor
final class WeighInScheduleTests: BaseTestCase {

    private func reminder(
        enabled: Bool = true,
        cadence: WeighInReminder.Cadence,
        hour: Int = 9,
        minute: Int = 0,
        anchorDay: CalendarDay
    ) -> WeighInReminder {
        WeighInReminder(enabled: enabled, cadence: cadence, hour: hour, minute: minute, anchorDay: anchorDay)
    }

    private func date(year: Int, month: Int, day: Int, hour: Int = 0, minute: Int = 0) throws -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        return try XCTUnwrap(AppCalendar.shared.date(from: components))
    }

    func test_identifier_formatsAsWeighinDotIsoDotHHmm_zeroPadded_expectedFromSpec() throws {
        let identifier = try WeighInSchedule.identifier(for: date(year: 2026, month: 1, day: 31, hour: 9, minute: 0))
        XCTAssertEqual(
            identifier, "weighin.2026-01-31.0900",
            "Spec (handoff): 'SHAPE CHANGED LAST ROUND: weighin.YYYY-MM-DD.HHmm zero-padded'. Catches: a " +
                "missing leading zero on a single-digit hour/minute, or the ISO day segment reformatted."
        )
    }

    func test_identifier_sameDayDifferentTimes_produceDifferentIds_expectedFromSpec() throws {
        let morning = try WeighInSchedule.identifier(for: date(year: 2026, month: 1, day: 31, hour: 9, minute: 0))
        let evening = try WeighInSchedule.identifier(for: date(year: 2026, month: 1, day: 31, hour: 18, minute: 30))
        XCTAssertNotEqual(
            morning, evening,
            "Spec: the identifier must be unique per (day, time), because a time change must be seen as a " +
                "distinct pending request rather than colliding with the old time's id. Catches: an identifier " +
                "that drops the HHmm suffix and collides on the day alone."
        )
    }

    func test_identifier_midnight_formatsAs0000_boundary_expectedFromSpec() throws {
        let identifier = try WeighInSchedule.identifier(for: date(year: 2026, month: 1, day: 1, hour: 0, minute: 0))
        XCTAssertEqual(
            identifier, "weighin.2026-01-01.0000",
            "Boundary: hour 0 / minute 0 must render as the zero-padded '0000', not an empty or single-digit " +
                "string. Catches: a String(format:) using %d instead of %02d, which would print '00' or '0'."
        )
    }

    func test_identifier_hasWeighinPrefix_invariant_expectedFromSpec() throws {
        let identifier = try WeighInSchedule.identifier(for: date(year: 2026, month: 5, day: 5, hour: 6, minute: 6))
        XCTAssertTrue(
            identifier.hasPrefix(WeighInSchedule.identifierPrefix),
            "Spec (docs/decisions/weigh-in-reminders.md): 'all requests live under the weighin. prefix ... " +
                "removal is always prefix-scoped'. Catches: the prefix constant and the identifier builder " +
                "drifting apart."
        )
    }

    func test_repeatingIdentifier_isWeighinDotRepeating_expectedFromSpec() {
        XCTAssertEqual(
            WeighInSchedule.repeatingIdentifier, "weighin.repeating",
            "Spec: the single repeating-trigger request's fixed id. Catches: an accidental rename that would " +
                "desync the scheduler's stale-id filtering from the identifier it itself schedules."
        )
    }

    func test_triggerComponents_carriesOnlyYearMonthDayHourMinute_expectedFromSpec() throws {
        let components = try WeighInSchedule.triggerComponents(for: date(year: 2026, month: 3, day: 15, hour: 8, minute: 45))
        XCTAssertEqual(components.year, 2026)
        XCTAssertEqual(components.month, 3)
        XCTAssertEqual(components.day, 15)
        XCTAssertEqual(components.hour, 8)
        XCTAssertEqual(components.minute, 45)
        XCTAssertNil(
            components.second,
            "Spec (handoff): 'triggerComponents carries y/m/d/h/min only'. Requesting exactly those five " +
                "fields from Calendar.dateComponents(_:from:) leaves every unrequested field (second, weekday, " +
                "...) nil. Catches: over-fetching components that a UNCalendarNotificationTrigger would then " +
                "over-constrain against (e.g. pinning to today's specific second)."
        )
        XCTAssertNil(components.weekday)
    }

    func test_weekdayOf_knownMonday_returns2_expectedFromSpec() {
        XCTAssertEqual(
            WeighInSchedule.weekday(of: CalendarDay(year: 2026, month: 8, day: 24)), 2,
            "Independently verified against Foundation's Gregorian weekday component (1 = Sunday ... " +
                "7 = Saturday): 2026-08-24 is a Monday, weekday 2. Catches: an off-by-one weekday convention " +
                "or the firstWeekday=2 calendar setting being misread as shifting the raw .weekday component " +
                "(it does not — firstWeekday only affects weekOfYear, not .weekday itself)."
        )
    }

    func test_repeatingComponents_daily_setsHourMinuteOnly_expectedFromSpec() {
        let anchor = CalendarDay(year: 2026, month: 6, day: 10)
        let components = WeighInSchedule.repeatingComponents(for: reminder(cadence: .daily, hour: 7, minute: 15, anchorDay: anchor))
        XCTAssertEqual(components?.hour, 7)
        XCTAssertEqual(components?.minute, 15)
        XCTAssertNil(components?.day, "Spec: .daily fires every day, so no day/weekday constraint is set.")
        XCTAssertNil(components?.weekday)
    }

    func test_repeatingComponents_weekly_addsWeekdayConstraint_expectedFromSpec() {
        let anchor = CalendarDay(year: 2026, month: 6, day: 10)
        let components = WeighInSchedule.repeatingComponents(
            for: reminder(cadence: .weekly(weekday: 4), hour: 7, minute: 15, anchorDay: anchor)
        )
        XCTAssertEqual(components?.weekday, 4, "Catches: the weekday from the cadence not reaching the trigger components.")
        XCTAssertNil(components?.day)
    }

    func test_repeatingComponents_monthlyAnchorDay28_setsDayConstraint_boundary_expectedFromSpec() {
        let anchor = CalendarDay(year: 2026, month: 6, day: 28)
        let components = WeighInSchedule.repeatingComponents(for: reminder(cadence: .monthly, anchorDay: anchor))
        XCTAssertEqual(
            components?.day, 28,
            "Spec (docs/decisions/weigh-in-reminders.md): 'monthly-with-day<=28 use ONE repeating trigger'. " +
                "28 is the inclusive boundary that still qualifies. Catches: an off-by-one that excludes day 28."
        )
    }

    func test_repeatingComponents_monthlyAnchorDay29_returnsNil_boundary_expectedFromSpec() {
        let anchor = CalendarDay(year: 2026, month: 6, day: 29)
        let components = WeighInSchedule.repeatingComponents(for: reminder(cadence: .monthly, anchorDay: anchor))
        XCTAssertNil(
            components,
            "Spec (docs/decisions/weigh-in-reminders.md): day >= 29 must fall through to the pre-scheduled " +
                "one-shot path because 'a repeating calendar trigger with day 31 skips short months'. Catches: " +
                "the monthlyRepeatingDayLimit boundary drifting to 29, which would wrongly still use the " +
                "single repeating trigger for a day that can be skipped."
        )
    }

    func test_repeatingComponents_everyDays1_collapsesToDaily_expectedFromSpec() {
        let anchor = CalendarDay(year: 2026, month: 6, day: 10)
        let components = WeighInSchedule.repeatingComponents(
            for: reminder(cadence: .everyDays(1), hour: 7, minute: 15, anchorDay: anchor)
        )
        XCTAssertEqual(
            components?.hour, 7,
            "Spec (docs/decisions/weigh-in-reminders.md): 'everyDays(1)/everyWeeks(1) deliberately collapse " +
                "onto the repeating trigger (they ARE daily/weekly) — pre-scheduling n=1 would silently stop " +
                "after 30 occurrences'."
        )
        XCTAssertEqual(components?.minute, 15)
        XCTAssertNil(components?.day, "Collapsing to the daily shape means no day/weekday constraint either.")
        XCTAssertNil(components?.weekday)
    }

    func test_repeatingComponents_everyDays3_returnsNil_expectedFromSpec() {
        let anchor = CalendarDay(year: 2026, month: 6, day: 10)
        let components = WeighInSchedule.repeatingComponents(for: reminder(cadence: .everyDays(3), anchorDay: anchor))
        XCTAssertNil(
            components,
            "Spec: n >= 2 every-N-days cadences are 'inexpressible as calendar triggers' and must fall through " +
                "to the pre-scheduled one-shot path. Catches: the guard incorrectly admitting n > 1."
        )
    }

    func test_repeatingComponents_everyWeeks1_addsAnchorWeekday_expectedFromSpec() {
        let anchor = CalendarDay(year: 2026, month: 8, day: 24)
        let components = WeighInSchedule.repeatingComponents(for: reminder(cadence: .everyWeeks(1), anchorDay: anchor))
        XCTAssertEqual(
            components?.weekday, 2,
            "Spec: .everyWeeks(1) IS weekly, anchored to the day the settings were saved (2026-08-24, a " +
                "Monday, weekday 2). Catches: the collapse path forgetting to set the weekday constraint, " +
                "which would silently fire daily instead of weekly."
        )
        XCTAssertNil(components?.day)
    }

    func test_repeatingComponents_everyWeeks2_returnsNil_expectedFromSpec() {
        let anchor = CalendarDay(year: 2026, month: 8, day: 24)
        let components = WeighInSchedule.repeatingComponents(for: reminder(cadence: .everyWeeks(2), anchorDay: anchor))
        XCTAssertNil(components, "Spec: n >= 2 every-N-weeks cadences also fall through to the pre-scheduled path.")
    }

    func test_usesRepeatingTrigger_daily_isTrue_expectedFromSpec() {
        let anchor = CalendarDay(year: 2026, month: 6, day: 10)
        XCTAssertTrue(WeighInSchedule.usesRepeatingTrigger(reminder(cadence: .daily, anchorDay: anchor)))
    }

    func test_usesRepeatingTrigger_everyDays3_isFalse_expectedFromSpec() {
        let anchor = CalendarDay(year: 2026, month: 6, day: 10)
        XCTAssertFalse(
            WeighInSchedule.usesRepeatingTrigger(reminder(cadence: .everyDays(3), anchorDay: anchor)),
            "Catches: usesRepeatingTrigger inverted or hardcoded true regardless of repeatingComponents' result."
        )
    }

    func test_nextOccurrences_daily_afterExactlyTheFireTime_skipsToTheFollowingDay_boundary_expectedFromSpec() throws {
        let anchor = CalendarDay(year: 2026, month: 8, day: 24)
        let after = try date(year: 2026, month: 8, day: 24, hour: 9, minute: 30)
        let occurrences = WeighInSchedule.nextOccurrences(
            of: reminder(cadence: .daily, hour: 9, minute: 30, anchorDay: anchor),
            after: after,
            limit: 5
        )
        XCTAssertEqual(occurrences.count, 5, "Spec (handoff): 'count == limit'.")
        let first = AppCalendar.shared.dateComponents([.year, .month, .day, .hour, .minute], from: occurrences[0])
        XCTAssertEqual(
            first.day, 25,
            "Spec (handoff): 'nextOccurrences: strictly > after'. 'after' is exactly 2026-08-24 09:30, the " +
                "same instant as a would-be same-day fire, so the first result must be the FOLLOWING day, not " +
                "today. Catches: an inclusive '>=' search that would return today's already-passed instant."
        )
        XCTAssertEqual(first.hour, 9)
        XCTAssertEqual(first.minute, 30)
        for occurrence in occurrences {
            let components = AppCalendar.shared.dateComponents([.hour, .minute], from: occurrence)
            XCTAssertEqual(components.hour, 9, "Every daily occurrence must preserve the configured hour.")
            XCTAssertEqual(components.minute, 30)
        }
    }

    func test_nextOccurrences_weekly_afterExactlyTheFireTime_skipsToTheFollowingWeek_boundary_expectedFromSpec() throws {
        let anchor = CalendarDay(year: 2026, month: 8, day: 24)
        let after = try date(year: 2026, month: 8, day: 24, hour: 9, minute: 0)
        let occurrences = WeighInSchedule.nextOccurrences(
            of: reminder(cadence: .weekly(weekday: 2), hour: 9, minute: 0, anchorDay: anchor),
            after: after,
            limit: 1
        )
        let first = try XCTUnwrap(occurrences.first)
        let components = AppCalendar.shared.dateComponents([.year, .month, .day], from: first)
        XCTAssertEqual(
            components.day, 31,
            "'after' is exactly on a matching Monday at the exact fire time; strict '>' search must skip to " +
                "the FOLLOWING Monday, 7 days later (2026-08-31), not return today's already-passed instant."
        )
        XCTAssertEqual(components.month, 8)
        XCTAssertEqual(components.year, 2026)
    }

    func test_nextOccurrences_everyDays3_afterExactlyAnchor_startsAtAnchorPlus3Days_expectedFromSpec() throws {
        let anchor = CalendarDay(year: 2026, month: 8, day: 1)
        let after = try date(year: 2026, month: 8, day: 1, hour: 9, minute: 0)
        let occurrences = WeighInSchedule.nextOccurrences(
            of: reminder(cadence: .everyDays(3), hour: 9, minute: 0, anchorDay: anchor),
            after: after,
            limit: 3
        )
        XCTAssertEqual(occurrences.count, 3)
        let days = occurrences.map { AppCalendar.shared.component(.day, from: $0) }
        XCTAssertEqual(
            days, [4, 7, 10],
            "Spec (handoff): 'everyDays(3) strides off anchorDay'. Hand-derived: dayGap from anchor to 'after' " +
                "(the anchor instant itself) is 0, so the stride index starts at 0; the candidate AT the " +
                "anchor itself is not '> after' (equal, excluded), so results begin at anchor + 1x3 = Aug 4, " +
                "then Aug 7, Aug 10. Catches: an off-by-one stride index that would start at Aug 1 (re-firing " +
                "at the anchor) or Aug 7 (skipping Aug 4)."
        )
    }

    func test_nextOccurrences_everyDays3_afterMidStride_skipsToNextMultipleAboveAfter_expectedFromSpec() throws {
        let anchor = CalendarDay(year: 2026, month: 8, day: 1)
        let after = try date(year: 2026, month: 8, day: 5, hour: 9, minute: 0)
        let occurrences = WeighInSchedule.nextOccurrences(
            of: reminder(cadence: .everyDays(3), hour: 9, minute: 0, anchorDay: anchor),
            after: after,
            limit: 2
        )
        let days = occurrences.map { AppCalendar.shared.component(.day, from: $0) }
        XCTAssertEqual(
            days, [7, 10],
            "Hand-derived: dayGap from anchor (Aug 1) to 'after' (Aug 5) is 4 days; ceil(4/3) = 2, so the " +
                "stride starts at anchor + 2x3 = Aug 7 (skipping the un-elapsed Aug 4 occurrence entirely, " +
                "never generating and discarding it). Catches: a floor instead of a ceiling in the initial " +
                "index computation, which would wrongly re-derive and then filter out Aug 4."
        )
    }

    func test_nextOccurrences_monthly_anchorDay31_clampsToFebruaryLength_expectedFromSpec() throws {
        let anchor = CalendarDay(year: 2026, month: 1, day: 31)
        let after = try date(year: 2026, month: 1, day: 31, hour: 8, minute: 0)
        let occurrences = WeighInSchedule.nextOccurrences(
            of: reminder(cadence: .monthly, hour: 9, minute: 0, anchorDay: anchor),
            after: after,
            limit: 3
        )
        let days = occurrences.map { AppCalendar.shared.dateComponents([.month, .day], from: $0) }
        XCTAssertEqual(occurrences.count, 3)
        XCTAssertEqual(days[0].month, 1)
        XCTAssertEqual(days[0].day, 31, "January (31 days) needs no clamp.")
        XCTAssertEqual(
            days[1].month, 2
        )
        XCTAssertEqual(
            days[1].day, 28,
            "Spec (docs/decisions/weigh-in-reminders.md): 'the Domain math clamps to month length instead' " +
                "when a repeating trigger would skip the month. 2026 is not a leap year, so Feb clamps anchor " +
                "day 31 down to 28. Catches: an unclamped day 31 rolling over into March 3, or a hardcoded " +
                "clamp to 28 that would be wrong in a leap year."
        )
        XCTAssertEqual(days[2].month, 3)
        XCTAssertEqual(days[2].day, 31, "March (31 days) needs no clamp, sandwiched between the two clamped-or-not months.")
    }

    func test_nextOccurrences_monthly_anchorDay31_leapYearFebruary_clampsTo29_expectedFromSpec() throws {
        let anchor = CalendarDay(year: 2028, month: 1, day: 31)
        let after = try date(year: 2028, month: 1, day: 31, hour: 8, minute: 0)
        let occurrences = WeighInSchedule.nextOccurrences(
            of: reminder(cadence: .monthly, hour: 9, minute: 0, anchorDay: anchor),
            after: after,
            limit: 2
        )
        let secondComponents = try XCTUnwrap(occurrences.dropFirst().first)
        let components = AppCalendar.shared.dateComponents([.year, .month, .day], from: secondComponents)
        XCTAssertEqual(components.year, 2028)
        XCTAssertEqual(components.month, 2)
        XCTAssertEqual(
            components.day, 29,
            "2028 is a leap year (independently verified: 2028 / 4 == 0 and not a century year), so February " +
                "has 29 days and the anchor day 31 clamps to 29, not the non-leap-year 28. Catches: a hardcoded " +
                "28 that ignores the leap-year rule entirely."
        )
    }

    func test_nextOccurrences_dstCrossing_preservesWallClockHour_expectedFromSpec() throws {
        guard let transition = TimeZone.current.nextDaylightSavingTimeTransition(
            after: Date(timeIntervalSince1970: 1_700_000_000)
        ) else {
            throw XCTSkip("Current TimeZone \(TimeZone.current.identifier) observes no DST transition to test against.")
        }
        let calendar = AppCalendar.shared
        let today = calendar.startOfDay(for: transition)
        let anchorInstant = try XCTUnwrap(calendar.date(byAdding: .day, value: -5, to: today))
        let anchorDay = CalendarDay(date: anchorInstant, timeZone: .current)

        let occurrences = WeighInSchedule.nextOccurrences(
            of: reminder(cadence: .everyDays(3), hour: 9, minute: 0, anchorDay: anchorDay),
            after: anchorInstant,
            limit: 5
        )

        XCTAssertFalse(occurrences.isEmpty, "Sanity: the stride must actually produce occurrences to check.")
        for occurrence in occurrences {
            let components = calendar.dateComponents([.hour, .minute], from: occurrence)
            XCTAssertEqual(
                components.hour, 9,
                "Spec (docs/decisions/weigh-in-reminders.md): 'UNTimeIntervalNotificationTrigger anchors to " +
                    "schedule time and drifts across DST — rejected'. The strided occurrences must keep the " +
                    "configured wall-clock hour even for an occurrence that falls on the far side of a DST " +
                    "transition. Catches: computing occurrences via a raw addingTimeInterval(n * 86400) instead " +
                    "of calendar.date(byAdding: .day, ...), which would drift the hour by the DST offset."
            )
            XCTAssertEqual(components.minute, 0)
        }
    }

    func test_afterALoggedWeight_theNextReminderBelongsToTheNextDay_whichStartsAtFour() throws {
        let calendar = AppCalendar.shared
        func time(_ day: Int, _ hour: Int) throws -> Date {
            try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 6, day: day, hour: hour)))
        }
        func next(at hour: Int, loggedAt now: Date) -> Date? {
            let anchor = CalendarDay(year: 2026, month: 6, day: 1)
            let reminder = WeighInReminder(enabled: true, cadence: .daily, hour: hour, minute: 0, anchorDay: anchor)
            return WeighInSchedule.nextFireDate(of: reminder, after: WeighInSchedule.start(loggedToday: true, now: now))
        }

        XCTAssertEqual(next(at: 7, loggedAt: try time(10, 6)), try time(11, 7))
        XCTAssertEqual(next(at: 7, loggedAt: try time(11, 1)), try time(11, 7), "At 01:00 the weight belongs to the 10th")
        XCTAssertEqual(next(at: 4, loggedAt: try time(10, 6)), try time(11, 4))
        XCTAssertEqual(next(at: 1, loggedAt: try time(10, 6)), try time(12, 1), "01:00 on the 11th is still the 10th")
    }

    func test_prescheduleLimit_is30_expectedFromSpec() {
        XCTAssertEqual(
            WeighInSchedule.prescheduleLimit, 30,
            "Spec (docs/decisions/weigh-in-reminders.md): 'Budget: 30 of the 64 system-wide pending slots'. " +
                "Catches: the budget constant drifting away from the documented figure."
        )
    }

    func test_monthlyRepeatingDayLimit_is28_expectedFromSpec() {
        XCTAssertEqual(
            WeighInSchedule.monthlyRepeatingDayLimit, 28,
            "Spec (docs/features/weight.md Reminders): 'monthly-with-day<=28 use ONE repeating trigger'."
        )
    }
}
