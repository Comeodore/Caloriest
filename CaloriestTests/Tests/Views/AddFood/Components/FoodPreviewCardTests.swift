import XCTest
@testable import Caloriest

@MainActor
final class FoodPreviewCardTests: BaseTestCase {

    func test_shopProduct_withAllMacros_showsEachUnderItsOwnName() throws {
        let hit = MockFoodSearchClient.makeHit(
            kcal100: 38.0,
            protein100: 3.2,
            fat100: 1.0,
            carbs100: 4.7
        )
        let macros = try XCTUnwrap(
            FoodPreviewCard.hitMacros(hit),
            "hitMacros returns a non-nil CachedMacros when ALL THREE of protein100/fat100/carbs100 are non-nil."
        )
        XCTAssertEqual(macros.kcal, 38.0, accuracy: 0.001,
                       "CachedMacros.kcal must come from hit.kcal100 when present. Catches: kcal hardcoded to 0 or " +
                           "dropped even though kcal100 is present.")
        XCTAssertEqual(macros.p, 3.2, accuracy: 0.001,
                       "CachedMacros.p must equal hit.protein100. Catches: p/f/c fields swapped.")
        XCTAssertEqual(macros.f, 1.0, accuracy: 0.001,
                       "CachedMacros.f must equal hit.fat100. Catches: p/f/c fields swapped.")
        XCTAssertEqual(macros.c, 4.7, accuracy: 0.001,
                       "CachedMacros.c must equal hit.carbs100. Catches: p/f/c fields swapped.")
    }

    func test_shopProduct_withoutMacros_showsNoneInsteadOfZeros() {
        let hit = MockFoodSearchClient.makeHit(
            kcal100: 100,
            protein100: nil,
            fat100: nil,
            carbs100: nil
        )
        XCTAssertNil(
            FoodPreviewCard.hitMacros(hit),
            "A hit without macros must yield nil, so that the preview card hides the macros row instead of showing zeros."
        )
    }

    func test_loggedFood_keepsItsOwnNumbers_andTakesOnlyTheServingFromTheProduct() throws {
        let entry = DiaryEntry.makeMock(
            grams: 200,
            cachedMacros: CachedMacros(kcal: 300, p: 20, f: 10, c: 30),
            name: "Old Snack Name",
            brand: "OldBrand",
            isLiquid: true,
            imageURL: "https://cdn.example.com/old.jpg"
        )
        let food = Food.makeMock(
            name: "New Snack Name",
            brand: "NewBrand",
            per100g: CachedMacros(kcal: 400, p: 25, f: 15, c: 45),
            defaultServingG: 45,
            isLiquid: false,
            imageURL: "https://cdn.example.com/new.jpg"
        )
        let card = FoodPreviewCard(entry: entry, resolvedFood: food)
        let macros = try XCTUnwrap(
            card.macros,
            "cachedMacros freeze at write: the card derives per-100 from the entry even when the Food resolves."
        )
        XCTAssertEqual(macros.kcal, 150, accuracy: 0.001,
                       "Frozen-macros invariant: per-100 kcal must stay the entry-derived 150 (300 kcal / 200 g), " +
                           "never the live food.per100g (400). Catches: enrichment overriding frozen macros.")
        XCTAssertEqual(macros.p, 10, accuracy: 0.001,
                       "Frozen-macros invariant: p stays the entry-derived 10, not food.per100g.p (25).")
        XCTAssertEqual(macros.f, 5, accuracy: 0.001,
                       "Frozen-macros invariant: f stays the entry-derived 5, not food.per100g.f (15).")
        XCTAssertEqual(macros.c, 15, accuracy: 0.001,
                       "Frozen-macros invariant: c stays the entry-derived 15, not food.per100g.c (45).")
        let kcal = try XCTUnwrap(card.kcal, "kcal mirrors the entry-derived per-100 kcal.")
        XCTAssertEqual(kcal, 150, accuracy: 0.001,
                       "Frozen-macros invariant: kcal stays the entry-derived 150, not food.per100g.kcal (400).")
        let portionGrams = try XCTUnwrap(
            card.portionGrams,
            "The resolved Food contributes ONLY the portion: portionGrams == food.defaultServingG."
        )
        XCTAssertEqual(portionGrams, 45, accuracy: 0.001,
                       "portionGrams must come from food.defaultServingG (45), never nil or the entry's " +
                           "grams (200).")
    }
}
