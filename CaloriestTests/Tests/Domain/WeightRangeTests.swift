import XCTest
@testable import Caloriest

@MainActor
final class WeightRangeTests: BaseTestCase {

    private func sample(_ date: Date, kg: Double = 70) throws -> WeightSample {
        let day = CalendarDay(date: date, timeZone: .current)
        return try XCTUnwrap(WeightSample(day: day, kg: kg))
    }

    private func noonDate(year: Int, month: Int, day: Int) throws -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = 12
        return try XCTUnwrap(AppCalendar.shared.date(from: components))
    }

    func test_title_matchesSegmentedControlLabels_expectedFromSpec() {
        XCTAssertEqual(WeightRange.week.title, "W",
                       "Spec (docs/features/weight.md): 'native segmented control, W · M · 6M · Y · All'.")
        XCTAssertEqual(WeightRange.month.title, "M")
        XCTAssertEqual(WeightRange.sixMonths.title, "6M")
        XCTAssertEqual(WeightRange.year.title, "Y")
        XCTAssertEqual(WeightRange.all.title, "All")
    }

    func test_usesMonthAxis_weekAndMonth_areFalse_expectedFromSpec() {
        XCTAssertFalse(WeightRange.week.usesMonthAxis,
                       "Spec: short ranges use a day/month axis label, not a bare-month one. Catches: the " +
                           "boolean flipped for the two short ranges.")
        XCTAssertFalse(WeightRange.month.usesMonthAxis)
    }

    func test_usesMonthAxis_sixMonthsYearAndAll_areTrue_expectedFromSpec() {
        XCTAssertTrue(WeightRange.sixMonths.usesMonthAxis,
                      "Spec: longer ranges use a month-only axis label. Catches: the boolean flipped for the " +
                          "three long ranges.")
        XCTAssertTrue(WeightRange.year.usesMonthAxis)
        XCTAssertTrue(WeightRange.all.usesMonthAxis)
    }

    func test_start_week_isTodayMinus6Days_expectedFromSpec() throws {
        let now = try noonDate(year: 2026, month: 8, day: 24)
        let start = try XCTUnwrap(WeightRange.week.start(from: now))
        let components = AppCalendar.shared.dateComponents([.year, .month, .day], from: start)
        XCTAssertEqual(components.year, 2026,
                       "Spec (handoff): 'W = −6d'. 2026-08-24 minus 6 days is 2026-08-18. Catches: an off-by-one " +
                           "day count (−5 or −7) or the sign flipped to +6.")
        XCTAssertEqual(components.month, 8)
        XCTAssertEqual(components.day, 18)
    }

    func test_start_month_isTodayMinus1Month_expectedFromSpec() throws {
        let now = try noonDate(year: 2026, month: 8, day: 24)
        let start = try XCTUnwrap(WeightRange.month.start(from: now))
        let components = AppCalendar.shared.dateComponents([.year, .month, .day], from: start)
        XCTAssertEqual(components.year, 2026,
                       "Spec (handoff): 'M = −1mo'. 2026-08-24 minus 1 month is 2026-07-24. Catches: the unit " +
                           "used for byAdding being .day instead of .month.")
        XCTAssertEqual(components.month, 7)
        XCTAssertEqual(components.day, 24)
    }

    func test_start_sixMonths_isTodayMinus6Months_expectedFromSpec() throws {
        let now = try noonDate(year: 2026, month: 8, day: 24)
        let start = try XCTUnwrap(WeightRange.sixMonths.start(from: now))
        let components = AppCalendar.shared.dateComponents([.year, .month, .day], from: start)
        XCTAssertEqual(components.year, 2026,
                       "Spec (handoff): '6M = −6mo'. 2026-08-24 minus 6 months is 2026-02-24. Catches: a stale " +
                           "3-month or 12-month offset.")
        XCTAssertEqual(components.month, 2)
        XCTAssertEqual(components.day, 24)
    }

    func test_start_year_isTodayMinus1Year_expectedFromSpec() throws {
        let now = try noonDate(year: 2026, month: 8, day: 24)
        let start = try XCTUnwrap(WeightRange.year.start(from: now))
        let components = AppCalendar.shared.dateComponents([.year, .month, .day], from: start)
        XCTAssertEqual(components.year, 2025,
                       "Spec (handoff): 'Y = −1y'. 2026-08-24 minus 1 year is 2025-08-24. Catches: the unit used " +
                           "for byAdding being .month(-12) truncated by a leap-year edge, or the year offset " +
                           "dropped entirely.")
        XCTAssertEqual(components.month, 8)
        XCTAssertEqual(components.day, 24)
    }

    func test_start_all_isNil_expectedFromSpec() throws {
        let now = try noonDate(year: 2026, month: 8, day: 24)
        XCTAssertNil(
            WeightRange.all.start(from: now),
            "Spec (handoff): 'All = nil'. Catches: .all returning some finite lower bound instead of the " +
                "sentinel that means 'no window, show every sample'."
        )
    }

    func test_visible_sampleExactlyOnStart_isIncluded_boundary_expectedFromSpec() throws {
        let now = try noonDate(year: 2026, month: 8, day: 24)
        let start = try XCTUnwrap(WeightRange.week.start(from: now))
        let onStart = try sample(start)
        let visible = WeightRange.week.visible(in: [onStart], now: now)
        XCTAssertEqual(
            visible, [onStart],
            "Spec (docs/features/weight.md chart bullet, via the >= filter): a sample dated exactly at the " +
                "range's start boundary is included. Catches: a strict '>' filter that would exclude the " +
                "boundary sample."
        )
    }

    func test_visible_sampleOneSecondBeforeStart_isExcluded_boundary_expectedFromSpec() throws {
        let now = try noonDate(year: 2026, month: 8, day: 24)
        let start = try XCTUnwrap(WeightRange.week.start(from: now))
        let beforeStart = try sample(start.addingTimeInterval(-1))
        let visible = WeightRange.week.visible(in: [beforeStart], now: now)
        XCTAssertTrue(
            visible.isEmpty,
            "A sample one second before the window start must be excluded. Catches: a '>=' filter widened to " +
                "'>= start - epsilon' or a boundary comparison dropped entirely."
        )
    }

    func test_visible_all_returnsEverySampleRegardlessOfDate_expectedFromSpec() throws {
        let now = try noonDate(year: 2026, month: 8, day: 24)
        let ancient = try sample(noonDate(year: 2000, month: 1, day: 1))
        let visible = WeightRange.all.visible(in: [ancient], now: now)
        XCTAssertEqual(
            visible, [ancient],
            "Spec: .all has no start boundary, so every sample is visible unconditionally. Catches: a nil-start " +
                "branch that filters against some other implicit bound instead of returning the full array."
        )
    }

    func test_domain_threeSamplesFiveDaySpan_leadingPad1_5Days_trailingPad2Percent_expectedFromSpec() throws {
        let now = try noonDate(year: 2026, month: 8, day: 24)
        let today = AppCalendar.shared.startOfDay(for: now)
        let d0 = try XCTUnwrap(AppCalendar.shared.date(byAdding: .day, value: -5, to: today))
        let d1 = try XCTUnwrap(AppCalendar.shared.date(byAdding: .day, value: -2, to: today))
        let visible = try [sample(d0), sample(d1), sample(today)]

        let domain = WeightRange.month.domain(visible: visible, now: now)

        let span = today.timeIntervalSince(d0)
        let proportional = span * WeightRange.domainPaddingFraction
        let expectedLeadingPad = max(proportional, WeightRange.minimumDomainPadding)
        let expectedTrailingPad = proportional

        XCTAssertEqual(
            d0.timeIntervalSince(domain.lowerBound), expectedLeadingPad, accuracy: 1,
            "Spec (docs/features/weight.md chart bullet): leading pad is always max(2% of span, 1.5 days); " +
                "the 5-day span's 2% (8640 s) is below the 129600 s floor, so the floor wins. Catches: the " +
                "leading edge using the bare proportional pad instead of flooring it."
        )
        XCTAssertEqual(
            domain.upperBound.timeIntervalSince(today), expectedTrailingPad, accuracy: 1,
            "Spec: with >= 3 visible samples the trailing edge drops the 1.5-day floor and hugs the last point " +
                "at the bare 2%. Catches: the trailing edge still using the floored value at count == 3."
        )
    }

    func test_domain_twoSamplesFiveDaySpan_symmetricFloorBothEdges_expectedFromSpec() throws {
        let now = try noonDate(year: 2026, month: 8, day: 24)
        let today = AppCalendar.shared.startOfDay(for: now)
        let d0 = try XCTUnwrap(AppCalendar.shared.date(byAdding: .day, value: -5, to: today))
        let visible = try [sample(d0), sample(today)]

        let domain = WeightRange.month.domain(visible: visible, now: now)

        XCTAssertEqual(
            d0.timeIntervalSince(domain.lowerBound), WeightRange.minimumDomainPadding, accuracy: 1,
            "Spec: with only 2 visible samples the trailing 1.5-day floor still applies (non-degeneracy), and " +
                "it applies symmetrically to the leading edge too. Catches: the two-sample case incorrectly " +
                "using the bare 2% (8640 s) on either edge."
        )
        XCTAssertEqual(
            domain.upperBound.timeIntervalSince(today), WeightRange.minimumDomainPadding, accuracy: 1,
            "Symmetric floor on the trailing edge too — 2 is below trailingHugMinimumCount (3). Catches: the " +
                "hug threshold being off by one (<= 2 instead of < 3)."
        )
    }

    func test_domain_oneSample_isNonDegenerate_symmetricFloorBothEdges_expectedFromSpec() throws {
        let now = try noonDate(year: 2026, month: 8, day: 24)
        let today = AppCalendar.shared.startOfDay(for: now)
        let visible = try [sample(today)]

        let domain = WeightRange.month.domain(visible: visible, now: now)

        XCTAssertEqual(
            today.timeIntervalSince(domain.lowerBound), WeightRange.minimumDomainPadding, accuracy: 1,
            "Spec: a single sample has span 0, so the 2% proportional pad is 0 and the 1.5-day floor is what " +
                "keeps the domain non-degenerate. Catches: a zero-span short-circuit that would collapse the " +
                "domain to a single instant."
        )
        XCTAssertEqual(
            domain.upperBound.timeIntervalSince(today), WeightRange.minimumDomainPadding, accuracy: 1,
            "Trailing edge also floors for a single sample (count 1 < trailingHugMinimumCount 3)."
        )
        XCTAssertLessThan(
            domain.lowerBound, domain.upperBound,
            "The resulting domain must still be a valid non-empty ClosedRange."
        )
    }

    func test_domain_zeroSamplesOnWeek_fallsBackToRangeWindow_bothEdgesFloored_expectedFromSpec() throws {
        let now = try noonDate(year: 2026, month: 8, day: 24)
        let today = AppCalendar.shared.startOfDay(for: now)
        let weekStart = try XCTUnwrap(WeightRange.week.start(from: now))

        let domain = WeightRange.week.domain(visible: [], now: now)

        XCTAssertEqual(
            weekStart.timeIntervalSince(domain.lowerBound), WeightRange.minimumDomainPadding, accuracy: 1,
            "Spec: with zero visible samples, lower falls back to the range's own start(from:) window (here " +
                "6 days = 518400 s), whose 2% (10368 s) is still below the 1.5-day floor, so the floor wins. " +
                "Catches: the empty-visible fallback skipping the floor and using the bare 2% of the 6-day window."
        )
        XCTAssertEqual(
            domain.upperBound.timeIntervalSince(today), WeightRange.minimumDomainPadding, accuracy: 1,
            "Trailing edge also floors (0 visible samples < trailingHugMinimumCount 3). Catches: the empty-case " +
                "trailing edge accidentally using the un-floored proportional pad."
        )
    }

    func test_domain_threeSamplesSameDay_trailingPadZero_lowerStillLessThanUpper_expectedFromSpec() throws {
        let now = try noonDate(year: 2026, month: 8, day: 24)
        let today = AppCalendar.shared.startOfDay(for: now)
        let visible = try [sample(today), sample(today), sample(today)]

        let domain = WeightRange.month.domain(visible: visible, now: now)

        XCTAssertEqual(
            domain.upperBound.timeIntervalSince(today), 0, accuracy: 1,
            "Spec: with 3 identical-date samples the span is 0, so the 2% trailing pad (hugging edge, count " +
                "3 >= 3) is exactly 0 — the upper bound must sit exactly at the shared sample date. Catches: a " +
                "stray non-zero trailing pad leaking in even when the proportional term is 0."
        )
        XCTAssertEqual(
            today.timeIntervalSince(domain.lowerBound), WeightRange.minimumDomainPadding, accuracy: 1,
            "The leading edge still floors, keeping the range non-degenerate despite the zero trailing pad."
        )
        XCTAssertLessThan(
            domain.lowerBound, domain.upperBound,
            "Spec (handoff): 'trailing 0 allowed but lower < upper still holds' — the floored leading edge alone " +
                "must keep the ClosedRange valid. Catches: a construction that would produce lowerBound == " +
                "upperBound and crash ClosedRange's precondition."
        )
    }

    func test_domain_sixMonthsRange180DaySpan_proportionalExceedsFloor_bothEdgesEqual3_6Days_expectedFromSpec() throws {
        let now = try noonDate(year: 2026, month: 8, day: 24)
        let today = AppCalendar.shared.startOfDay(for: now)
        let d0 = try XCTUnwrap(AppCalendar.shared.date(byAdding: .day, value: -180, to: today))
        let visible = try [sample(d0), sample(today), sample(today)]

        let domain = WeightRange.sixMonths.domain(visible: visible, now: now)

        let span = today.timeIntervalSince(d0)
        let expectedPad = span * WeightRange.domainPaddingFraction
        XCTAssertGreaterThan(
            expectedPad, WeightRange.minimumDomainPadding,
            "Sanity pre-check: a 180-day span's 2% (3.6 days) must exceed the 1.5-day floor for this test to " +
                "exercise the proportional branch rather than the floor."
        )
        XCTAssertEqual(
            d0.timeIntervalSince(domain.lowerBound), expectedPad, accuracy: 1,
            "Spec: once the proportional 2% exceeds the 1.5-day floor, both edges use the (now-larger) " +
                "proportional value — leading always does, and trailing does too since count (3) >= " +
                "trailingHugMinimumCount. Catches: the leading edge staying pinned to the floor even once the " +
                "proportional term overtakes it."
        )
        XCTAssertEqual(
            domain.upperBound.timeIntervalSince(today), expectedPad, accuracy: 1,
            "Trailing edge matches the same proportional pad once >= 3 samples are visible."
        )
    }
}
