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

    func test_range_roundsTheCurrentWeightFirst() throws {
        try assertRange(.lose, 84.26, 30.0, 84.2)
        try assertRange(.lose, 84.24, 30.0, 84.1)
        try assertRange(.gain, 84.26, 84.4, 220.0)
        try assertRange(.gain, 84.24, 84.3, 220.0)
    }

    func test_range_oneStepFromTheLimit_hasOneValue() throws {
        try assertRange(.lose, 30.1, 30.0, 30.0)
        try assertRange(.gain, 219.9, 220.0, 220.0)
    }

    func test_range_atTheFarLimit_isTheWidest() throws {
        try assertRange(.lose, 220.0, 30.0, 219.9)
        try assertRange(.gain, 30.0, 30.1, 220.0)
    }

    func test_range_losingAtTheLowestWeight_isMissing() {
        XCTAssertNil(TargetWeight.range(goal: .lose, currentKg: 30.0))
        XCTAssertNil(TargetWeight.range(goal: .lose, currentKg: 30.04), "rounds to 30.0")
    }

    func test_range_gainingAtTheHighestWeight_isMissing() {
        XCTAssertNil(TargetWeight.range(goal: .gain, currentKg: 220.0))
        XCTAssertNil(TargetWeight.range(goal: .gain, currentKg: 219.96), "rounds to 220.0")
    }

    func test_range_maintaining_isMissing() {
        XCTAssertNil(TargetWeight.range(goal: .maintain, currentKg: 80))
    }

    func test_nearest_insideTheRange_isTheTargetItself() throws {
        try assertNearest(to: 78, .lose, 84, is: 78)
        try assertNearest(to: 90.5, .gain, 84, is: 90.5)
    }

    func test_nearest_onABound_isTheTargetItself() throws {
        try assertNearest(to: 82.3, .lose, 82.4, is: 82.3)
        try assertNearest(to: 30, .lose, 82.4, is: 30)
        try assertNearest(to: 82.5, .gain, 82.4, is: 82.5)
        try assertNearest(to: 220, .gain, 82.4, is: 220)
    }

    func test_nearest_finerThanATenth_isAValueOfTheWheel() throws {
        let cases: [(stored: Double, goal: Goal, expected: Double)] = [
            (82.29999, .lose, 82.3),
            (82.30001, .lose, 82.3),
            (82.35, .gain, 82.5)
        ]
        for (stored, goal, expected) in cases {
            let nearest = try XCTUnwrap(TargetWeight.nearest(to: stored, goal: goal, currentKg: 82.4))
            XCTAssertEqual(nearest, expected, accuracy: 0.000001, "stored \(stored)")
        }
    }

    func test_nearest_onTheWrongSide_isOneStepFromTheCurrentWeight() throws {
        try assertNearest(to: 75, .lose, 74.5, is: 74.4)
        try assertNearest(to: 75, .gain, 80, is: 80.1)
    }

    func test_nearest_equalToTheCurrentWeight_isOneStepAway() throws {
        try assertNearest(to: 84, .lose, 84, is: 83.9)
        try assertNearest(to: 84, .gain, 84, is: 84.1)
    }

    func test_nearest_beyondTheLimits_isTheLimit() throws {
        try assertNearest(to: 25, .lose, 84, is: 30)
        try assertNearest(to: 230, .gain, 84, is: 220)
    }

    func test_nearest_withoutARange_isMissing() {
        XCTAssertNil(TargetWeight.nearest(to: 75, goal: .maintain, currentKg: 80))
        XCTAssertNil(TargetWeight.nearest(to: 30, goal: .lose, currentKg: 30))
        XCTAssertNil(TargetWeight.nearest(to: 220, goal: .gain, currentKg: 220))
    }
}
