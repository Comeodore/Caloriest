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

    func test_anUnchangedTarget_isNotRecordedAgain() {
        XCTAssertNil(TargetHistory([day(10): losing]).change(to: losing, on: day(22)))
    }

    func test_aChange_startsToday_andLeavesYesterdayAlone() throws {
        let change = try XCTUnwrap(TargetHistory([day(10): losing]).change(to: keeping, on: day(22)))

        XCTAssertEqual(change, TargetHistory.Change(firstDay: day(22), target: keeping))
        XCTAssertEqual(TargetHistory([day(10): losing, change.firstDay: change.target]).target(on: day(21)), losing)
    }

    func test_theFirstRecord_alsoCoversYesterday_soThatAChangeOnTheSameDayDoesNot() throws {
        let first = try XCTUnwrap(TargetHistory().change(to: losing, on: day(22)))
        let history = TargetHistory([first.firstDay: first.target])
        let second = try XCTUnwrap(history.change(to: keeping, on: day(22)))
        let both = TargetHistory([first.firstDay: first.target, second.firstDay: second.target])

        XCTAssertEqual(both.target(on: day(21)), losing)
        XCTAssertEqual(both.target(on: day(5)), losing)
        XCTAssertEqual(both.target(on: day(22)), keeping)
    }

    func test_changedMacros_areAChange() {
        let ownMacros = DayTarget(kcal: 2380, macros: MacroGrams(protein: 200, fat: 80, carbs: 215))

        XCTAssertNotNil(TargetHistory([day(10): losing]).change(to: ownMacros, on: day(22)))
    }
}
