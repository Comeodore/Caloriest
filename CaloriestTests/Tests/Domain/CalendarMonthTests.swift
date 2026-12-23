import XCTest
@testable import Caloriest

@MainActor
final class CalendarMonthTests: BaseTestCase {

    private func day(_ iso: String) throws -> CalendarDay {
        try XCTUnwrap(CalendarDay(iso: iso))
    }

    func test_wholeMonth_runsFromTheFirstToTheLastDay() throws {
        let expected = [
            "2026-12-22": ["2026-12-01", "2026-12-31"],
            "2026-11-30": ["2026-11-01", "2026-11-30"],
            "2026-02-01": ["2026-02-01", "2026-02-28"],
            "2028-02-10": ["2028-02-01", "2028-02-29"],
            "2027-01-31": ["2027-01-01", "2027-01-31"]
        ]
        for (iso, ends) in expected {
            let month = try day(iso).wholeMonth
            XCTAssertEqual([month.lowerBound.iso, month.upperBound.iso], ends, iso)
        }
    }

    func test_firstOfMonth_crossesTheYear_inBothDirections() throws {
        XCTAssertEqual(try day("2026-12-22").firstOfMonth().iso, "2026-12-01")
        XCTAssertEqual(try day("2026-12-31").firstOfMonth(shiftedBy: 1).iso, "2027-01-01")
        XCTAssertEqual(try day("2027-01-31").firstOfMonth(shiftedBy: -1).iso, "2026-12-01")
        XCTAssertEqual(try day("2026-12-22").firstOfMonth(shiftedBy: -120).iso, "2016-12-01")
    }

    func test_week_runsFromMondayToSunday() throws {
        let expected = ["2026-12-21", "2026-12-22", "2026-12-23", "2026-12-24", "2026-12-25", "2026-12-26", "2026-12-27"]
        for iso in ["2026-12-21", "2026-12-23", "2026-12-27"] {
            XCTAssertEqual(try day(iso).week.map(\.iso), expected, iso)
        }
    }

    func test_week_crossesTheClockChange_withoutLosingADay() throws {
        XCTAssertEqual(try day("2026-03-29").week.map(\.day), [23, 24, 25, 26, 27, 28, 29])
        XCTAssertEqual(try day("2026-10-25").week.map(\.day), [19, 20, 21, 22, 23, 24, 25])
    }

    func test_weeksOfMonth_coverEveryDay_andNoWeekWithoutOne() throws {
        let december = try day("2026-12-22").weeksOfMonth
        XCTAssertEqual(december.compactMap(\.first?.iso), ["2026-11-30", "2026-12-07", "2026-12-14", "2026-12-21", "2026-12-28"])
        XCTAssertEqual(december.last?.last?.iso, "2027-01-03")
    }

    func test_weeksOfMonth_areFourToSix() throws {
        XCTAssertEqual(try day("2027-02-01").weeksOfMonth.count, 4, "28 days from a Monday")
        XCTAssertEqual(try day("2026-12-01").weeksOfMonth.count, 5)
        XCTAssertEqual(try day("2026-11-01").weeksOfMonth.count, 6, "30 days from a Sunday")
    }
}
