import XCTest
@testable import Caloriest

@MainActor
final class CalendarDayTests: BaseTestCase {

    func test_isoString_formatsAsYYYY_MM_DD() {
        let day = CalendarDay(year: 2026, month: 5, day: 7)
        XCTAssertEqual(day.iso, "2026-05-07")
    }

    func test_isoString_padsMonthAndDay_withLeadingZeros() {
        let day = CalendarDay(year: 2026, month: 1, day: 3)
        XCTAssertEqual(day.iso, "2026-01-03")
    }

    func test_isoString_formatsDecemberCorrectly() {
        let day = CalendarDay(year: 2024, month: 12, day: 31)
        XCTAssertEqual(day.iso, "2024-12-31")
    }

    func test_initFromIso_roundTrips_validDate() throws {
        let original = CalendarDay(year: 2026, month: 5, day: 27)
        let parsed = try XCTUnwrap(CalendarDay(iso: original.iso))
        XCTAssertEqual(parsed.year, 2026)
        XCTAssertEqual(parsed.month, 5)
        XCTAssertEqual(parsed.day, 27)
    }

    func test_initFromIso_returnsNil_forEmptyString() {
        let result = CalendarDay(iso: "")
        XCTAssertNil(result)
    }

    func test_initFromIso_returnsNil_forMalformedString() {
        XCTAssertNil(CalendarDay(iso: "2026-5-7"))
        XCTAssertNil(CalendarDay(iso: "26-05-07"))
        XCTAssertNil(CalendarDay(iso: "2026/05/07"))
        XCTAssertNil(CalendarDay(iso: "not-a-date"))
    }

    func test_initFromIso_returnsNil_forInvalidMonth() {
        XCTAssertNil(CalendarDay(iso: "2026-13-01"))
        XCTAssertNil(CalendarDay(iso: "2026-00-01"))
    }

    func test_initFromIso_returnsNil_forDay00() {
        XCTAssertNil(CalendarDay(iso: "2026-05-00"))
    }

    func test_initFromIso_returnsNil_forDay32() {
        XCTAssertNil(CalendarDay(iso: "2026-05-32"))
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

    func test_comparable_earlierDayIsLess_sameYearMonth() {
        let earlier = CalendarDay(year: 2026, month: 5, day: 10)
        let later = CalendarDay(year: 2026, month: 5, day: 27)
        XCTAssertLessThan(earlier, later)
    }

    func test_equatable_sameComponentsAreEqual() {
        let a = CalendarDay(year: 2026, month: 5, day: 27)
        let b = CalendarDay(year: 2026, month: 5, day: 27)
        XCTAssertEqual(a, b)
    }

    func test_initFromDate_utcTimezone_extractsCorrectComponents() throws {
        let tz = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        var dc = DateComponents()
        dc.year = 2026
        dc.month = 5
        dc.day = 27
        dc.hour = 12
        dc.timeZone = tz
        let cal = AppCalendar.calendar(in: tz)
        let date = try XCTUnwrap(cal.date(from: dc))
        let day = CalendarDay(date: date, timeZone: tz)
        XCTAssertEqual(day.year, 2026)
        XCTAssertEqual(day.month, 5)
        XCTAssertEqual(day.day, 27)
    }

    func test_initFromDate_nearMidnight_differentTimezoneProducesDifferentDay() throws {
        let utcMinus12 = try XCTUnwrap(TimeZone(secondsFromGMT: -12 * 3600))
        let utcPlus12 = try XCTUnwrap(TimeZone(secondsFromGMT: 12 * 3600))
        let calMinus12 = AppCalendar.calendar(in: utcMinus12)
        var dc = DateComponents()
        dc.year = 2026
        dc.month = 5
        dc.day = 27
        dc.hour = 23
        dc.minute = 30
        dc.timeZone = utcMinus12
        let instant = try XCTUnwrap(calMinus12.date(from: dc))
        let dayMinus12 = CalendarDay(date: instant, timeZone: utcMinus12)
        let dayPlus12 = CalendarDay(date: instant, timeZone: utcPlus12)
        XCTAssertNotEqual(dayMinus12, dayPlus12)
    }

    func test_codable_roundTrip_viaJsonEncoder() throws {
        let original = CalendarDay(year: 2026, month: 5, day: 27)
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(CalendarDay.self, from: data)
        XCTAssertEqual(decoded, original)
    }

    func test_codable_encodesAsSingleIsoString() throws {
        let day = CalendarDay(year: 2026, month: 5, day: 27)
        let data = try JSONEncoder().encode(day)
        let string = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertEqual(string, "\"2026-05-27\"")
    }

    func test_codable_throwsOnInvalidIsoString() {
        let data = Data("\"not-valid\"".utf8)
        XCTAssertThrowsError(try JSONDecoder().decode(CalendarDay.self, from: data))
    }

    func test_initFromIso_returnsNil_forFeb30_calendarOverflow() {
        XCTAssertNil(CalendarDay(iso: "2026-02-30"))
    }

    func test_initFromIso_returnsNil_forFeb29_inNonLeapYear() {
        XCTAssertNil(CalendarDay(iso: "2025-02-29"))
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

    func test_initFromIso_returnsNil_forDay31_inThirtyDayMonths() {
        XCTAssertNil(CalendarDay(iso: "2026-04-31"))
        XCTAssertNil(CalendarDay(iso: "2026-06-31"))
        XCTAssertNil(CalendarDay(iso: "2026-09-31"))
        XCTAssertNil(CalendarDay(iso: "2026-11-31"))
    }

    func test_initFromIso_acceptsDay31_inThirtyOneDayMonths() throws {
        let jan = try XCTUnwrap(CalendarDay(iso: "2026-01-31"))
        XCTAssertEqual(jan.year, 2026)
        XCTAssertEqual(jan.month, 1)
        XCTAssertEqual(jan.day, 31)

        let mar = try XCTUnwrap(CalendarDay(iso: "2026-03-31"))
        XCTAssertEqual(mar.month, 3)
        XCTAssertEqual(mar.day, 31)

        let may = try XCTUnwrap(CalendarDay(iso: "2026-05-31"))
        XCTAssertEqual(may.month, 5)
        XCTAssertEqual(may.day, 31)

        let jul = try XCTUnwrap(CalendarDay(iso: "2026-07-31"))
        XCTAssertEqual(jul.month, 7)
        XCTAssertEqual(jul.day, 31)

        let aug = try XCTUnwrap(CalendarDay(iso: "2026-08-31"))
        XCTAssertEqual(aug.month, 8)
        XCTAssertEqual(aug.day, 31)

        let oct = try XCTUnwrap(CalendarDay(iso: "2026-10-31"))
        XCTAssertEqual(oct.month, 10)
        XCTAssertEqual(oct.day, 31)

        let dec = try XCTUnwrap(CalendarDay(iso: "2026-12-31"))
        XCTAssertEqual(dec.month, 12)
        XCTAssertEqual(dec.day, 31)
    }

    func test_initFromIso_returnsNil_forYear1900_feb29_century100Rule() {
        XCTAssertNil(CalendarDay(iso: "1900-02-29"))
    }

    func test_initFromIso_acceptsFeb29_inYear2000_century400Rule() throws {
        let leap2000 = try XCTUnwrap(CalendarDay(iso: "2000-02-29"))
        XCTAssertEqual(leap2000.year, 2000)
        XCTAssertEqual(leap2000.month, 2)
        XCTAssertEqual(leap2000.day, 29)
    }
}
