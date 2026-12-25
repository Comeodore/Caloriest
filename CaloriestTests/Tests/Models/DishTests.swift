import XCTest
@testable import Caloriest

@MainActor
final class DishTests: BaseTestCase {

    func test_summaryLine_fixedRafFixture_wholePortionLine_usesTotalsNotPer100g() {
        let dish = Dish.makeMock(
            name: "Раф",
            cookedWeightG: nil,
            totals: CachedMacros(kcal: 269, p: 2.84, f: 20, c: 18.99),
            per100g: CachedMacros(kcal: 999, p: 1, f: 1, c: 1)
        )
        XCTAssertEqual(
            dish.summaryLine, "Whole recipe · 269\(nbsp)kcal",
            "recipes.md §4 Раф fixture (Espresso 40g@5=2, Cream 100g@207=207, Vanilla sugar 15g@400=60): a FIXED " +
                "recipe (cookedWeightG nil) reads 'Whole recipe · totals.kcal kcal' using totals (269), never " +
                "per100g (999). Catches: totals/per100g swapped in the isFixed branch."
        )
    }

    func test_summaryLine_rescaledSheetPanFixture_returns206KcalPer100Grams() {
        let dish = Dish.makeMock(
            name: "Sheet-Pan Garlic Chicken",
            cookedWeightG: 1100,
            totals: CachedMacros(kcal: 2266.4, p: 144.97, f: 152.17, c: 76.77),
            per100g: CachedMacros(kcal: 206.0363636, p: 13.1790909, f: 13.8336364, c: 6.9790909),
            isLiquid: false
        )
        XCTAssertEqual(
            dish.summaryLine, "206\(nbsp)kcal / 100\(nbsp)g",
            "recipes.md §4 Sheet-Pan fixture: cookedWeightG set (1100) ≡ RESCALED, so the line reads " +
                "'per100g.kcal kcal / 100 g'. KcalFormat.plain rounds 206.0363636 to 206 (already tested in " +
                "KcalFormatTests). isLiquid false → unit 'g'. Catches: reading totals.kcal (2266.4→2266) instead " +
                "of per100g.kcal when rescaled."
        )
    }

    func test_summaryLine_rescaled_liquidTrue_usesMlUnit_androundsHalfUp() {
        let dish = Dish.makeMock(
            name: "Раф",
            cookedWeightG: 190,
            totals: CachedMacros(kcal: 269, p: 2.84, f: 20, c: 18.99),
            per100g: CachedMacros(kcal: 142.6, p: 1, f: 1, c: 1),
            isLiquid: true
        )
        XCTAssertEqual(
            dish.summaryLine, "143\(nbsp)kcal / 100\(nbsp)ml",
            "CLAUDE.md wire invariant: isLiquid true → unit 'ml', never 'g'. KcalFormat.plain(142.6) rounds half " +
                "away from zero to 143 (0.6 rounds up), not a truncating 142. Catches: unit hardcoded to 'g' " +
                "regardless of isLiquid, and truncation instead of rounding."
        )
    }

    func test_summaryLine_rescaled_isLiquidNil_defaultsToGramsUnit() {
        let dish = Dish.makeMock(
            name: "Undeclared Liquid Dish",
            cookedWeightG: 190,
            totals: CachedMacros(kcal: 190.76, p: 5, f: 5, c: 5),
            per100g: CachedMacros(kcal: 100.4, p: 1, f: 1, c: 1),
            isLiquid: nil
        )
        XCTAssertEqual(
            dish.summaryLine, "100\(nbsp)kcal / 100\(nbsp)g",
            "CLAUDE.md wire invariant: Dish.isLiquid is optional — 'absent decodes nil (≡ solid, g)'. A nil " +
                "isLiquid must default to the 'g' unit exactly like an explicit false. KcalFormat.plain(100.4) " +
                "rounds down to 100. Catches: force-unwrapping isLiquid (would crash) or defaulting nil to true."
        )
    }

    func test_summaryLine_fixed_ignoresIsLiquid_noUnitSuffix() {
        let dish = Dish.makeMock(
            name: "Fixed Liquid Dish",
            cookedWeightG: nil,
            totals: CachedMacros(kcal: 150, p: 5, f: 5, c: 5),
            isLiquid: true
        )
        XCTAssertEqual(
            dish.summaryLine, "Whole recipe · 150\(nbsp)kcal",
            "recipes.md §4: a FIXED recipe's summary never carries a '/ 100 g|ml' suffix, regardless of " +
                "isLiquid. Catches: a mutant that always appends the unit suffix even when isFixed is true."
        )
    }
}
