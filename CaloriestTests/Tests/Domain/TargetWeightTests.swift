import XCTest
@testable import Caloriest

@MainActor
final class TargetWeightTests: BaseTestCase {

    private func assertRange(
        _ goal: Goal,
        _ currentKg: Double,
        _ lowest: Double,
        _ highest: Double,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let range = try XCTUnwrap(TargetWeight.range(goal: goal, currentKg: currentKg), file: file, line: line)
        XCTAssertEqual(range.lowerBound, lowest, accuracy: 0.0001, file: file, line: line)
        XCTAssertEqual(range.upperBound, highest, accuracy: 0.0001, file: file, line: line)
    }

    private func assertNearest(
        to kg: Double,
        _ goal: Goal,
        _ currentKg: Double,
        is expected: Double,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let nearest = try XCTUnwrap(
            TargetWeight.nearest(to: kg, goal: goal, currentKg: currentKg),
            file: file,
            line: line
        )
        XCTAssertEqual(nearest, expected, accuracy: 0.0001, file: file, line: line)
    }

    func test_range_losing_endsJustBelowTheCurrentWeight() throws {
        try assertRange(.lose, 82.4, 30.0, 82.3)
    }

    func test_range_gaining_startsJustAboveTheCurrentWeight() throws {
        try assertRange(.gain, 82.4, 82.5, 220.0)
    }

    func test_range_losingAtTheLowestWeight_isMissing() {
        XCTAssertNil(TargetWeight.range(goal: .lose, currentKg: 30.0))
        XCTAssertNil(TargetWeight.range(goal: .lose, currentKg: 30.04), "rounds to 30.0")
    }

    func test_range_gainingAtTheHighestWeight_isMissing() {
        XCTAssertNil(TargetWeight.range(goal: .gain, currentKg: 220.0))
        XCTAssertNil(TargetWeight.range(goal: .gain, currentKg: 219.96), "rounds to 220.0")
    }

    func test_nearest_insideTheRange_isTheTargetItself() throws {
        try assertNearest(to: 78, .lose, 84, is: 78)
        try assertNearest(to: 90.5, .gain, 84, is: 90.5)
    }

    func test_nearest_onTheWrongSide_isOneStepFromTheCurrentWeight() throws {
        try assertNearest(to: 75, .lose, 74.5, is: 74.4)
        try assertNearest(to: 75, .gain, 80, is: 80.1)
    }

    func test_nearest_beyondTheLimits_isTheLimit() throws {
        try assertNearest(to: 25, .lose, 84, is: 30)
        try assertNearest(to: 230, .gain, 84, is: 220)
    }
}
