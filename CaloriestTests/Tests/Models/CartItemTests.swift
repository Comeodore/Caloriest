import XCTest
@testable import Caloriest

@MainActor
final class CartItemTests: BaseTestCase {

    func test_id_dish_prefixedDish() {
        let dish = Dish.makeMock(id: "dish-42", name: "Borscht")
        let item = CartItem.recipe(dish)
        XCTAssertEqual(item.id, "dish.dish-42",
                       "CartItem.id for recipe: 'dish.{id}'. " +
                           "Catches 'food.lib.', bare name, or nil-id fallback to name being used.")
    }

    func test_defaultGrams_keepsFractions() {
        XCTAssertEqual(CartItem.food(.makeMockOwnLibrary(defaultServingG: 87.6)).defaultGrams, 87.6)
        XCTAssertEqual(CartItem.recipe(.makeMock(id: "d1", rawWeightG: 300.6, cookedWeightG: nil)).defaultGrams, 300.6)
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

    func test_portionGrams_food_returnsDefaultServingG_regardlessOfLastLoggedGrams() {
        let food = SelectedFood.makeMockOwnLibrary(defaultServingG: 330, lastLoggedGrams: 250)
        let item = CartItem.food(food)
        XCTAssertEqual(item.portionGrams, 330,
                       "CartItem.portionGrams is the TRUE defaultServingG, independent of lastLoggedGrams — " +
                           "330, not 250. Catches: portionGrams accidentally reusing the lastLoggedGrams-aware " +
                           "defaultGrams logic instead of reading defaultServingG directly.")
    }

    func test_replacing_middleElement_replacesAtSameIndex_preservesOrder() {
        let itemA = CartItem.food(SelectedFood.makeMockOwnLibrary(foodId: "a", name: "Food A"))
        let itemB = CartItem.food(SelectedFood.makeMockRemote(slug: "b", barcode: nil, name: "Food B"))
        let itemC = CartItem.food(SelectedFood(
            name: "Food C",
            brand: nil,
            per100g: CachedMacros(kcal: 100, p: 5, f: 2, c: 10),
            defaultServingG: nil,
            imageURL: nil,
            isLiquid: false,
            source: .userCreated,
            provenance: .ownLibrary(foodId: "c")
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
}
