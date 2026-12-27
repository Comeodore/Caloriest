import XCTest
@testable import Caloriest

@MainActor
final class WeightJourneyTests: BaseTestCase {

    func test_losing_partOfTheWay_isNegativeChange_andItsShare() throws {
        let journey = try XCTUnwrap(WeightJourney(startKg: 90.2, currentKg: 84.2, goal: .lose, targetKg: 78))

        XCTAssertEqual(journey.changeKg, -6.0, accuracy: 0.0001)
        XCTAssertEqual(journey.fraction, 0.4918, accuracy: 0.0001)
    }

    func test_gaining_partOfTheWay_isPositiveChange_andItsShare() throws {
        let journey = try XCTUnwrap(WeightJourney(startKg: 60, currentKg: 63, goal: .gain, targetKg: 68))

        XCTAssertEqual(journey.changeKg, 3, accuracy: 0.0001)
        XCTAssertEqual(journey.fraction, 0.375, accuracy: 0.0001)
    }

    func test_maintaining_neverHasAJourney() {
        XCTAssertNil(WeightJourney(startKg: 90, currentKg: 85, goal: .maintain, targetKg: 80))
        XCTAssertNil(WeightJourney(startKg: 60, currentKg: 63, goal: .maintain, targetKg: 68))
    }

    func test_targetEqualToStart_thereIsNoJourney() {
        XCTAssertNil(WeightJourney(startKg: 80, currentKg: 79, goal: .lose, targetKg: 80))
        XCTAssertNil(WeightJourney(startKg: 80, currentKg: 81, goal: .gain, targetKg: 80))
    }

    func test_movingAwayFromTheTarget_fractionStaysAtZero() throws {
        let losing = try XCTUnwrap(WeightJourney(startKg: 90, currentKg: 91, goal: .lose, targetKg: 80))
        let gaining = try XCTUnwrap(WeightJourney(startKg: 60, currentKg: 59, goal: .gain, targetKg: 68))

        XCTAssertEqual(losing.changeKg, 1, accuracy: 0.0001)
        XCTAssertEqual(losing.fraction, 0)
        XCTAssertEqual(gaining.changeKg, -1, accuracy: 0.0001)
        XCTAssertEqual(gaining.fraction, 0)
    }

    func test_passingTheTarget_fractionStaysAtOne() throws {
        let losing = try XCTUnwrap(WeightJourney(startKg: 90, currentKg: 79, goal: .lose, targetKg: 80))
        let gaining = try XCTUnwrap(WeightJourney(startKg: 60, currentKg: 69, goal: .gain, targetKg: 68))

        XCTAssertEqual(losing.changeKg, -11, accuracy: 0.0001)
        XCTAssertEqual(losing.fraction, 1)
        XCTAssertEqual(gaining.changeKg, 9, accuracy: 0.0001)
        XCTAssertEqual(gaining.fraction, 1)
    }
}
