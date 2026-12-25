import XCTest
@testable import Caloriest

@MainActor
final class AppCalendarTests: BaseTestCase {

    func test_shared_firstWeekday_isMonday_matchesISO8601() {
        XCTAssertEqual(AppCalendar.shared.firstWeekday, 2)
    }

    func test_shared_minimumDaysInFirstWeek_is4_matchesISO8601() {
        XCTAssertEqual(AppCalendar.shared.minimumDaysInFirstWeek, 4)
    }

    func test_shared_identifier_isGregorian() {
        XCTAssertEqual(AppCalendar.shared.identifier, .gregorian)
    }

    func test_calendarInTimeZone_setsProvidedTimeZone() throws {
        let tz = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        let cal = AppCalendar.calendar(in: tz)
        XCTAssertEqual(cal.timeZone, tz)
    }

    func test_weekOfYear_jan1_2024_isMondayAndWeek1_iso8601() throws {
        let tz = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        let cal = AppCalendar.calendar(in: tz)
        var dc = DateComponents()
        dc.year = 2024
        dc.month = 1
        dc.day = 1
        let date = try XCTUnwrap(cal.date(from: dc))
        let weekday = cal.component(.weekday, from: date)
        let weekOfYear = cal.component(.weekOfYear, from: date)
        XCTAssertEqual(weekday, 2)
        XCTAssertEqual(weekOfYear, 1)
    }

    func test_weekOfYear_jan1_2023_isWeek52OfPriorYear_iso8601() throws {
        let tz = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        let cal = AppCalendar.calendar(in: tz)
        var dc = DateComponents()
        dc.year = 2023
        dc.month = 1
        dc.day = 1
        let date = try XCTUnwrap(cal.date(from: dc))
        let weekYear = cal.component(.yearForWeekOfYear, from: date)
        let weekOfYear = cal.component(.weekOfYear, from: date)
        XCTAssertEqual(weekYear, 2022)
        XCTAssertEqual(weekOfYear, 52)
    }

    func test_weekOfYear_jan2_2023_isMondayAndWeek1_iso8601() throws {
        let tz = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        let cal = AppCalendar.calendar(in: tz)
        var dc = DateComponents()
        dc.year = 2023
        dc.month = 1
        dc.day = 2
        let date = try XCTUnwrap(cal.date(from: dc))
        let weekday = cal.component(.weekday, from: date)
        let weekYear = cal.component(.yearForWeekOfYear, from: date)
        let weekOfYear = cal.component(.weekOfYear, from: date)
        XCTAssertEqual(weekday, 2)
        XCTAssertEqual(weekYear, 2023)
        XCTAssertEqual(weekOfYear, 1)
    }

    func test_formatted_followsTheOrderOfTheRegion() {
        let day = CalendarDay(year: 2026, month: 12, day: 22)
        let expected = [
            "en_US": "Tue, December 22",
            "en_GB": "Tue 22 December"
        ]
        for (identifier, text) in expected {
            XCTAssertEqual(
                AppCalendar.formatted(day, format: "EEE, d MMMM", locale: Locale(identifier: identifier)),
                text,
                identifier
            )
        }
    }
}
