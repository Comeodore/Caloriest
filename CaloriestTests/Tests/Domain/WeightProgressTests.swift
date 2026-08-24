import XCTest
@testable import Caloriest

@MainActor
final class WeightProgressTests: BaseTestCase {

    private func sample(_ day: String, kg: Double) throws -> WeightSample {
        let parsed = try XCTUnwrap(CalendarDay(iso: day))
        return try XCTUnwrap(WeightSample(day: parsed, kg: kg))
    }

    func test_make_zeroVisible_deltaIsNil_expectedFromSpec() {
        let progress = WeightProgress.make(visible: [], currentKg: 80, goal: .lose, targetKg: 75)
        XCTAssertNil(
            progress.deltaKg,
            "Spec (docs/features/weight.md): 'a delta chip ... rendered only with >= 2 visible entries — never " +
                "a fabricated 0'. Zero visible samples must yield nil, not 0. Catches: a default-to-zero delta " +
                "instead of nil when there is nothing to compare."
        )
    }

    func test_make_oneVisible_deltaIsNil_expectedFromSpec() throws {
        let progress = try WeightProgress.make(
            visible: [sample("2026-08-24", kg: 80)],
            currentKg: 80,
            goal: .lose,
            targetKg: 75
        )
        XCTAssertNil(
            progress.deltaKg,
            "Spec: a single visible entry has no 'first vs last' comparison to make, so delta must stay nil " +
                "(never 0, which would misleadingly read as 'no change'). Catches: a guard requiring only " +
                ">= 1 sample instead of >= 2."
        )
    }

    func test_make_threeVisible_deltaIsLastMinusFirst_notMiddleInvolved_expectedFromSpec() throws {
        let visible = try [
            sample("2026-08-01", kg: 60),
            sample("2026-08-10", kg: 999),
            sample("2026-08-20", kg: 65)
        ]
        let progress = WeightProgress.make(visible: visible, currentKg: 65, goal: .lose, targetKg: 60)
        let delta = try XCTUnwrap(progress.deltaKg, "3 visible samples must produce a non-nil delta.")
        XCTAssertEqual(
            delta, 5, accuracy: 0.0001,
            "Spec (docs/features/weight.md): '\"−1.2 kg\" = last visible − first visible'. 65 − 60 = 5, and " +
                "the middle sample's wildly different value (999) must be irrelevant. Catches: an average-based " +
                "delta, or the middle sample leaking into the computation instead of being ignored."
        )
    }

    func test_make_lose_toGo_isCurrentMinusTarget_expectedFromSpec() {
        let progress = WeightProgress.make(visible: [], currentKg: 80, goal: .lose, targetKg: 75)
        XCTAssertEqual(
            progress.target, .toGo(kg: 5),
            "Spec (docs/features/weight.md target strip): 'lose -> current − target'. 80 − 75 = 5. Catches: " +
                "the subtraction operands swapped (would report −5) or the lose/gain branches transposed."
        )
    }

    func test_make_gain_toGo_isTargetMinusCurrent_expectedFromSpec() {
        let progress = WeightProgress.make(visible: [], currentKg: 70, goal: .gain, targetKg: 75)
        XCTAssertEqual(
            progress.target, .toGo(kg: 5),
            "Spec: 'gain -> target − current'. 75 − 70 = 5. Catches: the lose formula (current − target) being " +
                "reused for gain, which would report −5 instead of +5."
        )
    }

    func test_make_lose_remainingJustBelowTolerance_reportsReached_boundary_expectedFromSpec() {
        let progress = WeightProgress.make(visible: [], currentKg: 75.04, goal: .lose, targetKg: 75)
        XCTAssertEqual(
            progress.target, .reached,
            "Spec (handoff): 'reached when remaining < 0.05'. remaining = 75.04 − 75 = 0.04 < 0.05. Catches: " +
                "a tolerance value drifted lower (e.g. 0.01) that would misclassify this as still-toGo."
        )
    }

    func test_make_lose_remainingExactlyAtTolerance_isNotReached_stillToGo_boundary_expectedFromSpec() {
        let progress = WeightProgress.make(visible: [], currentKg: 0.05, goal: .lose, targetKg: 0)
        XCTAssertEqual(
            progress.target, .toGo(kg: 0.05),
            "Spec: the reached guard is strict '<', so remaining == 0.05 exactly must NOT count as reached. " +
                "targetKg 0 is chosen so remaining == currentKg - 0 == 0.05 bit-for-bit (subtracting zero " +
                "introduces no floating-point rounding, unlike e.g. 75.05 - 75, which independently verified " +
                "to compute as 0.049999999999997... — a false boundary). Catches: a '<=' comparison that would " +
                "prematurely flip this exact boundary value to .reached."
        )
    }

    func test_make_lose_pastTarget_negativeRemaining_reportsReached_expectedFromSpec() {
        let progress = WeightProgress.make(visible: [], currentKg: 73, goal: .lose, targetKg: 75)
        XCTAssertEqual(
            progress.target, .reached,
            "Spec (docs/features/weight.md): 'at or past target -> \"Target reached\"'. current 73 is past the " +
                "75 target, so remaining = −2, which is < 0.05 -> reached. Catches: a naive '>= 0' guard that " +
                "would treat a negative remaining as an invalid state instead of an overshoot."
        )
    }

    func test_make_maintain_isUnset_evenWithTargetAndCurrentPresent_expectedFromSpec() {
        let progress = WeightProgress.make(visible: [], currentKg: 80, goal: .maintain, targetKg: 75)
        XCTAssertEqual(
            progress.target, .unset,
            "Spec (docs/features/weight.md target strip): 'Absent entirely when goal == .maintain'. Catches: " +
                "the maintain guard being dropped, which would compute a spurious toGo/reached state for a " +
                "goal with no directional target."
        )
    }

    func test_make_nilGoal_isUnset_expectedFromSpec() {
        let progress = WeightProgress.make(visible: [], currentKg: 80, goal: nil, targetKg: 75)
        XCTAssertEqual(
            progress.target, .unset,
            "Spec: no profile goal loaded yet means no directional target can be computed. Catches: force-" +
                "unwrapping a nil goal instead of guarding it into .unset."
        )
    }

    func test_make_nilTargetKg_isUnset_expectedFromSpec() {
        let progress = WeightProgress.make(visible: [], currentKg: 80, goal: .lose, targetKg: nil)
        XCTAssertEqual(
            progress.target, .unset,
            "Spec (docs/features/weight.md target strip): 'Absent entirely when ... targetKg == nil'. Catches: " +
                "a mutant that substitutes 0 for a missing targetKg and computes a bogus (and huge) toGo value."
        )
    }

    func test_make_nilCurrentKg_isUnset_expectedFromSpec() {
        let progress = WeightProgress.make(visible: [], currentKg: nil, goal: .lose, targetKg: 75)
        XCTAssertEqual(
            progress.target, .unset,
            "Spec: with no weight logged yet there is no 'current' to compare against the target. Catches: a " +
                "mutant that substitutes 0 for a missing currentKg, which would report an absurd toGo value " +
                "instead of .unset."
        )
    }
}
