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

    func test_defaultGrams_food_lastLoggedGramsPresent_prefersOverDefaultServingG() {
        let food = SelectedFood.makeMockOwnLibrary(defaultServingG: 330, lastLoggedGrams: 250)
        let item = CartItem.food(food)
        XCTAssertEqual(item.defaultGrams, 250,
                       "CartItem.defaultGrams: Int((lastLoggedGrams ?? defaultServingG ?? 100).rounded()). " +
                           "lastLoggedGrams=250 takes precedence over defaultServingG=330 → 250. " +
                           "Catches: defaultGrams ignoring lastLoggedGrams and using defaultServingG (330) instead.")
    }

    func test_defaultGrams_food_lastLoggedGramsZero_usesZero_notFallbackToDefaultServingG() {
        let food = SelectedFood.makeMockOwnLibrary(defaultServingG: 330, lastLoggedGrams: 0)
        let item = CartItem.food(food)
        XCTAssertEqual(item.defaultGrams, 0,
                       "CartItem.defaultGrams uses nil-coalescing only ('lastLoggedGrams ?? defaultServingG ?? 100'), " +
                           "with no positivity filter on lastLoggedGrams (unlike portionGrams). lastLoggedGrams=0 is a " +
                           "present, non-nil value, so it wins over defaultServingG=330 → 0. " +
                           "Catches: a stray '> 0' guard being copied from portionGrams onto the defaultGrams path, " +
                           "which would wrongly fall through to defaultServingG=330.")
    }

    func test_portionGrams_food_returnsDefaultServingG_regardlessOfLastLoggedGrams() {
        let food = SelectedFood.makeMockOwnLibrary(defaultServingG: 330, lastLoggedGrams: 250)
        let item = CartItem.food(food)
        XCTAssertEqual(item.portionGrams, 330,
                       "CartItem.portionGrams is the TRUE defaultServingG, independent of lastLoggedGrams — " +
                           "330, not 250. Catches: portionGrams accidentally reusing the lastLoggedGrams-aware " +
                           "defaultGrams logic instead of reading defaultServingG directly.")
    }

    func test_portionGrams_food_nilDefaultServingG_returnsNil() {
        let food = SelectedFood.makeMockOwnLibrary(defaultServingG: nil)
        let item = CartItem.food(food)
        XCTAssertNil(item.portionGrams,
                     "CartItem.portionGrams: nil defaultServingG → nil (no true serving to persist). " +
                         "Catches: portionGrams falling back to 100 like defaultGrams does.")
    }

    func test_portionGrams_food_zeroDefaultServingG_returnsNil() {
        let food = SelectedFood.makeMockOwnLibrary(defaultServingG: 0)
        let item = CartItem.food(food)
        XCTAssertNil(item.portionGrams,
                     "Portion feature spec: portionGrams is nil 'when the stored value is <= 0'. defaultServingG=0 " +
                         "is the exact boundary. Catches: a '>= 0' guard (off-by-one on the boundary sign) that " +
                         "would let 0 pass through as a legitimate serving size.")
    }

    func test_portionGrams_recipe_alwaysNil() {
        let dish = Dish.makeMock(id: "recipe-portion-test", rawWeightG: 300, cookedWeightG: nil)
        let item = CartItem.recipe(dish)
        XCTAssertNil(item.portionGrams,
                     "CartItem.portionGrams for a .recipe case is always nil — recipes have no persisted default " +
                         "serving. Catches: portionGrams deriving a value from rawWeightG or cookedWeightG for recipes.")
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

    func test_imageURL_recipe_passesThroughFromDish_perNewFieldsSpec() {
        let dish = Dish.makeMock(
            id: "dish-image-test", name: "Borscht",
            imageURL: "https://caloriest-api.comeodore.services/v1/recipe-image/N3xR7hQ_9mZpT2yLwKd5fA"
        )
        let item = CartItem.recipe(dish)
        XCTAssertEqual(
            item.imageURL,
            "https://caloriest-api.comeodore.services/v1/recipe-image/N3xR7hQ_9mZpT2yLwKd5fA",
            "Task spec: 'CartItem.imageURL returns dish.imageURL for the .recipe case' — Dish now carries a " +
                "recipe-photo imageURL, and CartItem must pass it through exactly like the .food case passes " +
                "through SelectedFood.imageURL. Catches: the computed property still hardcoding nil for .recipe " +
                "now that Dish.imageURL exists (this test supersedes the pre-feature 'always nil' contract)."
        )
    }

    func test_imageURL_recipe_nilWhenDishImageURLNil_perNewFieldsSpec() {
        let dish = Dish.makeMock(id: "dish-no-image-test", name: "Varenyky", imageURL: nil)
        let item = CartItem.recipe(dish)
        XCTAssertNil(
            item.imageURL,
            "A recipe with no persisted photo (dish.imageURL nil) must surface CartItem.imageURL as nil, not a " +
                "fabricated packshot or emoji fallback."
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

    func test_replacing_middleElement_replacesAtSameIndex_preservesOrder() {
        let itemA = CartItem.food(SelectedFood.makeMockOwnLibrary(foodId: "a", name: "Food A"))
        let itemB = CartItem.food(SelectedFood.makeMockRemote(slug: "b", barcode: nil, name: "Food B"))
        let itemC = CartItem.food(SelectedFood(
            name: "Food C",
            brand: nil,
            per100g: CachedMacros(kcal: 100, p: 5, f: 2, c: 10),
            defaultServingG: nil,
            servingName: nil,
            emoji: nil,
            imageURL: nil,
            isLiquid: false,
            source: .userCreated,
            provenance: .custom(localId: "c")
        ))
        let items = [itemA, itemB, itemC]
        let replacement = CartItem.food(SelectedFood.makeMockRemote(slug: "b", barcode: nil, name: "Food B Replaced"))

        let result = CartItem.replacing(items, id: "food.remote.b", with: replacement)

        XCTAssertEqual(result.count, 3,
                       "CartItem.replacing: replacing a middle element must not change the array length. " +
                           "Catches an accidental append/removal.")
        XCTAssertEqual(result[0].id, itemA.id,
                       "CartItem.replacing: the element before the replaced index stays untouched at index 0.")
        XCTAssertEqual(result[1].id, "food.remote.b",
                       "CartItem.replacing: the replaced element keeps the same id, at the SAME index it occupied. " +
                           "Catches a filter+append implementation that would move it to the end instead.")
        XCTAssertEqual(result[1].displayName, "Food B Replaced",
                       "CartItem.replacing: the array actually holds the replacement value at that index, not the " +
                           "original item with a matching id — catches the guard finding the index but discarding " +
                           "the replacement argument.")
        XCTAssertEqual(result[2].id, itemC.id,
                       "CartItem.replacing: the element after the replaced index stays untouched at index 2.")
    }

    func test_replacing_idMiss_returnsArrayUnchanged() {
        let itemA = CartItem.food(SelectedFood.makeMockOwnLibrary(foodId: "a", name: "Food A"))
        let itemB = CartItem.food(SelectedFood.makeMockRemote(slug: "b", barcode: nil, name: "Food B"))
        let items = [itemA, itemB]
        let replacement = CartItem.food(SelectedFood.makeMockRemote(slug: "zzz-not-present", barcode: nil, name: "Ghost"))

        let result = CartItem.replacing(items, id: "food.remote.zzz-not-present", with: replacement)

        XCTAssertEqual(result.map(\.id), items.map(\.id),
                       "CartItem.replacing: 'returns the array unchanged when no element matches' — an id with no " +
                           "match in items must leave the array's ids and order exactly as they were. " +
                           "Catches the replacement being appended instead of discarded.")
        XCTAssertEqual(result.map(\.displayName), ["Food A", "Food B"],
                       "CartItem.replacing: on an id miss, every original element's content survives untouched — " +
                           "catches any element being silently swapped despite the guard failing.")
    }

    func test_replacing_firstElement_replacesAtIndexZero() {
        let itemA = CartItem.food(SelectedFood.makeMockOwnLibrary(foodId: "a", name: "Food A"))
        let itemB = CartItem.food(SelectedFood.makeMockRemote(slug: "b", barcode: nil, name: "Food B"))
        let items = [itemA, itemB]
        let replacement = CartItem.food(SelectedFood.makeMockOwnLibrary(foodId: "a", name: "Food A Replaced"))

        let result = CartItem.replacing(items, id: "food.lib.a", with: replacement)

        XCTAssertEqual(result.count, 2,
                       "CartItem.replacing: replacing the first element must not change the array length.")
        XCTAssertEqual(result[0].displayName, "Food A Replaced",
                       "CartItem.replacing: a match at index 0 replaces index 0 — the boundary of the array. " +
                           "Catches an off-by-one that starts scanning from index 1.")
        XCTAssertEqual(result[1].id, itemB.id,
                       "CartItem.replacing: the remaining element after index 0 stays untouched.")
    }

    func test_replacing_lastElement_replacesAtLastIndex() {
        let itemA = CartItem.food(SelectedFood.makeMockOwnLibrary(foodId: "a", name: "Food A"))
        let itemB = CartItem.food(SelectedFood.makeMockRemote(slug: "b", barcode: nil, name: "Food B"))
        let items = [itemA, itemB]
        let replacement = CartItem.food(SelectedFood.makeMockRemote(slug: "b", barcode: nil, name: "Food B Replaced"))

        let result = CartItem.replacing(items, id: "food.remote.b", with: replacement)

        XCTAssertEqual(result.count, 2,
                       "CartItem.replacing: replacing the last element must not change the array length.")
        XCTAssertEqual(result[0].id, itemA.id,
                       "CartItem.replacing: the element before the last index stays untouched.")
        XCTAssertEqual(result[1].displayName, "Food B Replaced",
                       "CartItem.replacing: a match at the last index replaces the last index — the other boundary " +
                           "of the array. Catches an off-by-one that stops scanning before the final element.")
    }
}
