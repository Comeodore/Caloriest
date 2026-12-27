import XCTest
@testable import Caloriest

@MainActor
final class RecipeNutritionRowTests: BaseTestCase {

    func test_cookedRecipe_showsTheWholeRecipeAnd100Grams() {
        let group = Locale.current.groupingSeparator ?? ""
        let dish = Dish.makeMock(
            rawWeightG: 1400,
            cookedWeightG: 1100,
            totals: CachedMacros(kcal: 2266.4, p: 144.97, f: 152.17, c: 76.77),
            per100g: CachedMacros(kcal: 206.04, p: 13.18, f: 13.83, c: 6.98)
        )
        XCTAssertEqual(dish.nutritionRows, [
            .init(kind: .calories, whole: "2\(group)266\(nbsp)kcal", per100: "206\(nbsp)kcal"),
            .init(kind: .protein, whole: "145\(nbsp)g", per100: "\(DecimalText.shown("13.2"))\(nbsp)g"),
            .init(kind: .fat, whole: "152\(nbsp)g", per100: "\(DecimalText.shown("13.8"))\(nbsp)g"),
            .init(kind: .carbs, whole: "77\(nbsp)g", per100: "7\(nbsp)g"),
            .init(kind: .weight(cooked: true), whole: "1\(group)100\(nbsp)g", per100: nil)
        ])
    }

    func test_recipeWithoutCookedWeight_hasNo100Grams() {
        let dish = Dish.makeMock(
            rawWeightG: 155,
            cookedWeightG: nil,
            totals: CachedMacros(kcal: 269, p: 2.84, f: 20, c: 18.99),
            isLiquid: true
        )
        XCTAssertTrue(dish.nutritionRows.allSatisfy { $0.per100 == nil })
        XCTAssertEqual(dish.nutritionRows.first?.whole, "269\(nbsp)kcal")
        XCTAssertEqual(
            dish.nutritionRows.last,
            .init(kind: .weight(cooked: false), whole: "155\(nbsp)ml", per100: nil)
        )
    }
}
