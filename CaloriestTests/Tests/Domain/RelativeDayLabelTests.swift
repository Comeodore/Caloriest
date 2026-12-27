import XCTest
@testable import Caloriest

@MainActor
final class RelativeDayLabelTests: BaseTestCase {

    func test_theSameDay_isToday() {
        let day = CalendarDay(year: 2026, month: 5, day: 15)
        XCTAssertEqual(
            RelativeDayLabel.of(day, relativeTo: day),
            .today,
            "ISO calendar: offset of a day from itself is 0 → .today"
        )
    }

    func test_theDayAfter_isTomorrow() {
        let day = CalendarDay(year: 2026, month: 5, day: 16)
        let reference = CalendarDay(year: 2026, month: 5, day: 15)
        XCTAssertEqual(
            RelativeDayLabel.of(day, relativeTo: reference),
            .tomorrow,
            "ISO calendar: 2026-05-16 relative to 2026-05-15 → offset = +1 → .tomorrow"
        )
    }

    func test_theDayBefore_isYesterday_alsoAcrossTheYear() {
        let day = CalendarDay(year: 2025, month: 12, day: 31)
        let reference = CalendarDay(year: 2026, month: 1, day: 1)
        XCTAssertEqual(
            RelativeDayLabel.of(day, relativeTo: reference),
            .yesterday,
            "Year boundary: 2025-12-31 relative to 2026-01-01 → offset = -1 → .yesterday"
        )
    }

    func test_twoDaysAgo_hasNoNameOfItsOwn() {
        let day = CalendarDay(year: 2026, month: 5, day: 13)
        let reference = CalendarDay(year: 2026, month: 5, day: 15)
        XCTAssertNil(
            RelativeDayLabel.of(day, relativeTo: reference),
            "ISO calendar: offset = -2 is outside {-1, 0, +1} → nil"
        )
    }
}
