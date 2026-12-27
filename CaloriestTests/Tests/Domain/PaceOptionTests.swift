import XCTest
@testable import Caloriest

@MainActor
final class PaceOptionTests: BaseTestCase {

    func test_options_gain_areAllThree_alsoAtALowTDEE() {
        let result = PaceOptions.options(for: .gain, tdee: 1300, sex: .male)
        XCTAssertEqual(result.count, 3)
        assertFractionEqual(result[0].fraction, 0.05)
        assertFractionEqual(result[1].fraction, 0.10)
        assertFractionEqual(result[2].fraction, 0.15)
    }

    func test_options_lose_areAllThree_whenNoneIsBelowTheFloor() {
        let result = PaceOptions.options(for: .lose, tdee: 2000, sex: .male)
        XCTAssertEqual(result.count, 3)
    }

    func test_options_lose_keepTheGentlest_whenAllAreBelowTheFloor() {
        let result = PaceOptions.options(for: .lose, tdee: 1300, sex: .male)
        XCTAssertEqual(result.count, 1)
        assertFractionEqual(result[0].fraction, 0.10)
    }

    func test_clamp_slowerThanEveryPace_isTheGentlest() {
        let result = PaceOptions.clamp(0.05, to: .lose, tdee: 2000, sex: .male)
        assertFractionEqual(result, 0.10)
    }

    func test_options_lose_hideAPaceBelowTheFloor() {
        let visibleStops = PaceOptions.options(for: .lose, tdee: 1800, sex: .male)

        let fractions = visibleStops.map(\.fraction)
        XCTAssertFalse(fractions.contains(0.20),
                       "TDEE=1800, male, NHLBI_male floor=1500; " +
                           "0.20 stop → 1800×0.80=1440 < 1500 floor → stop filtered out. " +
                           "A stop is hidden when tdee×(1−stop) < KcalFloor.effective(sex,tdee).")
        XCTAssertTrue(fractions.contains(0.15),
                      "0.15 stop → 1800×0.85=1530 ≥ 1500 floor → stop kept")
        XCTAssertTrue(fractions.contains(0.10),
                      "0.10 stop → 1800×0.90=1620 ≥ 1500 floor → stop kept")
    }

    func test_clamp_aHiddenPace_becomesTheFastestVisibleOne() {
        let clamped = PaceOptions.clamp(0.20, to: .lose, tdee: 1800, sex: .male)

        assertFractionEqual(clamped, 0.15)
    }
}
