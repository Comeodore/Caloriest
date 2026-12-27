import XCTest
@testable import Caloriest

@MainActor
final class WheelStartTests: BaseTestCase {

    func test_losing_startsFiveKilosBelow() throws {
        let target = try XCTUnwrap(WheelStart.targetKg(goal: .lose, currentKg: 84))
        XCTAssertEqual(target, 79, accuracy: 0.0001)
    }

    func test_gaining_startsThreeKilosAbove() throws {
        let target = try XCTUnwrap(WheelStart.targetKg(goal: .gain, currentKg: 60))
        XCTAssertEqual(target, 63, accuracy: 0.0001)
    }

    func test_losing_neverStartsBelowTheLowestWeight() throws {
        let target = try XCTUnwrap(WheelStart.targetKg(goal: .lose, currentKg: 32))
        XCTAssertEqual(target, 30, accuracy: 0.0001)
    }
}
