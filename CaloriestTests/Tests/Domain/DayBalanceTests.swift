import XCTest
@testable import Caloriest

@MainActor
final class DayBalanceTests: BaseTestCase {

    func test_belowTheGoal_somethingIsLeft() {
        let balance = DayBalance(eaten: 960, goal: 2380)

        XCTAssertFalse(balance.isOver)
        XCTAssertEqual(balance.amount, 1420)
        XCTAssertEqual(balance.fillFraction, 0.4034, accuracy: 0.0001)
        XCTAssertEqual(balance.overflowFraction, 0)
    }

    func test_4311Of2380_is1931Over_andTheRingShowsASecondLap() {
        let balance = DayBalance(eaten: 4311, goal: 2380)

        XCTAssertTrue(balance.isOver)
        XCTAssertEqual(balance.amount, 1931)
        XCTAssertEqual(balance.fillFraction, 1)
        XCTAssertEqual(balance.overflowFraction, 0.8113, accuracy: 0.0001)
        XCTAssertEqual(balance.goalShareOfEaten, 0.5521, accuracy: 0.0001)
    }

    func test_exactlyTheGoal_isNotOver() {
        let balance = DayBalance(eaten: 2380.4, goal: 2380)

        XCTAssertFalse(balance.isOver)
        XCTAssertEqual(balance.amount, 0)
        XCTAssertEqual(balance.overflowFraction, 0)
    }

    func test_moreThanTwiceTheGoal_fillsTheSecondLapOnly() {
        XCTAssertEqual(DayBalance(eaten: 6000, goal: 2000).overflowFraction, 1)
    }

    func test_withoutAGoal_nothingIsOver() {
        let balance = DayBalance(eaten: 500, goal: 0)

        XCTAssertFalse(balance.isOver)
        XCTAssertEqual(balance.fillFraction, 0)
    }
}
