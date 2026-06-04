import XCTest
@testable import Caloriest

@MainActor
final class RelativeDayLabelTests: BaseTestCase {

    func test_of_sameDayRelativeToItself_returnsToday() {
        let day = CalendarDay(year: 2026, month: 5, day: 15)
        XCTAssertEqual(
            RelativeDayLabel.of(day, relativeTo: day),
            .today,
            "ISO calendar: offset of a day from itself is 0 → .today per RelativeDayLabel.of spec"
        )
    }

    func test_of_dayMinusOneOffset_returnsYesterday() {
        let day = CalendarDay(year: 2026, month: 5, day: 14)
        let reference = CalendarDay(year: 2026, month: 5, day: 15)
        XCTAssertEqual(
            RelativeDayLabel.of(day, relativeTo: reference),
            .yesterday,
            "ISO calendar: 2026-05-14 relative to 2026-05-15 → offset = -1 → .yesterday"
        )
    }

    func test_of_dayPlusOneOffset_returnsTomorrow() {
        let day = CalendarDay(year: 2026, month: 5, day: 16)
        let reference = CalendarDay(year: 2026, month: 5, day: 15)
        XCTAssertEqual(
            RelativeDayLabel.of(day, relativeTo: reference),
            .tomorrow,
            "ISO calendar: 2026-05-16 relative to 2026-05-15 → offset = +1 → .tomorrow"
        )
    }

    func test_of_feb28_relativeToMarch1_returnsYesterday_monthBoundary() {
        let day = CalendarDay(year: 2026, month: 2, day: 28)
        let reference = CalendarDay(year: 2026, month: 3, day: 1)
        XCTAssertEqual(
            RelativeDayLabel.of(day, relativeTo: reference),
            .yesterday,
            "Month boundary: 2026-02-28 relative to 2026-03-01 → offset = -1 (Feb 28 is the day before March 1 in 2026) → .yesterday"
        )
    }

    func test_of_march1_relativeToFeb28_returnsTomorrow_monthBoundary() {
        let day = CalendarDay(year: 2026, month: 3, day: 1)
        let reference = CalendarDay(year: 2026, month: 2, day: 28)
        XCTAssertEqual(
            RelativeDayLabel.of(day, relativeTo: reference),
            .tomorrow,
            "Month boundary: 2026-03-01 relative to 2026-02-28 → offset = +1 → .tomorrow"
        )
    }

    func test_of_jan1_relativeToDec31PriorYear_returnsTomorrow_yearBoundary() {
        let day = CalendarDay(year: 2026, month: 1, day: 1)
        let reference = CalendarDay(year: 2025, month: 12, day: 31)
        XCTAssertEqual(
            RelativeDayLabel.of(day, relativeTo: reference),
            .tomorrow,
            "Year boundary: 2026-01-01 relative to 2025-12-31 → offset = +1 (Jan 1 is the day after Dec 31) → .tomorrow"
        )
    }

    func test_of_dec31_relativeToJan1NextYear_returnsYesterday_yearBoundary() {
        let day = CalendarDay(year: 2025, month: 12, day: 31)
        let reference = CalendarDay(year: 2026, month: 1, day: 1)
        XCTAssertEqual(
            RelativeDayLabel.of(day, relativeTo: reference),
            .yesterday,
            "Year boundary: 2025-12-31 relative to 2026-01-01 → offset = -1 → .yesterday"
        )
    }

    func test_of_plusTwoDays_returnsNil() {
        let day = CalendarDay(year: 2026, month: 5, day: 17)
        let reference = CalendarDay(year: 2026, month: 5, day: 15)
        XCTAssertNil(
            RelativeDayLabel.of(day, relativeTo: reference),
            "ISO calendar: offset = +2 is outside {-1, 0, +1} → nil"
        )
    }

    func test_of_minusTwoDays_returnsNil() {
        let day = CalendarDay(year: 2026, month: 5, day: 13)
        let reference = CalendarDay(year: 2026, month: 5, day: 15)
        XCTAssertNil(
            RelativeDayLabel.of(day, relativeTo: reference),
            "ISO calendar: offset = -2 is outside {-1, 0, +1} → nil"
        )
    }

    func test_of_farPastDate_returnsNil() {
        let day = CalendarDay(year: 2026, month: 1, day: 1)
        let reference = CalendarDay(year: 2026, month: 12, day: 31)
        XCTAssertNil(
            RelativeDayLabel.of(day, relativeTo: reference),
            "ISO calendar: 364-day negative offset is far outside {-1, 0, +1} → nil"
        )
    }

    func test_of_farFutureDate_returnsNil() {
        let day = CalendarDay(year: 2027, month: 6, day: 1)
        let reference = CalendarDay(year: 2026, month: 6, day: 1)
        XCTAssertNil(
            RelativeDayLabel.of(day, relativeTo: reference),
            "ISO calendar: 365-day positive offset is far outside {-1, 0, +1} → nil"
        )
    }

    func test_of_feb29LeapYear_relativeToMarch1_returnsYesterday_monthBoundary() {
        let day = CalendarDay(year: 2024, month: 2, day: 29)
        let reference = CalendarDay(year: 2024, month: 3, day: 1)
        XCTAssertEqual(
            RelativeDayLabel.of(day, relativeTo: reference),
            .yesterday,
            "Leap year month boundary: 2024-02-29 relative to 2024-03-01 → offset = -1 → .yesterday"
        )
    }

    func test_of_march1_relativeToFeb29LeapYear_returnsTomorrow_monthBoundary() {
        let day = CalendarDay(year: 2024, month: 3, day: 1)
        let reference = CalendarDay(year: 2024, month: 2, day: 29)
        XCTAssertEqual(
            RelativeDayLabel.of(day, relativeTo: reference),
            .tomorrow,
            "Leap year month boundary: 2024-03-01 relative to 2024-02-29 → offset = +1 → .tomorrow"
        )
    }
}
