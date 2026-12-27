import XCTest
@testable import Caloriest

@MainActor
final class MacroMathTests: BaseTestCase {

    func test_kcal_100gProtein_50gFat_200gCarbs_returns1650() {
        XCTAssertEqual(
            MacroMath.kcal(protein: 100, fat: 50, carbs: 200),
            1650.0,
            accuracy: 0.001,
            "Atwater factors 4/9/4: 4×100 + 9×50 + 4×200 = 400 + 450 + 800 = 1650. Catches: a swapped factor (e.g. 9 " +
                "for protein instead of fat) or a dropped term."
        )
    }

    func test_split_ofTheDefaultGrams_is30_30_40() throws {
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

    func test_split_ofNoGrams_isMissing() {
        XCTAssertNil(
            MacroMath.split(fromGramsProtein: 0, fat: 0, carbs: 0),
            "Split is defined as a share of total kcal; a zero total has no meaningful share and must return nil " +
                "rather than divide by zero. Catches a missing/inverted guard that would return NaN or a bogus " +
                "zero-filled split instead of nil."
        )
    }
}
