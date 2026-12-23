import XCTest
@testable import Caloriest

@MainActor
final class DayBalanceTests: BaseTestCase {

    func test_belowTheGoal_somethingIsLeft() {
        let balance = DayBalance(eaten: 960, goal: 2380)

        XCTAssertEqual(balance.remaining, 1420)
        XCTAssertEqual(balance.fillFraction, 0.4034, accuracy: 0.0001)
    }

    func test_exactlyTheGoal_nothingIsLeft_andTheRingIsFull() {
        let balance = DayBalance(eaten: 2380, goal: 2380)

        XCTAssertEqual(balance.remaining, 0)
        XCTAssertEqual(balance.fillFraction, 1)
    }

    func test_aboveTheGoal_nothingIsLeft_andTheRingStaysFull() {
        let balance = DayBalance(eaten: 2742, goal: 2250)

        XCTAssertEqual(balance.remaining, 0)
        XCTAssertEqual(balance.fillFraction, 1)
    }

    func test_moreThanTwiceTheGoal_nothingIsLeft_andTheRingStaysFull() {
        let balance = DayBalance(eaten: 6000, goal: 2000)

        XCTAssertEqual(balance.remaining, 0)
        XCTAssertEqual(balance.fillFraction, 1)
    }

    func test_withoutAGoal_theRingIsEmpty() {
        let balance = DayBalance(eaten: 500, goal: 0)

        XCTAssertEqual(balance.remaining, 0)
        XCTAssertEqual(balance.fillFraction, 0)
    }
}
