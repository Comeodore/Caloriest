import CaloriestShared
import XCTest
@testable import Caloriest

@MainActor
final class PaceOptionTests: BaseTestCase {

    func test_rawLose_hasThreeStops_fractions10_15_20() {
        let stops = PaceOptions.rawLose
        XCTAssertEqual(stops.count, 3)
        XCTAssertEqual(stops[0].fraction, 0.10, accuracy: 0.0001)
        XCTAssertEqual(stops[1].fraction, 0.15, accuracy: 0.0001)
        XCTAssertEqual(stops[2].fraction, 0.20, accuracy: 0.0001)
    }

    func test_rawGain_hasThreeStops_fractions05_10_15() {
        let stops = PaceOptions.rawGain
        XCTAssertEqual(stops.count, 3)
        XCTAssertEqual(stops[0].fraction, 0.05, accuracy: 0.0001)
        XCTAssertEqual(stops[1].fraction, 0.10, accuracy: 0.0001)
        XCTAssertEqual(stops[2].fraction, 0.15, accuracy: 0.0001)
    }

    func test_rawLose_labels_areGentleOptimalIntensive() {
        let stops = PaceOptions.rawLose
        XCTAssertEqual(stops[0].label, "Gentle")
        XCTAssertEqual(stops[1].label, "Optimal")
        XCTAssertEqual(stops[2].label, "Intensive")
    }

    func test_rawGain_labels_areLeanBulkSteadyFaster() {
        let stops = PaceOptions.rawGain
        XCTAssertEqual(stops[0].label, "Lean Bulk")
        XCTAssertEqual(stops[1].label, "Steady")
        XCTAssertTrue(stops[2].label.contains("Faster"))
    }

    func test_options_maintain_returnsEmpty() {
        let result = PaceOptions.options(for: .maintain, tdee: 2000, sex: .male)
        XCTAssertTrue(result.isEmpty)
    }

    func test_options_gain_returnsAllThreeStops_noFloorFilter() {
        let result = PaceOptions.options(for: .gain, tdee: 1300, sex: .male)
        XCTAssertEqual(result.count, 3)
        XCTAssertEqual(result[0].fraction, 0.05, accuracy: 0.0001)
        XCTAssertEqual(result[1].fraction, 0.10, accuracy: 0.0001)
        XCTAssertEqual(result[2].fraction, 0.15, accuracy: 0.0001)
    }

    func test_options_gain_evenVeryLowTDEE_returnsAllThreeStops_gainHasNoFloorFilter() {
        let result = PaceOptions.options(for: .gain, tdee: 800, sex: .female)
        XCTAssertEqual(result.count, 3)
    }

    func test_options_lose_tdee2000_male_allThreeStopsVisible() {
        let result = PaceOptions.options(for: .lose, tdee: 2000, sex: .male)
        XCTAssertEqual(result.count, 3)
    }

    func test_options_lose_tdee1600_male_onlyGentleVisible_viaFallback() {
        let result = PaceOptions.options(for: .lose, tdee: 1600, sex: .male)
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result[0].fraction, 0.10, accuracy: 0.0001)
    }

    func test_options_lose_tdee1400_female_onlyGentleVisible() {
        let result = PaceOptions.options(for: .lose, tdee: 1400, sex: .female)
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result[0].fraction, 0.10, accuracy: 0.0001)
    }

    func test_options_lose_tdee2400_female_allThreeStopsVisible_matchesSkillTable() {
        let result = PaceOptions.options(for: .lose, tdee: 2400, sex: .female)
        XCTAssertEqual(result.count, 3)
    }

    func test_options_lose_tdee1300_male_fallbackKeepsGentlest_evenThoughItViolatesFloor() {
        let result = PaceOptions.options(for: .lose, tdee: 1300, sex: .male)
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result[0].fraction, 0.10, accuracy: 0.0001)
    }

    func test_clamp_exactMatch_returnsSameFraction() {
        let result = PaceOptions.clamp(0.15, to: .lose, tdee: 2000, sex: .male)
        XCTAssertEqual(result, 0.15, accuracy: 0.0001)
    }

    func test_clamp_fractionAboveHighestValidStop_returnsHighestValidStop() {
        let result = PaceOptions.clamp(0.25, to: .lose, tdee: 2000, sex: .male)
        XCTAssertEqual(result, 0.20, accuracy: 0.0001)
    }

    func test_clamp_fractionBelowLowestStop_returnsLowestStop() {
        let result = PaceOptions.clamp(0.05, to: .lose, tdee: 2000, sex: .male)
        XCTAssertEqual(result, 0.10, accuracy: 0.0001)
    }

    func test_clamp_maintain_returnsFractionUnchanged() {
        let result = PaceOptions.clamp(0.15, to: .maintain, tdee: 2000, sex: .male)
        XCTAssertEqual(result, 0.15, accuracy: 0.0001)
    }

    func test_clamp_gain_allStopsAlwaysPresent_noFloorFilter() {
        let result = PaceOptions.clamp(0.12, to: .gain, tdee: 2000, sex: .male)
        XCTAssertEqual(result, 0.10, accuracy: 0.0001)
    }

    func test_options_lose_male_tdee1800_intensiveStopFilteredByFloor_perSchema7_4() {
        let visibleStops = PaceOptions.options(for: .lose, tdee: 1800, sex: .male)

        let fractions = visibleStops.map(\.fraction)
        XCTAssertFalse(fractions.contains(0.20),
                       "caloriest-bmr-math §3 / CLAUDE.md §7.4: TDEE=1800, male, NHLBI_male floor=1500; " +
                           "0.20 stop → 1800×0.80=1440 < 1500 floor → stop filtered out. " +
                           "Spec: 'a stop is hidden when tdee×(1−stop) < KcalFloor.effective(sex,tdee)'")
        XCTAssertTrue(fractions.contains(0.15),
                      "caloriest-bmr-math §3: 0.15 stop → 1800×0.85=1530 ≥ 1500 floor → stop kept")
        XCTAssertTrue(fractions.contains(0.10),
                      "caloriest-bmr-math §3: 0.10 stop → 1800×0.90=1620 ≥ 1500 floor → stop kept")
    }

    func test_clamp_lose_male_tdee1800_currentFraction020_clampsToHighestValidStop015_perSchema5_3() {
        let clamped = PaceOptions.clamp(0.20, to: .lose, tdee: 1800, sex: .male)

        XCTAssertEqual(clamped, 0.15, accuracy: 0.0001,
                       "CLAUDE.md §5.3: 'PaceOptions.clamp snaps paceFraction to highest valid stop ≤ current fraction'; " +
                           "TDEE=1800 male filters 0.20 → clamp(0.20) returns 0.15. " +
                           "Auto-clamp invariant from RevealStepView.reclampIfNeeded() when user backtracks to Body/Activity.")
    }
}
