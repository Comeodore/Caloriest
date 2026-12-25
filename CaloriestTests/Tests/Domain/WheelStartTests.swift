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

    func test_target_isRoundedToOneDecimal() throws {
        let target = try XCTUnwrap(WheelStart.targetKg(goal: .lose, currentKg: 84.26))
        XCTAssertEqual(target, 79.3, accuracy: 0.0001)
    }

    func test_losing_neverStartsBelowTheLowestWeight() throws {
        let target = try XCTUnwrap(WheelStart.targetKg(goal: .lose, currentKg: 32))
        XCTAssertEqual(target, 30, accuracy: 0.0001)
    }

    func test_gaining_neverStartsAboveTheHighestWeight() throws {
        let target = try XCTUnwrap(WheelStart.targetKg(goal: .gain, currentKg: 219))
        XCTAssertEqual(target, 220, accuracy: 0.0001)
    }

    func test_losingAtTheLowestWeight_hasNoTarget() {
        XCTAssertNil(WheelStart.targetKg(goal: .lose, currentKg: 30))
    }

    func test_gainingAtTheHighestWeight_hasNoTarget() {
        XCTAssertNil(WheelStart.targetKg(goal: .gain, currentKg: 220))
    }

    func test_maintaining_hasNoTarget() {
        XCTAssertNil(WheelStart.targetKg(goal: .maintain, currentKg: 84))
    }
}
