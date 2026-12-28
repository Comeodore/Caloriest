import XCTest
@testable import Caloriest

@MainActor
final class TargetHistoryTests: BaseTestCase {

    private let losing = DayTarget.calculated(kcal: 2380)
    private let keeping = DayTarget.calculated(kcal: 2800)

    private func day(_ day: Int) -> CalendarDay {
        CalendarDay(year: 2026, month: 12, day: day)
    }

    func test_eachDay_isJudgedByTheTargetOfItsTime() {
        let history = TargetHistory([day(10): losing, day(20): keeping])

        XCTAssertEqual(history.target(on: day(10)), losing)
        XCTAssertEqual(history.target(on: day(19)), losing)
        XCTAssertEqual(history.target(on: day(20)), keeping)
        XCTAssertEqual(history.target(on: day(28)), keeping)
    }

    func test_daysBeforeTheFirstRecord_useTheEarliestTarget() {
        XCTAssertEqual(TargetHistory([day(10): losing, day(20): keeping]).target(on: day(1)), losing)
        XCTAssertNil(TargetHistory().target(on: day(1)))
    }

    func test_theTargetInForce_isTheLastOneRecorded() {
        XCTAssertEqual(TargetHistory([day(20): keeping, day(10): losing]).latest, keeping)
        XCTAssertNil(TargetHistory().latest)
    }
}
