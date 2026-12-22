import XCTest
@testable import Caloriest

@MainActor
final class WeightChartAxisTests: BaseTestCase {

    private let calendar = AppCalendar.shared

    private func date(_ iso: String) throws -> Date {
        try XCTUnwrap(XCTUnwrap(CalendarDay(iso: iso)).date(in: calendar))
    }

    private func sample(_ iso: String, kg: Double = 80) throws -> WeightSample {
        try XCTUnwrap(WeightSample(day: XCTUnwrap(CalendarDay(iso: iso)), kg: kg, calendar: calendar))
    }

    private func labels(of axis: WeightChartAxis) -> [String] {
        axis.labels.map { CalendarDay(date: $0, timeZone: calendar.timeZone).iso }
    }

    private func axis(_ range: WeightRange, _ days: [String], now: String = "2026-12-22") throws -> WeightChartAxis {
        let samples = try days.map { try sample($0) }
        return try WeightChartAxis(domain: range.domain(visible: samples, now: date(now)), calendar: calendar)
    }

    func test_oneMeasurement_showsThreeDifferentDays_inEveryRange() throws {
        for range in WeightRange.allCases {
            let axis = try axis(range, ["2026-12-22"])
            XCTAssertEqual(axis.unit, .day)
            XCTAssertEqual(labels(of: axis), ["2026-12-21", "2026-12-22", "2026-12-23"])
        }
    }

    func test_twoMeasurementsInTheYearView_areLabelledByDay_notByTheSameMonth() throws {
        let axis = try axis(.year, ["2026-12-19", "2026-12-22"])

        XCTAssertEqual(axis.unit, .day)
        XCTAssertEqual(labels(of: axis), ["2026-12-19", "2026-12-21"])
    }

    func test_halfAYear_isLabelledByEverySecondMonth() throws {
        let axis = try axis(.sixMonths, ["2026-06-24", "2026-09-10", "2026-12-22"])

        XCTAssertEqual(axis.unit, .month)
        XCTAssertFalse(axis.showsYear)
        XCTAssertEqual(labels(of: axis), ["2026-09-01", "2026-11-01"])
    }

    func test_aYear_isLabelledByQuarter_withTheYear() throws {
        let axis = try axis(.year, ["2025-12-23", "2026-06-10", "2026-12-22"])

        XCTAssertEqual(axis.unit, .month)
        XCTAssertTrue(axis.showsYear)
        XCTAssertEqual(labels(of: axis), ["2026-04-01", "2026-07-01", "2026-10-01"])
    }

    func test_noLabelIsEverRepeated_andThereAreNeverMoreThanSix() throws {
        let start = try date("2024-01-31")
        for days in 1...1100 {
            let end = try XCTUnwrap(calendar.date(byAdding: .day, value: days, to: start))
            let axis = WeightChartAxis(domain: start...end, calendar: calendar)
            let names = axis.labels.map { date in
                axis.unit == .day
                    ? calendar.dateComponents([.month, .day], from: date)
                    : calendar.dateComponents([.year, .month], from: date)
            }
            XCTAssertEqual(Set(names).count, names.count, "\(days) days")
            XCTAssertLessThanOrEqual(names.count, 6, "\(days) days")
        }
    }

    func test_theChangeIsOnlyCalledPastMonth_whenTheMonthIsCovered() throws {
        let now = try date("2026-12-22")

        XCTAssertTrue(try WeightRange.month.isCovered(from: date("2026-11-24"), now: now))
        XCTAssertFalse(try WeightRange.month.isCovered(from: date("2026-12-19"), now: now))
        XCTAssertTrue(try WeightRange.week.isCovered(from: date("2026-12-17"), now: now))
        XCTAssertFalse(try WeightRange.week.isCovered(from: date("2026-12-18"), now: now))
        XCTAssertTrue(try WeightRange.all.isCovered(from: date("2026-12-22"), now: now))
    }
}
