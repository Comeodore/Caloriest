import XCTest
@testable import Caloriest

@MainActor
final class PlanForecastTextTests: BaseTestCase {

    private func forecast(daily: Int, tdee: Double, target: Double? = nil) throws -> PlanForecast {
        try XCTUnwrap(PlanForecast(dailyKcal: daily, tdee: tdee, currentKg: 84, targetKg: target))
    }

    private func shown(_ kg: Double) -> String {
        kg.formatted(.number.precision(.fractionLength(1)))
    }

    func test_paceText_saysHowMuchPerWeek() throws {
        XCTAssertEqual(try forecast(daily: 2380, tdee: 2797.75).paceText(for: .lose), "About \(shown(0.4))\(nbsp)kg a week")
        XCTAssertEqual(try forecast(daily: 2770, tdee: 2797.75).paceText(for: .lose), "Less than \(shown(0.1))\(nbsp)kg a week")
    }

    func test_paceText_isHonest_whenTheTargetLeadsAwayFromTheGoal() throws {
        XCTAssertEqual(try forecast(daily: 3460, tdee: 2797.75).paceText(for: .lose), "You would gain about \(shown(0.6))\(nbsp)kg a week")
        XCTAssertEqual(try forecast(daily: 2380, tdee: 2797.75).paceText(for: .gain), "You would lose about \(shown(0.4))\(nbsp)kg a week")
        XCTAssertEqual(try forecast(daily: 2800, tdee: 2797.75).paceText(for: .lose), "Your weight would hardly change")
    }

    func test_arrival_isADayWhenItIsNear_aMonthWhenItIsFar_andNothingWhenItIsYearsAway() throws {
        let today = CalendarDay(year: 2026, month: 12, day: 22)
        let near = try forecast(daily: 2380, tdee: 2797.75, target: 82)
        let far = try forecast(daily: 2380, tdee: 2797.75, target: 78)
        let endJanuary = try XCTUnwrap(CalendarDay(year: 2027, month: 1, day: 28).date())
        let april = try XCTUnwrap(CalendarDay(year: 2027, month: 4, day: 12).date())

        XCTAssertEqual(near.arrivalMonth(from: today), endJanuary.formatted(.dateTime.day().month(.wide)))
        XCTAssertEqual(far.arrivalMonth(from: today), april.formatted(.dateTime.month(.wide).year()))
        XCTAssertNil(try forecast(daily: 2770, tdee: 2797.75, target: 74).arrivalMonth(from: today))
    }
}
