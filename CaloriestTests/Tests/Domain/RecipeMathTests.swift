import XCTest
@testable import Caloriest

@MainActor
final class RecipeMathTests: BaseTestCase {

    private var rafPortions: [RecipeIngredientPortion] {
        [
            RecipeIngredientPortion(grams: 40, per100g: CachedMacros(kcal: 5, p: 0.1, f: 0, c: 0.8)),
            RecipeIngredientPortion(grams: 100, per100g: CachedMacros(kcal: 207, p: 2.8, f: 20, c: 3.7)),
            RecipeIngredientPortion(grams: 15, per100g: CachedMacros(kcal: 400, p: 0, f: 0, c: 99.8))
        ]
    }

    private var sheetPanPortions: [RecipeIngredientPortion] {
        [
            RecipeIngredientPortion(grams: 800, per100g: CachedMacros(kcal: 209, p: 17.2, f: 15.2, c: 0)),
            RecipeIngredientPortion(grams: 350, per100g: CachedMacros(kcal: 40, p: 1.1, f: 0.1, c: 9.3)),
            RecipeIngredientPortion(grams: 220, per100g: CachedMacros(kcal: 86, p: 1.6, f: 0.1, c: 20.1)),
            RecipeIngredientPortion(grams: 30, per100g: CachedMacros(kcal: 884, p: 0, f: 100, c: 0))
        ]
    }

    func test_per100g_withoutACookedWeight_isCountedFromTheRawWeight() {
        let totals = RecipeMath.totals(of: rafPortions)
        let effective = RecipeMath.effectiveWeight(rawWeight: 155, cookedWeightG: nil)
        let per100 = RecipeMath.per100g(totals: totals, effectiveWeight: effective)
        XCTAssertEqual(per100.kcal, 173.5483871, accuracy: 0.001,
                       "Раф fixture: per100g.kcal = 269 × 100 / 155 = 173.548…, cookedWeightG nil → effectiveWeight " +
                           "= rawWeight 155.")
    }

    func test_per100g_withACookedWeight_isCountedFromIt() {
        let totals = RecipeMath.totals(of: sheetPanPortions)
        let effective = RecipeMath.effectiveWeight(rawWeight: 1400, cookedWeightG: 1100)
        let per100 = RecipeMath.per100g(totals: totals, effectiveWeight: effective)
        XCTAssertEqual(per100.kcal, 206.0, accuracy: 0.05,
                       "Sheet-Pan fixture: per100g.kcal = 2266.4 × 100 / 1100 = 206.036… ≈ 206.0; cooked 1100 (Δ " +
                           "−300 g) wins over raw 1400 as the divisor.")
    }

    func test_totalsAndPer100g_ofTwoIngredients_withEveryMacro() {
        let portions = [
            RecipeIngredientPortion(grams: 50, per100g: CachedMacros(kcal: 120, p: 10, f: 2, c: 5)),
            RecipeIngredientPortion(grams: 75, per100g: CachedMacros(kcal: 200, p: 4, f: 8, c: 30))
        ]
        let totals = RecipeMath.totals(of: portions)
        XCTAssertEqual(totals.kcal, 210, accuracy: 0.001,
                       "Hand-computed: 50/100×120 (=60) + 75/100×200 (=150) = 210 kcal.")
        XCTAssertEqual(totals.p, 8, accuracy: 0.001, "Hand-computed: 5 + 3 = 8 g protein.")
        XCTAssertEqual(totals.f, 7, accuracy: 0.001, "Hand-computed: 1 + 6 = 7 g fat.")
        XCTAssertEqual(totals.c, 25, accuracy: 0.001, "Hand-computed: 2.5 + 22.5 = 25 g carbs.")
        let per100 = RecipeMath.per100g(totals: totals, effectiveWeight: 90)
        XCTAssertEqual(per100.kcal, 233.3333, accuracy: 0.001,
                       "Hand-computed: 210 × 100 / 90 = 233.333… kcal per 100 g of the cooked dish.")
        assertDensityInvariant(portions: portions, cookedWeightG: 90)
    }

    func test_per100g_ofNoWeight_isZero_notInfinity() {
        let per100 = RecipeMath.per100g(
            totals: CachedMacros(kcal: 269, p: 3, f: 20, c: 19),
            effectiveWeight: 0
        )
        XCTAssertEqual(per100, CachedMacros.zero,
                       "per100g = totals × 100 / effectiveWeight, only for effectiveWeight > 0 — a zero divisor must " +
                           "return .zero, never NaN/inf.")
    }

    func test_cookedWarn_belowAQuarterOfTheRawWeight() {
        XCTAssertFalse(RecipeMath.cookedWarn(cooked: 350, raw: 1400),
                       "Warn OUTSIDE 25%…300% of raw — exactly 25% (350 of 1400) is inside the band.")
        XCTAssertTrue(RecipeMath.cookedWarn(cooked: 349, raw: 1400),
                      "349 < 1400 × 0.25 = 350 → outside the band → warn (catches kg-vs-g mistakes).")
    }

    func test_cookedWarn_aboveThreeTimesTheRawWeight() {
        XCTAssertFalse(RecipeMath.cookedWarn(cooked: 4200, raw: 1400),
                       "Exactly 300% (4200 of 1400) is inside the band — copy must not presume loss; pasta gains.")
        XCTAssertTrue(RecipeMath.cookedWarn(cooked: 4201, raw: 1400),
                      "4201 > 1400 × 3 = 4200 → outside the band → warn.")
    }

    func test_limits_fitWhatTheServerAccepts() {
        XCTAssertEqual(RecipeMath.gramsRange, 1...5000,
                       "The grams of an ingredient are 1…5000.")
        XCTAssertEqual(RecipeMath.cookedWeightRange, 1...20_000,
                       "cookedWeightG is 1…20000.")
        XCTAssertEqual(RecipeMath.ingredientCountRange, 1...40,
                       "A recipe has 1…40 ingredients.")
        XCTAssertEqual(RecipeDraftViewModel.nameMaxLength, 60,
                       "A name has up to 60 characters.")
    }

    func test_kcal_800gAt209_returns1672() {
        let kcal = RecipeMath.kcal(grams: 800, per100g: CachedMacros(kcal: 209, p: 17.2, f: 15.2, c: 0))
        XCTAssertEqual(kcal, 1672, accuracy: 0.001,
                       "Sheet-Pan fixture: kcal = grams / 100 × per100g.kcal = 800 / 100 × 209 = 8 × 209 = 1672, " +
                           "hand-computed before running. Catches: a swapped divisor (÷1000 → 167.2) or swapped " +
                           "operands (per100g.kcal / 100 × grams still 1672, but grams / per100g.kcal alone would " +
                           "not).")
    }

    private func assertDensityInvariant(
        portions: [RecipeIngredientPortion],
        cookedWeightG: Double?,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let totals = RecipeMath.totals(of: portions)
        let effective = RecipeMath.effectiveWeight(
            rawWeight: portions.reduce(0) { $0 + $1.grams },
            cookedWeightG: cookedWeightG
        )
        let per100 = RecipeMath.per100g(totals: totals, effectiveWeight: effective)
        let recoveredKcal = per100.kcal * effective / 100.0
        let recoveredP = per100.p * effective / 100.0
        let recoveredF = per100.f * effective / 100.0
        let recoveredC = per100.c * effective / 100.0
        XCTAssertEqual(recoveredKcal, totals.kcal, accuracy: 0.01,
                       "Totals are invariant under cooking — per100g × effectiveWeight / 100 == totals (kcal).",
                       file: file, line: line)
        XCTAssertEqual(recoveredP, totals.p, accuracy: 0.01,
                       "Totals are invariant under cooking, violated for protein.", file: file, line: line)
        XCTAssertEqual(recoveredF, totals.f, accuracy: 0.01,
                       "Totals are invariant under cooking, violated for fat.", file: file, line: line)
        XCTAssertEqual(recoveredC, totals.c, accuracy: 0.01,
                       "Totals are invariant under cooking, violated for carbs.", file: file, line: line)
    }
}
