import XCTest
@testable import Caloriest

@MainActor
final class WeightProgressTests: BaseTestCase {

    private func sample(_ day: String, kg: Double) throws -> WeightSample {
        let parsed = try XCTUnwrap(CalendarDay(iso: day))
        return try XCTUnwrap(WeightSample(day: parsed, kg: kg))
    }

    func test_delta_ofOneWeight_isMissing() throws {
        let progress = try WeightProgress.make(
            visible: [sample("2026-08-24", kg: 80)],
            currentKg: 80,
            goal: .lose,
            targetKg: 75
        )
        XCTAssertNil(
            progress.deltaKg,
            "A single visible entry has no 'first vs last' comparison to make, so delta must stay nil (never 0, " +
                "which would misleadingly read as 'no change'). Catches: a guard requiring only >= 1 sample instead " +
                "of >= 2."
        )
    }

    func test_delta_isTheLastWeightMinusTheFirst() throws {
        let visible = try [
            sample("2026-08-01", kg: 60),
            sample("2026-08-10", kg: 999),
            sample("2026-08-20", kg: 65)
        ]
        let progress = WeightProgress.make(visible: visible, currentKg: 65, goal: .lose, targetKg: 60)
        let delta = try XCTUnwrap(progress.deltaKg, "3 visible samples must produce a non-nil delta.")
        XCTAssertEqual(
            delta, 5, accuracy: 0.0001,
            "The delta is last visible − first visible. 65 − 60 = 5, and the middle sample's wildly different value " +
                "(999) must be irrelevant. Catches: an average-based delta, or the middle sample leaking into the " +
                "computation instead of being ignored."
        )
    }

    func test_target_losing_toGoIsCurrentMinusTarget() {
        let progress = WeightProgress.make(visible: [], currentKg: 80, goal: .lose, targetKg: 75)
        XCTAssertEqual(
            progress.target, .toGo(kg: 5),
            "For lose the rest is current − target. 80 − 75 = 5. Catches: the subtraction operands swapped (would " +
                "report −5) or the lose/gain branches transposed."
        )
    }

    func test_target_gaining_toGoIsTargetMinusCurrent() {
        let progress = WeightProgress.make(visible: [], currentKg: 70, goal: .gain, targetKg: 75)
        XCTAssertEqual(
            progress.target, .toGo(kg: 5),
            "For gain the rest is target − current. 75 − 70 = 5. Catches: the lose formula (current − target) being " +
                "reused for gain, which would report −5 instead of +5."
        )
    }

    func test_target_thatIsPassed_isReached() {
        let progress = WeightProgress.make(visible: [], currentKg: 73, goal: .lose, targetKg: 75)
        XCTAssertEqual(
            progress.target, .reached,
            "At or past the target the strip says \"Target reached\". current 73 is past the 75 target, so remaining " +
                "= −2, which is < 0.05 -> reached. Catches: a naive '>= 0' guard that would treat a negative " +
                "remaining as an invalid state instead of an overshoot."
        )
    }

    func test_target_maintaining_isUnset() {
        let progress = WeightProgress.make(visible: [], currentKg: 80, goal: .maintain, targetKg: 75)
        XCTAssertEqual(
            progress.target, .unset,
            "The target strip is absent entirely when goal == .maintain. Catches: the maintain guard being dropped, " +
                "which would compute a spurious toGo/reached state for a goal with no directional target."
        )
    }
}
