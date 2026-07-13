import XCTest
@testable import Caloriest

@MainActor
final class CachedMacrosScaleTests: BaseTestCase {

    func test_scaled_worked200_10_5_20_byOneAndHalf_returns300_15_7_5_30() {
        let macros = CachedMacros(kcal: 200, p: 10, f: 5, c: 20)
        let scaled = macros.scaled(by: 1.5)
        XCTAssertEqual(scaled.kcal, 300, accuracy: 0.0001,
                       "Hand-computed: 200 × 1.5 = 300 kcal. Catches: kcal not scaled, or scaled by another field's factor.")
        XCTAssertEqual(scaled.p, 15, accuracy: 0.0001,
                       "Hand-computed: 10 × 1.5 = 15 g protein. Catches: p swapped with another field (all four " +
                           "fixture values are distinct, so a swap changes the result).")
        XCTAssertEqual(scaled.f, 7.5, accuracy: 0.0001,
                       "Hand-computed: 5 × 1.5 = 7.5 g fat. Catches: f left unscaled (would read 5) or swapped with p/c.")
        XCTAssertEqual(scaled.c, 30, accuracy: 0.0001,
                       "Hand-computed: 20 × 1.5 = 30 g carbs. Catches: c left unscaled (would read 20) or swapped with kcal.")
    }

    func test_scaled_byZero_returnsAllZero() {
        let macros = CachedMacros(kcal: 200, p: 10, f: 5, c: 20)
        let scaled = macros.scaled(by: 0)
        XCTAssertEqual(
            scaled,
            CachedMacros.zero,
            "Any non-zero macro set scaled by a zero factor must reduce to CachedMacros.zero on every field. " +
                "Catches: leaving one field unmultiplied (e.g. kcal += factor instead of kcal *= factor), which " +
                "would leave a non-zero residual instead of exact zero."
        )
    }

    func test_scaled_byOne_returnsUnchanged() {
        let macros = CachedMacros(kcal: 200, p: 10, f: 5, c: 20)
        let scaled = macros.scaled(by: 1)
        XCTAssertEqual(
            scaled,
            macros,
            "Scaling by the identity factor 1 must return the exact original values. Catches: an additive bug " +
                "(e.g. kcal + factor instead of kcal * factor) that would leave a 1-scaled result off by a constant."
        )
    }

    func test_scaled_inverseOfPer100gLaw_recoversOriginalPer100g_perRecipesMdSpec4() {
        let per100g = CachedMacros(kcal: 200, p: 10, f: 5, c: 20)
        let grams = 150.0
        let totals = per100g.scaled(by: grams / 100.0)
        XCTAssertEqual(totals.kcal, 300, accuracy: 0.0001,
                       "recipes.md §2/§4 law: totals = per100g × grams/100 — 200 × 1.5 = 300 kcal for a 150 g portion.")
        let recovered = totals.scaled(by: 100.0 / grams)
        XCTAssertEqual(recovered.kcal, per100g.kcal, accuracy: 0.0001,
                       "recipes.md §2 inverse law: per100g = totals × 100/grams must exactly recover the original " +
                           "per-100g kcal. Catches: an asymmetric or non-invertible scaling implementation.")
        XCTAssertEqual(recovered.p, per100g.p, accuracy: 0.0001,
                       "Inverse law must recover protein too, not just kcal.")
        XCTAssertEqual(recovered.f, per100g.f, accuracy: 0.0001,
                       "Inverse law must recover fat too.")
        XCTAssertEqual(recovered.c, per100g.c, accuracy: 0.0001,
                       "Inverse law must recover carbs too.")
    }
}
