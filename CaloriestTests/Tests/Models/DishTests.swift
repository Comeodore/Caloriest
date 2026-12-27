import XCTest
@testable import Caloriest

@MainActor
final class DishTests: BaseTestCase {

    func test_summaryLine_withoutCookedWeight_showsTheWholeRecipe() {
        let dish = Dish.makeMock(
            name: "Раф",
            cookedWeightG: nil,
            totals: CachedMacros(kcal: 269, p: 2.84, f: 20, c: 18.99),
            per100g: CachedMacros(kcal: 999, p: 1, f: 1, c: 1)
        )
        XCTAssertEqual(
            dish.summaryLine, "Whole recipe · 269\(nbsp)kcal",
            "Раф fixture (Espresso 40g@5=2, Cream 100g@207=207, Vanilla sugar 15g@400=60): a FIXED recipe " +
                "(cookedWeightG nil) reads 'Whole recipe · totals.kcal kcal' using totals (269), never per100g " +
                "(999). Catches: totals/per100g swapped in the isFixed branch."
        )
    }

    func test_summaryLine_drinkWithCookedWeight_showsKcalPer100Ml() {
        let dish = Dish.makeMock(
            name: "Раф",
            cookedWeightG: 190,
            totals: CachedMacros(kcal: 269, p: 2.84, f: 20, c: 18.99),
            per100g: CachedMacros(kcal: 142.6, p: 1, f: 1, c: 1),
            isLiquid: true
        )
        XCTAssertEqual(
            dish.summaryLine, "143\(nbsp)kcal / 100\(nbsp)ml",
            "isLiquid true → unit 'ml', never 'g'. KcalFormat.plain(142.6) rounds half away from zero to 143 (0.6 " +
                "rounds up), not a truncating 142. Catches: unit hardcoded to 'g' regardless of isLiquid, and " +
                "truncation instead of rounding."
        )
    }
}
