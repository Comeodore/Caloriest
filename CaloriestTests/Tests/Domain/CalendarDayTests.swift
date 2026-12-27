import XCTest
@testable import Caloriest

@MainActor
final class CalendarDayTests: BaseTestCase {

    func test_isoString_formatsAsYYYY_MM_DD() {
        let day = CalendarDay(year: 2026, month: 5, day: 7)
        XCTAssertEqual(day.iso, "2026-05-07")
    }

    func test_initFromIso_roundTrips_validDate() throws {
        let original = CalendarDay(year: 2026, month: 5, day: 27)
        let parsed = try XCTUnwrap(CalendarDay(iso: original.iso))
        XCTAssertEqual(parsed.year, 2026)
        XCTAssertEqual(parsed.month, 5)
        XCTAssertEqual(parsed.day, 27)
    }

    func test_comparable_earlierYearIsLess() {
        let earlier = CalendarDay(year: 2025, month: 12, day: 31)
        let later = CalendarDay(year: 2026, month: 1, day: 1)
        XCTAssertLessThan(earlier, later)
    }

    func test_comparable_earlierMonthIsLess_sameYear() {
        let earlier = CalendarDay(year: 2026, month: 3, day: 15)
        let later = CalendarDay(year: 2026, month: 4, day: 1)
        XCTAssertLessThan(earlier, later)
    }

    func test_codable_encodesAsSingleIsoString() throws {
        let day = CalendarDay(year: 2026, month: 5, day: 27)
        let data = try JSONEncoder().encode(day)
        let string = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertEqual(string, "\"2026-05-27\"")
    }

    func test_initFromIso_acceptsFeb29_inLeapYear() throws {
        let leap2024 = try XCTUnwrap(CalendarDay(iso: "2024-02-29"))
        XCTAssertEqual(leap2024.year, 2024)
        XCTAssertEqual(leap2024.month, 2)
        XCTAssertEqual(leap2024.day, 29)

        let leap2000 = try XCTUnwrap(CalendarDay(iso: "2000-02-29"))
        XCTAssertEqual(leap2000.year, 2000)
        XCTAssertEqual(leap2000.month, 2)
        XCTAssertEqual(leap2000.day, 29)
    }
}
