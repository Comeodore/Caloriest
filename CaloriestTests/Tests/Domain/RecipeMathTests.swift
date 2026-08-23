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

    func test_totals_rafFixture_kcalIs269_perSpec4() {
        let totals = RecipeMath.totals(of: rafPortions)
        XCTAssertEqual(totals.kcal, 269, accuracy: 0.001,
                       "recipes.md §4 Раф fixture: 40 g espresso @5 (=2) + 100 g cream 20% @207 (=207) + " +
                           "15 g vanilla sugar @400 (=60) → totals.kcal = 269, hand-computed before running.")
    }

    func test_rawWeight_rafFixture_is155_perSpec4() {
        XCTAssertEqual(RecipeMath.rawWeight(of: rafPortions), 155, accuracy: 0.001,
                       "recipes.md §4 Раф fixture: rawWeightG = Σ grams = 40 + 100 + 15 = 155.")
    }

    func test_per100g_rafFixture_fixedMode_kcalIs173_548_perSpec4() {
        let totals = RecipeMath.totals(of: rafPortions)
        let raw = RecipeMath.rawWeight(of: rafPortions)
        let effective = RecipeMath.effectiveWeight(rawWeight: raw, cookedWeightG: nil)
        let per100 = RecipeMath.per100g(totals: totals, effectiveWeight: effective)
        XCTAssertEqual(per100.kcal, 173.5483871, accuracy: 0.001,
                       "recipes.md §4 Раф fixture: per100g.kcal = 269 × 100 / 155 = 173.548…, " +
                           "cookedWeightG nil → effectiveWeight = rawWeight 155.")
    }

    func test_totals_sheetPanFixture_kcalIs2266_4_perSpec4() {
        let totals = RecipeMath.totals(of: sheetPanPortions)
        XCTAssertEqual(totals.kcal, 2266.4, accuracy: 0.001,
                       "recipes.md §4 Sheet-Pan fixture: 1672 + 140 + 189.2 + 265.2 = 2266.4 kcal, hand-computed.")
    }

    func test_rawWeight_sheetPanFixture_is1400_perSpec4() {
        XCTAssertEqual(RecipeMath.rawWeight(of: sheetPanPortions), 1400, accuracy: 0.001,
                       "recipes.md §4 Sheet-Pan fixture: 800 + 350 + 220 + 30 = 1400 g raw.")
    }

    func test_per100g_sheetPanFixture_cooked1100_kcalIs206_perSpec4() {
        let totals = RecipeMath.totals(of: sheetPanPortions)
        let effective = RecipeMath.effectiveWeight(rawWeight: 1400, cookedWeightG: 1100)
        let per100 = RecipeMath.per100g(totals: totals, effectiveWeight: effective)
        XCTAssertEqual(per100.kcal, 206.0, accuracy: 0.05,
                       "recipes.md §4 Sheet-Pan fixture: per100g.kcal = 2266.4 × 100 / 1100 = 206.036… ≈ 206.0; " +
                           "cooked 1100 (Δ −300 g) wins over raw 1400 as the divisor.")
    }

    func test_densityInvariant_rafFixture_per100TimesEffectiveRecoversTotals_perSpec4() {
        assertDensityInvariant(portions: rafPortions, cookedWeightG: nil)
    }

    func test_densityInvariant_sheetPanFixture_per100TimesEffectiveRecoversTotals_perSpec4() {
        assertDensityInvariant(portions: sheetPanPortions, cookedWeightG: 1100)
    }

    func test_densityInvariant_handComputedThirdCase_cooked90_perSpec4() {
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

    func test_effectiveWeight_cookedNil_fallsBackToRawWeight_perSpec4() {
        XCTAssertEqual(RecipeMath.effectiveWeight(rawWeight: 155, cookedWeightG: nil), 155, accuracy: 0.001,
                       "recipes.md §4: effectiveWeight = cookedWeightG ?? Σ grams — nil cooked means the raw sum.")
    }

    func test_effectiveWeight_cookedSet_winsOverRaw_perSpec4() {
        XCTAssertEqual(RecipeMath.effectiveWeight(rawWeight: 1400, cookedWeightG: 1100), 1100, accuracy: 0.001,
                       "recipes.md §4: a user-weighed cooked weight replaces the raw sum as the density divisor.")
    }

    func test_per100g_zeroEffectiveWeight_returnsZero_notInfinity_perSpec4Guard() {
        let per100 = RecipeMath.per100g(
            totals: CachedMacros(kcal: 269, p: 3, f: 20, c: 19),
            effectiveWeight: 0
        )
        XCTAssertEqual(per100, CachedMacros.zero,
                       "recipes.md §4: 'per100g = totals × 100 / effectiveWeight (guard effectiveWeight > 0)' — " +
                           "a zero divisor must return .zero, never NaN/inf.")
    }

    func test_isFixed_cookedNil_true_cookedSet_false_perSpec1_1() {
        XCTAssertTrue(RecipeMath.isFixed(cookedWeightG: nil),
                      "recipes.md §1.1: no cooked weight entered ≡ FIXED recipe; mode is derived, no stored flag.")
        XCTAssertFalse(RecipeMath.isFixed(cookedWeightG: 1100),
                       "recipes.md §1.1: cooked weight entered ≡ RESCALED recipe.")
    }

    func test_cookedWarn_at25PercentBoundary_exactlyAtFloorIsPlausible_perSpec4() {
        XCTAssertFalse(RecipeMath.cookedWarn(cooked: 350, raw: 1400),
                       "recipes.md §4: warn OUTSIDE 25%…300% of raw — exactly 25% (350 of 1400) is inside the band.")
        XCTAssertTrue(RecipeMath.cookedWarn(cooked: 349, raw: 1400),
                      "recipes.md §4: 349 < 1400 × 0.25 = 350 → outside the band → warn (catches kg-vs-g mistakes).")
    }

    func test_cookedWarn_at300PercentBoundary_exactlyAtCeilingIsPlausible_perSpec4() {
        XCTAssertFalse(RecipeMath.cookedWarn(cooked: 4200, raw: 1400),
                       "recipes.md §4: exactly 300% (4200 of 1400) is inside the band — copy must not presume loss; pasta gains.")
        XCTAssertTrue(RecipeMath.cookedWarn(cooked: 4201, raw: 1400),
                      "recipes.md §4: 4201 > 1400 × 3 = 4200 → outside the band → warn.")
    }

    func test_boundsConstants_matchSpec4Validation() {
        XCTAssertEqual(RecipeMath.gramsRange, 1...5000,
                       "recipes.md §4: ingredient grams 1…5000.")
        XCTAssertEqual(RecipeMath.cookedWeightRange, 1...20_000,
                       "recipes.md §4: cookedWeightG 1…20000.")
        XCTAssertEqual(RecipeMath.ingredientCountRange, 1...40,
                       "recipes.md §4: ingredients 1…40.")
        XCTAssertEqual(RecipeMath.nameLengthRange, 1...60,
                       "recipes.md §4: name 1…60 chars.")
    }

    func test_kcal_chickenThigh800gAt209_returns1672_perSheetPanFixture() {
        let kcal = RecipeMath.kcal(grams: 800, per100g: CachedMacros(kcal: 209, p: 17.2, f: 15.2, c: 0))
        XCTAssertEqual(kcal, 1672, accuracy: 0.001,
                       "recipes.md §4 Sheet-Pan fixture: kcal = grams / 100 × per100g.kcal = 800 / 100 × 209 = " +
                           "8 × 209 = 1672, hand-computed before running. Catches: a swapped divisor (÷1000 → 167.2) " +
                           "or swapped operands (per100g.kcal / 100 × grams still 1672, but grams / per100g.kcal alone would not).")
    }

    func test_kcal_250gAt82_returns205_perSpec4Formula() {
        let kcal = RecipeMath.kcal(grams: 250, per100g: CachedMacros(kcal: 82, p: 5, f: 2, c: 10))
        XCTAssertEqual(kcal, 205, accuracy: 0.001,
                       "Spec formula 'kcal = grams / 100 × per100g.kcal': 250 / 100 × 82 = 2.5 × 82 = 205, " +
                           "hand-computed. Catches: rounding the intermediate grams/100 to an Int (250/100 → 2 → 164).")
    }

    func test_kcal_zeroGrams_returnsZero_neverFabricatesFromPer100g_perHonestNumbersRule() {
        let kcal = RecipeMath.kcal(grams: 0, per100g: CachedMacros(kcal: 500, p: 10, f: 10, c: 10))
        XCTAssertEqual(kcal, 0, accuracy: 0.001,
                       "CLAUDE.md standing rule 4 (honest numbers): 0 g of any ingredient contributes 0 kcal " +
                           "regardless of a large, non-zero per100g.kcal (500). Catches: a mutant that returns " +
                           "per100g.kcal directly when grams is 0, or a guard that substitutes a default row size.")
    }

    func test_kcal_fractionalGrams12_5At40_returns5_perSpec4Formula() {
        let kcal = RecipeMath.kcal(grams: 12.5, per100g: CachedMacros(kcal: 40, p: 2, f: 1, c: 5))
        XCTAssertEqual(kcal, 5, accuracy: 0.001,
                       "Hand-computed: 12.5 / 100 × 40 = 0.125 × 40 = 5. Catches: truncating fractional grams to " +
                           "an Int before dividing (12 / 100 × 40 = 4.8, still wrong but a different failure mode) " +
                           "or truncating the 0.125 intermediate to 0.")
    }

    func test_kcal_gramsRangeLowerBound1_returns2_09_perSpec4Bounds() {
        let kcal = RecipeMath.kcal(grams: RecipeMath.gramsRange.lowerBound, per100g: CachedMacros(kcal: 209, p: 17.2, f: 15.2, c: 0))
        XCTAssertEqual(kcal, 2.09, accuracy: 0.001,
                       "recipes.md §4: gramsRange lower bound is 1 g. Hand-computed: 1 / 100 × 209 = 2.09. " +
                           "Catches: an off-by-one boundary shift that would instead compute for 0 g or 2 g.")
    }

    func test_kcal_gramsRangeUpperBound5000_returns10450_perSpec4Bounds() {
        let kcal = RecipeMath.kcal(grams: RecipeMath.gramsRange.upperBound, per100g: CachedMacros(kcal: 209, p: 17.2, f: 15.2, c: 0))
        XCTAssertEqual(kcal, 10_450, accuracy: 0.001,
                       "recipes.md §4: gramsRange upper bound is 5000 g. Hand-computed: 5000 / 100 × 209 = 50 × 209 = " +
                           "10450. Catches: an off-by-one boundary shift, or an overflow/precision loss at the top " +
                           "of the range.")
    }

    func test_kcal_sumOverRafPortions_equalsTotalsKcal_perSpec4ConsistencyInvariant() {
        let perPortionSum = rafPortions.reduce(0.0) { $0 + RecipeMath.kcal(grams: $1.grams, per100g: $1.per100g) }
        let totalsKcal = RecipeMath.totals(of: rafPortions).kcal
        XCTAssertEqual(perPortionSum, 269, accuracy: 0.001,
                       "recipes.md §4 Раф fixture: kcal(40,5)=2 + kcal(100,207)=207 + kcal(15,400)=60 = 269, " +
                           "hand-computed per-ingredient before running.")
        XCTAssertEqual(perPortionSum, totalsKcal, accuracy: 0.001,
                       "Consistency invariant: Σ RecipeMath.kcal(grams:per100g:) over a portion list must equal " +
                           "RecipeMath.totals(of:).kcal — the single-portion helper and the reduce-based totals " +
                           "aggregator must agree on the same density math. Catches: kcal(grams:per100g:) and " +
                           "totals(of:) diverging (e.g. one uses a different scale factor).")
    }

    private func assertDensityInvariant(
        portions: [RecipeIngredientPortion],
        cookedWeightG: Double?,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let totals = RecipeMath.totals(of: portions)
        let effective = RecipeMath.effectiveWeight(
            rawWeight: RecipeMath.rawWeight(of: portions),
            cookedWeightG: cookedWeightG
        )
        let per100 = RecipeMath.per100g(totals: totals, effectiveWeight: effective)
        let recoveredKcal = per100.kcal * effective / 100.0
        let recoveredP = per100.p * effective / 100.0
        let recoveredF = per100.f * effective / 100.0
        let recoveredC = per100.c * effective / 100.0
        XCTAssertEqual(recoveredKcal, totals.kcal, accuracy: 0.01,
                       "recipes.md §4 invariant: totals are invariant under cooking — per100g × effectiveWeight / 100 == totals (kcal).",
                       file: file, line: line)
        XCTAssertEqual(recoveredP, totals.p, accuracy: 0.01,
                       "recipes.md §4 invariant violated for protein.", file: file, line: line)
        XCTAssertEqual(recoveredF, totals.f, accuracy: 0.01,
                       "recipes.md §4 invariant violated for fat.", file: file, line: line)
        XCTAssertEqual(recoveredC, totals.c, accuracy: 0.01,
                       "recipes.md §4 invariant violated for carbs.", file: file, line: line)
    }
}
