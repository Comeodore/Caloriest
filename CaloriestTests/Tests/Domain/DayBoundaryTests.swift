import XCTest
@testable import Caloriest

@MainActor
final class DayBoundaryTests: BaseTestCase {

    private func kyiv() throws -> TimeZone {
        try XCTUnwrap(TimeZone(identifier: "Europe/Kyiv"))
    }

    private func instant(_ utc: String) throws -> Date {
        try XCTUnwrap(ISO8601DateFormatter().date(from: utc))
    }

    private func today(_ utc: String, in zone: TimeZone) throws -> String {
        try CalendarDay.today(at: instant(utc), in: zone).iso
    }

    func test_beforeFour_todayIsStillTheOldDay() throws {
        let zone = try kyiv()
        XCTAssertEqual(try today("2026-12-22T21:59:00Z", in: zone), "2026-12-22", "23:59 in Kyiv")
        XCTAssertEqual(try today("2026-12-22T22:01:00Z", in: zone), "2026-12-22", "00:01 in Kyiv")
        XCTAssertEqual(try today("2026-12-23T01:59:59Z", in: zone), "2026-12-22", "03:59:59 in Kyiv")
    }

    func test_atFour_theNewDayBegins() throws {
        XCTAssertEqual(try today("2026-12-23T02:00:00Z", in: kyiv()), "2026-12-23", "04:00 in Kyiv")
    }

    func test_springClockChange_usesTheClockOnTheWall() throws {
        let zone = try kyiv()
        XCTAssertEqual(try today("2026-03-29T00:59:00Z", in: zone), "2026-03-28", "02:59 before the jump")
        XCTAssertEqual(try today("2026-03-29T01:00:00Z", in: zone), "2026-03-29", "the clock jumps to 04:00")
    }

    func test_adding_crossesMonthYearAndLeapDay() {
        XCTAssertEqual(CalendarDay(year: 2026, month: 12, day: 31).adding(days: 1).iso, "2027-01-01")
        XCTAssertEqual(CalendarDay(year: 2028, month: 3, day: 1).adding(days: -1).iso, "2028-02-29")
        XCTAssertEqual(CalendarDay(year: 2026, month: 3, day: 28).adding(days: 1).iso, "2026-03-29")
    }

    func test_dayClock_movesOnByItselfAfterFour() throws {
        let zone = TimeZone.current
        let calendar = AppCalendar.calendar(in: zone)
        var now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 3, minute: 59)))
        let clock = DayClock { now }
        XCTAssertEqual(clock.today.iso, "2026-12-22")

        now = now.addingTimeInterval(60)
        clock.refresh()

        XCTAssertEqual(clock.today.iso, "2026-12-23")
    }
}
