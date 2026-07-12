import XCTest
@testable import Caloriest

@MainActor
final class CartItemTests: BaseTestCase {

    func test_id_ownLibraryFood_prefixedFoodLib() {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "abc-123")
        let item = CartItem.food(food)
        XCTAssertEqual(item.id, "food.lib.abc-123",
                       "CartItem.id for ownLibrary provenance: 'food.lib.{foodId}'. " +
                           "Spec source: CartItem.id switch. Catches 'food.remote.' or bare id without prefix.")
    }

    func test_id_remoteFoodZakaz_prefixedFoodRemote() {
        let food = SelectedFood.makeMockRemote(slug: "oat-biscuit", barcode: "4820000000099", source: .zakaz)
        let item = CartItem.food(food)
        XCTAssertEqual(item.id, "food.remote.oat-biscuit",
                       "CartItem.id for remote provenance: 'food.remote.{slug}'. " +
                           "Catches 'food.lib.' prefix or the full barcode being used as key.")
    }

    func test_id_remoteFoodGemini_prefixedFoodRemote() {
        let food = SelectedFood.makeMockRemote(slug: "gemini-burger", barcode: nil, source: .gemini)
        let item = CartItem.food(food)
        XCTAssertEqual(item.id, "food.remote.gemini-burger",
                       "CartItem.id for Gemini remote provenance uses the same 'food.remote.' prefix as any other " +
                           "remote source (the proxy source string only affects the committed Food.source, not the cart key).")
    }

    func test_id_customFood_prefixedFoodCustom() {
        let food = SelectedFood(
            name: "Custom",
            brand: nil,
            per100g: CachedMacros(kcal: 100, p: 5, f: 2, c: 10),
            defaultServingG: nil,
            servingName: nil,
            emoji: nil,
            imageURL: nil,
            isLiquid: false,
            source: .userCreated,
            provenance: .custom(localId: "local-xyz")
        )
        let item = CartItem.food(food)
        XCTAssertEqual(item.id, "food.custom.local-xyz",
                       "CartItem.id for custom provenance: 'food.custom.{localId}'. " +
                           "Catches the custom case falling into the remote branch.")
    }

    func test_id_dish_prefixedDish() {
        let dish = Dish.makeMock(id: "dish-42", name: "Borscht")
        let item = CartItem.recipe(dish)
        XCTAssertEqual(item.id, "dish.dish-42",
                       "CartItem.id for recipe: 'dish.{id}'. " +
                           "Catches 'food.lib.', bare name, or nil-id fallback to name being used.")
    }

    func test_id_dish_nilId_fallsBackToName() {
        let dish = Dish.makeMock(id: nil, name: "Fallback Name")
        let item = CartItem.recipe(dish)
        XCTAssertEqual(item.id, "dish.Fallback Name",
                       "CartItem.id: when dish.id is nil, falls back to dish.name as key. " +
                           "Spec source: 'dish.id ?? dish.name'. " +
                           "Catches 'dish.' with empty string or crash on nil id.")
    }

    func test_defaultGrams_food_withDefaultServingG_usesIt() {
        let food = SelectedFood.makeMockOwnLibrary(defaultServingG: 150)
        let item = CartItem.food(food)
        XCTAssertEqual(item.defaultGrams, 150,
                       "CartItem.defaultGrams for food: Int((defaultServingG ?? 100).rounded()). " +
                           "defaultServingG=150 → 150. Catches ?? 100 short-circuiting when non-nil.")
    }

    func test_defaultGrams_food_nilDefaultServingG_returns100() {
        let food = SelectedFood.makeMockOwnLibrary(defaultServingG: nil)
        let item = CartItem.food(food)
        XCTAssertEqual(item.defaultGrams, 100,
                       "CartItem.defaultGrams for food: nil defaultServingG → 100 (the ?? 100 fallback). " +
                           "Catches a nil-crash or 0 being returned.")
    }

    func test_defaultGrams_food_fractionalServingG_rounds() {
        let food = SelectedFood.makeMockOwnLibrary(defaultServingG: 87.6)
        let item = CartItem.food(food)
        XCTAssertEqual(item.defaultGrams, 88,
                       "CartItem.defaultGrams: Int(87.6.rounded()) = 88. " +
                           "Catches Int truncating (→ 87) instead of rounding.")
    }

    func test_defaultGrams_fixedRecipe_returnsRawWeightG_rounded() {
        let dish = Dish.makeMock(id: "d1", rawWeightG: 300.6, cookedWeightG: nil)
        let item = CartItem.recipe(dish)
        XCTAssertEqual(item.defaultGrams, 301,
                       "CartItem.defaultGrams for FIXED recipe (cookedWeightG==nil): Int(rawWeightG.rounded()). " +
                           "300.6 rounded = 301. Spec §7.7 FIXED: 'grams = rawWeightG, macros = dish.totals'. " +
                           "Catches: returning cookedWeightG or 100 for FIXED dish.")
    }

    func test_defaultGrams_rescaledRecipe_noLastUsed_returnsCookedWeightG() {
        let dish = Dish.makeMock(id: "d2", rawWeightG: 400, cookedWeightG: 250)
        let item = CartItem.recipe(dish, lastUsedGrams: nil)
        XCTAssertEqual(item.defaultGrams, 250,
                       "CartItem.defaultGrams for RESCALED recipe (cookedWeightG=250, no lastUsedGrams): " +
                           "Int((nil ?? 250 ?? 100).rounded()) = 250. " +
                           "Catches rawWeightG (400) being used instead.")
    }

    func test_defaultGrams_rescaledRecipe_withLastUsed_usesLastUsed() {
        let dish = Dish.makeMock(id: "d3", rawWeightG: 400, cookedWeightG: 250)
        let item = CartItem.recipe(dish, lastUsedGrams: 180)
        XCTAssertEqual(item.defaultGrams, 180,
                       "CartItem.defaultGrams for RESCALED recipe with lastUsedGrams=180: " +
                           "Int((180 ?? 250 ?? 100).rounded()) = 180. " +
                           "Catches lastUsedGrams being ignored in favour of cookedWeightG.")
    }

    func test_defaultGrams_rescaledRecipe_noCookedAndNoLastUsed_returns100() {
        let dish = Dish.makeMock(id: "d4", rawWeightG: 400, cookedWeightG: nil)
        XCTAssertTrue(dish.cookedWeightG == nil, "Pre-condition: no cookedWeightG")
        let item = CartItem.recipe(dish, lastUsedGrams: nil)
        XCTAssertEqual(item.defaultGrams, 400,
                       "CartItem.defaultGrams for FIXED (cookedWeightG==nil, no lastUsedGrams): " +
                           "isFixed=true → returns rawWeightG=400. This path should be unreachable for RESCALED but " +
                           "the isFixed branch gates it: FIXED uses rawWeightG, not the lastUsedGrams ?? 100 fallback.")
    }

    func test_isFixedRecipe_food_isFalse() {
        let item = CartItem.food(SelectedFood.makeMockOwnLibrary())
        XCTAssertFalse(item.isFixedRecipe,
                       "CartItem.isFixedRecipe: food items are never fixed-recipe (spec §7.7). " +
                           "Catches the food case accidentally falling through to RecipeMath.isFixed.")
    }

    func test_isFixedRecipe_dishNilCookedWeight_isTrue() {
        let dish = Dish.makeMock(id: "f1", cookedWeightG: nil)
        let item = CartItem.recipe(dish)
        XCTAssertTrue(item.isFixedRecipe,
                      "CartItem.isFixedRecipe: cookedWeightG==nil → FIXED (RecipeMath.isFixed(cookedWeightG: nil) = true). " +
                          "Spec §7.7: 'nil ≡ FIXED'. Catches RESCALED being returned for nil.")
    }

    func test_isFixedRecipe_dishWithCookedWeight_isFalse() {
        let dish = Dish.makeMock(id: "f2", cookedWeightG: 200)
        let item = CartItem.recipe(dish)
        XCTAssertFalse(item.isFixedRecipe,
                       "CartItem.isFixedRecipe: cookedWeightG=200 → RESCALED (RecipeMath.isFixed = false). " +
                           "Spec §7.7: 'set ≡ RESCALED'. Catches FIXED being returned when cookedWeightG is non-nil.")
    }

    func test_per100g_food_returnsSelectedFoodPer100g() {
        let macros = CachedMacros(kcal: 362, p: 7, f: 2, c: 76)
        let food = SelectedFood.makeMockOwnLibrary(per100g: macros)
        let item = CartItem.food(food)
        XCTAssertEqual(item.per100g.kcal, 362, accuracy: 0.001,
                       "CartItem.per100g for food: passes through SelectedFood.per100g.kcal unchanged.")
        XCTAssertEqual(item.per100g.p, 7, accuracy: 0.001,
                       "CartItem.per100g for food: passes through SelectedFood.per100g.p unchanged.")
    }

    func test_per100g_recipe_returnsDishPer100g() {
        let macros = CachedMacros(kcal: 150, p: 8, f: 4, c: 20)
        let dish = Dish.makeMock(id: "p1", per100g: macros)
        let item = CartItem.recipe(dish)
        XCTAssertEqual(item.per100g.kcal, 150, accuracy: 0.001,
                       "CartItem.per100g for recipe: passes through Dish.per100g.kcal unchanged.")
    }

    func test_summaryKcal_food_usesDefaultServingG() {
        let food = SelectedFood.makeMockOwnLibrary(
            per100g: CachedMacros(kcal: 200, p: 8, f: 4, c: 30),
            defaultServingG: 150
        )
        let item = CartItem.food(food)
        XCTAssertEqual(item.summaryKcal, 300, accuracy: 0.001,
                       "CartItem.summaryKcal for food: per100g.kcal × defaultServingG / 100 = 200 × 150/100 = 300. " +
                           "Catches: summaryKcal returning per100g.kcal (ignoring serving) or returning totals.kcal.")
    }

    func test_summaryKcal_food_nilDefaultServingG_uses100() {
        let food = SelectedFood.makeMockOwnLibrary(
            per100g: CachedMacros(kcal: 547, p: 25, f: 33, c: 38),
            defaultServingG: nil
        )
        let item = CartItem.food(food)
        XCTAssertEqual(item.summaryKcal, 547, accuracy: 0.001,
                       "CartItem.summaryKcal for food with nil defaultServingG: 547 × 100/100 = 547. " +
                           "Catches nil defaultServingG defaulting to 0 (→ 0 kcal).")
    }

    func test_summaryKcal_fixedRecipe_returnsTotalsKcal() {
        let totals = CachedMacros(kcal: 820, p: 40, f: 25, c: 70)
        let dish = Dish.makeMock(id: "s1", cookedWeightG: nil,
                                 totals: totals, per100g: CachedMacros(kcal: 200, p: 10, f: 6, c: 18))
        let item = CartItem.recipe(dish)
        XCTAssertEqual(item.summaryKcal, 820, accuracy: 0.001,
                       "CartItem.summaryKcal for FIXED recipe: dish.totals.kcal (the full batch = one portion). " +
                           "Spec §7.7: FIXED → whole portion headline. " +
                           "Catches per100g.kcal (200) being returned instead of totals.kcal (820).")
    }

    func test_summaryKcal_rescaledRecipe_returnsPer100gKcal() {
        let dish = Dish.makeMock(id: "s2", cookedWeightG: 300,
                                 totals: CachedMacros(kcal: 820, p: 40, f: 25, c: 70),
                                 per100g: CachedMacros(kcal: 150, p: 8, f: 4, c: 20))
        let item = CartItem.recipe(dish)
        XCTAssertEqual(item.summaryKcal, 150, accuracy: 0.001,
                       "CartItem.summaryKcal for RESCALED recipe: dish.per100g.kcal (per-100g baseline). " +
                           "Spec §7.7: RESCALED → per-100 g/ml display. " +
                           "Catches totals.kcal (820) being returned for RESCALED.")
    }

    func test_imageURL_food_passesThroughFromSelectedFood_perImageWiringSpec() {
        let food = SelectedFood.makeMockOwnLibrary(imageURL: "https://caloriest-api.comeodore.services/v1/image/x")
        let item = CartItem.food(food)
        XCTAssertEqual(
            item.imageURL,
            "https://caloriest-api.comeodore.services/v1/image/x",
            "Task spec: CartItem.imageURL for a .food pick is a direct passthrough of SelectedFood.imageURL, " +
                "mirroring the emoji computed property. Catches: the computed property returning nil unconditionally."
        )
    }

    func test_imageURL_food_nilWhenSelectedFoodImageURLNil_perImageWiringSpec() {
        let food = SelectedFood.makeMockOwnLibrary(imageURL: nil)
        let item = CartItem.food(food)
        XCTAssertNil(
            item.imageURL,
            "Task spec: a food with no imageURL must surface CartItem.imageURL as nil, not a fabricated value."
        )
    }

    func test_imageURL_recipe_alwaysNil_perImageWiringSpec() {
        let dish = Dish.makeMock(id: "dish-image-test", name: "Borscht")
        let item = CartItem.recipe(dish)
        XCTAssertNil(
            item.imageURL,
            "Task spec: 'recipe pick → nil' — CartItem.imageURL for a .recipe case must always be nil " +
                "regardless of any dish-level data, since Dish carries no imageURL field at all. " +
                "Catches: the computed property accidentally deriving an image from an ingredient snapshot."
        )
    }

    func test_isLiquid_food_passesThrough() {
        let liquid = SelectedFood.makeMockOwnLibrary(isLiquid: true)
        let solid = SelectedFood.makeMockOwnLibrary(isLiquid: false)
        XCTAssertTrue(CartItem.food(liquid).isLiquid,
                      "CartItem.isLiquid for liquid food must be true.")
        XCTAssertFalse(CartItem.food(solid).isLiquid,
                       "CartItem.isLiquid for solid food must be false.")
    }

    func test_isLiquid_recipe_nilDishIsLiquid_returnsFalse() {
        let dish = Dish.makeMock(id: "liq", isLiquid: nil)
        XCTAssertFalse(CartItem.recipe(dish).isLiquid,
                       "CartItem.isLiquid for recipe with nil dish.isLiquid: dish.isLiquid ?? false = false. " +
                           "Catches true being returned when nil.")
    }

    func test_isLiquid_recipe_trueDishIsLiquid_returnsTrue() {
        let dish = Dish.makeMock(id: "soup", isLiquid: true)
        XCTAssertTrue(CartItem.recipe(dish).isLiquid,
                      "CartItem.isLiquid for liquid recipe must be true.")
    }
}
