import XCTest
@testable import Caloriest

@MainActor
final class NutritionBasisTests: BaseTestCase {

    func test_switchablePortion_thatIsShownAs100_isNotOffered() {
        XCTAssertNil(
            NutritionBasis.switchablePortion(100.04),
            "100.04 formats to \"100\" via MacroFormat.oneDecimal (100.04×10=1000.4 rounds to 1000 → \"100\"), " +
                "display-equal to 100 → nil. Catches: an exact-Double compare (100.04 != 100) that would wrongly " +
                "treat this as switchable, exposing a redundant near-identical portion basis."
        )
    }

    func test_switchablePortion_of120_isOffered() {
        XCTAssertEqual(
            NutritionBasis.switchablePortion(120),
            120,
            "A clearly-distinct portion (120) must pass through unchanged. Catches: the function always returning " +
                "nil regardless of input."
        )
    }

    func test_perPortionMacros_ofUnknownMacros_areUnknown() {
        XCTAssertNil(
            NutritionBasis.perPortionMacros(per100: nil, portionGrams: 120),
            "Unknown macros per 100 g stay unknown per portion; they never become zeros."
        )
    }

    func test_perPortionMacros_at120g_scaleCaloriesAndEveryMacro() throws {
        let per100 = CachedMacros(kcal: 539, p: 6.3, f: 30.8, c: 57.6)
        let scaled = try XCTUnwrap(
            NutritionBasis.perPortionMacros(per100: per100, portionGrams: 120),
            "perPortionMacros must be non-nil for a valid per100 and a positive portion."
        )
        XCTAssertEqual(scaled.kcal, 646.8, accuracy: 1e-9,
                       "Hand-computed: 539 × 120/100 = 646.8 kcal. Catches: dividing by the wrong denominator " +
                           "(e.g. ×100/120, the inverse scale) or leaving kcal unscaled.")
        XCTAssertEqual(scaled.p, 7.56, accuracy: 1e-9,
                       "Hand-computed: 6.3 × 1.2 = 7.56 g protein. Catches: p swapped with another field or " +
                           "scaled by a stale factor.")
        XCTAssertEqual(scaled.f, 36.96, accuracy: 1e-9,
                       "Hand-computed: 30.8 × 1.2 = 36.96 g fat. Catches: f left unscaled (would read 30.8) or " +
                           "swapped with p/c.")
        XCTAssertEqual(scaled.c, 69.12, accuracy: 1e-9,
                       "Hand-computed: 57.6 × 1.2 = 69.12 g carbs. Catches: c left unscaled (would read 57.6) or " +
                           "swapped with kcal.")
    }

    func test_perPortionKcal_539_at120g_returns646_8() throws {
        let value = try XCTUnwrap(NutritionBasis.perPortionKcal(per100Kcal: 539, portionGrams: 120))
        XCTAssertEqual(value, 646.8, accuracy: 1e-9,
                       "Hand-computed: 539 × 120/100 = 646.8. Same worked example as perPortionMacros — the two " +
                           "kcal paths must agree exactly. Catches: perPortionKcal using a different (e.g. rounded) " +
                           "formula than perPortionMacros's kcal field.")
    }

    func test_perPortionKcal_ofUnknownCalories_isUnknown() {
        XCTAssertNil(
            NutritionBasis.perPortionKcal(per100Kcal: nil, portionGrams: 120),
            "A nil per100Kcal must produce nil — honest-numbers, never fabricate a kcal figure. Catches: a `?? 0` " +
                "default that would surface a fake 0 kcal instead of refusing to compute."
        )
    }
}
