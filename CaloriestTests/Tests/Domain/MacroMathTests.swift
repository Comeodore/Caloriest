import XCTest
@testable import Caloriest

@MainActor
final class MacroMathTests: BaseTestCase {

    func test_kcal_100gProtein_50gFat_200gCarbs_returns1650_expectedFromSpec() {
        XCTAssertEqual(
            MacroMath.kcal(protein: 100, fat: 50, carbs: 200),
            1650.0,
            accuracy: 0.001,
            "Atwater factors 4/9/4 (CLAUDE.md §7.4, caloriest-bmr-math §5): " +
                "4×100 + 9×50 + 4×200 = 400 + 450 + 800 = 1650. " +
                "Catches: a swapped factor (e.g. 9 for protein instead of fat) or a dropped term."
        )
    }

    func test_kcal_zeroMacros_returnsZero_expectedFromSpec() {
        XCTAssertEqual(
            MacroMath.kcal(protein: 0, fat: 0, carbs: 0),
            0.0,
            accuracy: 0.001,
            "4×0 + 9×0 + 4×0 = 0. Catches a stray additive constant leaking a non-zero baseline."
        )
    }

    func test_kcal_onlyFat_50g_returns450_isolatesFatFactor_expectedFromSpec() {
        XCTAssertEqual(
            MacroMath.kcal(protein: 0, fat: 50, carbs: 0),
            450.0,
            accuracy: 0.001,
            "Isolates the fat term: 9×50 = 450 with protein/carbs at 0. " +
                "Catches the fat factor being written as 4 (matching protein/carbs) instead of 9."
        )
    }

    func test_kcal_onlyProtein_50g_returns200_isolatesProteinFactor_expectedFromSpec() {
        XCTAssertEqual(
            MacroMath.kcal(protein: 50, fat: 0, carbs: 0),
            200.0,
            accuracy: 0.001,
            "Isolates the protein term: 4×50 = 200. Catches protein factor accidentally set to 9."
        )
    }

    func test_kcal_onlyCarbs_50g_returns200_isolatesCarbsFactor_expectedFromSpec() {
        XCTAssertEqual(
            MacroMath.kcal(protein: 0, fat: 0, carbs: 50),
            200.0,
            accuracy: 0.001,
            "Isolates the carbs term: 4×50 = 200. Catches carbs factor accidentally set to 9."
        )
    }

    func test_split_defaultSplitGrams_recoversApproximately30_30_40_expectedFromSpec() throws {
        let grams = MacroGrams.from(dailyKcal: 2000, split: .default)
        let split = try XCTUnwrap(
            MacroMath.split(fromGramsProtein: grams.protein, fat: grams.fat, carbs: grams.carbs),
            "2000 kcal split into non-zero grams must never yield a nil split."
        )
        XCTAssertEqual(
            split.protein, 0.30, accuracy: 0.001,
            "Round-trip: protein share = (4×150)/(4×150 + 9×66.67 + 4×200) ≈ 600/2000.03 ≈ 0.30. " +
                "Catches numerator/denominator using the wrong macro's kcal contribution."
        )
        XCTAssertEqual(split.fat, 0.30, accuracy: 0.001,
                       "Fat share ≈ (9×66.67)/2000.03 ≈ 0.30. Catches a fat/protein share swap.")
        XCTAssertEqual(split.carbs, 0.40, accuracy: 0.001,
                       "Carbs share ≈ (4×200)/2000.03 ≈ 0.40. Catches a carbs share computed from the wrong factor.")
    }

    func test_split_allZeroGrams_returnsNil_zeroTotalBoundary_expectedFromSpec() {
        XCTAssertNil(
            MacroMath.split(fromGramsProtein: 0, fat: 0, carbs: 0),
            "Spec: split is defined as a share of total kcal; a zero total has no meaningful share " +
                "and must return nil rather than divide by zero. " +
                "Catches a missing/inverted guard that would return NaN or a bogus zero-filled split instead of nil."
        )
    }

    func test_split_onlyProteinGrams_returnsFullProteinShare_expectedFromSpec() throws {
        let split = try XCTUnwrap(MacroMath.split(fromGramsProtein: 50, fat: 0, carbs: 0))
        XCTAssertEqual(split.protein, 1.0, accuracy: 0.0001,
                       "Single-macro input: proteinKcal=200, total=200, share=200/200=1.0. " +
                           "Catches the total baseline being computed from a stale/previous total.")
        XCTAssertEqual(split.fat, 0.0, accuracy: 0.0001)
        XCTAssertEqual(split.carbs, 0.0, accuracy: 0.0001)
    }

    func test_split_negativeTotal_returnsNil_belowZeroBoundary_expectedFromSpec() {
        XCTAssertNil(
            MacroMath.split(fromGramsProtein: -100, fat: 0, carbs: 0),
            "Spec guard is 'total > 0'; a pathological negative-gram input must also return nil, " +
                "not a share > 1.0 or negative. Catches a guard written as 'total != 0' instead of 'total > 0', " +
                "which would let a negative total through and produce a nonsensical inverted share."
        )
    }

    func test_split_componentsSumToOne_whenNonNil_expectedFromSpec() throws {
        let split = try XCTUnwrap(MacroMath.split(fromGramsProtein: 120, fat: 40, carbs: 250))
        let sum = split.protein + split.fat + split.carbs
        XCTAssertEqual(sum, 1.0, accuracy: 1e-6,
                       "Three shares of the same total kcal must sum to exactly 1.0. " +
                           "Catches a share computed against a partial or mismatched total for one macro.")
    }
}
