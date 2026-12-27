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

    func test_start_week_isTodayMinus6Days() throws {
        let now = try noonDate(year: 2026, month: 8, day: 24)
        let start = try XCTUnwrap(WeightRange.week.start(from: now))
        let components = AppCalendar.shared.dateComponents([.year, .month, .day], from: start)
        XCTAssertEqual(components.year, 2026,
                       "W is −6 days. 2026-08-24 minus 6 days is 2026-08-18. Catches: an off-by-one day count (−5 or " +
                           "−7) or the sign flipped to +6.")
        XCTAssertEqual(components.month, 8)
        XCTAssertEqual(components.day, 18)
    }

    func test_start_month_isTodayMinus1Month() throws {
        let now = try noonDate(year: 2026, month: 8, day: 24)
        let start = try XCTUnwrap(WeightRange.month.start(from: now))
        let components = AppCalendar.shared.dateComponents([.year, .month, .day], from: start)
        XCTAssertEqual(components.year, 2026,
                       "M is −1 month. 2026-08-24 minus 1 month is 2026-07-24. Catches: the unit used for byAdding " +
                           "being .day instead of .month.")
        XCTAssertEqual(components.month, 7)
        XCTAssertEqual(components.day, 24)
    }

    func test_visible_includesTheFirstDayOfTheRange() throws {
        let now = try noonDate(year: 2026, month: 8, day: 24)
        let start = try XCTUnwrap(WeightRange.week.start(from: now))
        let onStart = try sample(start)
        let visible = WeightRange.week.visible(in: [onStart], now: now)
        XCTAssertEqual(
            visible, [onStart],
            "A sample dated exactly at the range's start boundary is included. Catches: a strict '>' filter that " +
                "would exclude the boundary sample."
        )
    }

    func test_visible_leavesOutTheDayBeforeTheRange() throws {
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

    func test_visible_all_returnsEveryWeight() throws {
        let now = try noonDate(year: 2026, month: 8, day: 24)
        let ancient = try sample(noonDate(year: 2000, month: 1, day: 1))
        let visible = WeightRange.all.visible(in: [ancient], now: now)
        XCTAssertEqual(
            visible, [ancient],
            ".all has no start boundary, so every sample is visible unconditionally. Catches: a nil-start branch " +
                "that filters against some other implicit bound instead of returning the full array."
        )
    }
}
