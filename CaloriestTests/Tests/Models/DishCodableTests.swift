@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class DishCodableTests: FirestoreTestCase {

    func test_dish_roundTrip_preservesAllFields_perRecipesSpec3() throws {
        let original = Dish.makeMock(
            name: "Sheet-Pan Garlic Chicken",
            imageURL: "https://caloriest-api.comeodore.services/v1/image/sheet-pan-chicken",
            ingredients: [
                DishIngredient.makeMock(
                    ingredientId: "ingredients/ing-chicken",
                    name: "Chicken Thigh Raw",
                    grams: 800,
                    per100g: CachedMacros(kcal: 209, p: 17.2, f: 15.2, c: 0)
                ),
                DishIngredient.makeMock(
                    ingredientId: nil,
                    name: "Olive Oil",
                    grams: 30,
                    per100g: CachedMacros(kcal: 884, p: 0, f: 100, c: 0),
                    imageURL: "https://caloriest-api.comeodore.services/v1/image/olive-oil"
                )
            ],
            rawWeightG: 1400,
            cookedWeightG: 1100,
            totals: CachedMacros(kcal: 2266.4, p: 144.97, f: 152.17, c: 76.77),
            per100g: CachedMacros(kcal: 206.0363636, p: 13.1790909, f: 13.8336364, c: 6.9790909),
            isLiquid: false
        )
        let decoded = try firestoreRoundTrip(original, documentPath: "users/uid/dishes/dish-1")
        XCTAssertEqual(decoded.name, "Sheet-Pan Garlic Chicken",
                       "recipes.md §3: name must survive round-trip")
        XCTAssertEqual(decoded.imageURL, "https://caloriest-api.comeodore.services/v1/image/sheet-pan-chicken",
                       "Task spec (image wiring): Dish.imageURL must survive round-trip.")
        XCTAssertEqual(decoded.rawWeightG, 1400, accuracy: 0.001,
                       "recipes.md §3: rawWeightG (derived, stored for display) must survive round-trip")
        let cookedWeightG = try XCTUnwrap(decoded.cookedWeightG,
                                          "recipes.md §3: cookedWeightG set ≡ RESCALED — must survive round-trip")
        XCTAssertEqual(cookedWeightG, 1100, accuracy: 0.001,
                       "recipes.md §3: cookedWeightG == 1100 per the Sheet-Pan fixture")
        XCTAssertEqual(decoded.totals.kcal, 2266.4, accuracy: 0.001,
                       "recipes.md §3/§4: denormalised totals.kcal must survive round-trip")
        XCTAssertEqual(decoded.per100g.kcal, 206.0363636, accuracy: 0.001,
                       "recipes.md §3/§4: denormalised per100g.kcal must survive round-trip")
        XCTAssertEqual(decoded.isLiquid, false,
                       "recipes.md §3: dish-level isLiquid must survive round-trip")
        XCTAssertEqual(decoded.ingredients.count, 2,
                       "recipes.md §3: embedded ingredient snapshots array must survive round-trip")
    }

    func test_dish_roundTrip_preservesIngredientOrder_perRecipesSpec3OrderedArray() throws {
        let names = ["Espresso", "Cream 20%", "Vanilla Sugar"]
        let original = Dish.makeMock(
            name: "Раф",
            ingredients: names.enumerated().map { index, name in
                DishIngredient.makeMock(name: name, grams: Double(10 + index))
            },
            rawWeightG: 33,
            cookedWeightG: nil
        )
        let decoded = try firestoreRoundTrip(original, documentPath: "users/uid/dishes/dish-2")
        XCTAssertEqual(decoded.ingredients.map(\.name), names,
                       "recipes.md §3: 'ingredients: array<map> — 1…40 items, ORDERED' — the embedded snapshot " +
                           "array must preserve its order through encode/decode.")
    }

    func test_dish_decode_absentCookedWeightG_decodesNil_meansFixed_perSpec1_1() throws {
        let fixedDict: [String: Any] = [
            "name": "Раф",
            "ingredients": [
                [
                    "name": "Espresso",
                    "grams": 40.0,
                    "per100g": ["kcal": 5.0, "p": 0.1, "f": 0.0, "c": 0.8]
                ]
            ],
            "rawWeightG": 155.0,
            "totals": ["kcal": 269.0, "p": 2.84, "f": 20.0, "c": 18.99],
            "per100g": ["kcal": 173.5483871, "p": 1.8322581, "f": 12.9032258, "c": 12.2516129],
            "isLiquid": true,
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(fixedDict, as: Dish.self, documentPath: "users/uid/dishes/dish-3")
        XCTAssertNil(decoded.cookedWeightG,
                     "recipes.md §3: 'cookedWeightG: number? — nil ≡ FIXED recipe' — an absent key decodes nil, " +
                         "never a zero default.")
        XCTAssertTrue(RecipeMath.isFixed(cookedWeightG: decoded.cookedWeightG),
                      "recipes.md §1.1: the absent cooked weight derives FIXED mode (no stored mode flag).")
        XCTAssertEqual(decoded.isLiquid, true,
                       "recipes.md §3: dish-level isLiquid true must decode from the spec-shaped doc.")
    }

    func test_dishIngredient_decode_absentOptionals_decodeNil_perSpec3() throws {
        let dict: [String: Any] = [
            "name": "Minimal Dish",
            "ingredients": [
                [
                    "name": "Yellow Onion",
                    "grams": 350.0,
                    "per100g": ["kcal": 40.0, "p": 1.1, "f": 0.1, "c": 9.3]
                ]
            ],
            "rawWeightG": 350.0,
            "totals": ["kcal": 140.0, "p": 3.85, "f": 0.35, "c": 32.55],
            "per100g": ["kcal": 40.0, "p": 1.1, "f": 0.1, "c": 9.3],
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dict, as: Dish.self, documentPath: "users/uid/dishes/dish-4")
        let snapshot = try XCTUnwrap(decoded.ingredients.first,
                                     "recipes.md §3: the one embedded snapshot must decode")
        XCTAssertNil(snapshot.ingredientId,
                     "recipes.md §3: 'ingredientId: string? — nil if the history doc was deleted' — absent decodes nil")
        XCTAssertNil(snapshot.brand,
                     "recipes.md §3: brand is optional on a snapshot — absent decodes nil")
        XCTAssertNil(snapshot.isLiquid,
                     "recipes.md §3: snapshot isLiquid is optional — absent decodes nil (≡ solid, g)")
        XCTAssertNil(decoded.imageURL,
                     "Task spec (image wiring): dish imageURL is optional — absent decodes nil (fork.knife fallback)")
        XCTAssertNil(decoded.isLiquid,
                     "recipes.md §3: dish isLiquid is optional — absent decodes nil (≡ solid, g)")
    }

    func test_dish_decode_legacyDocWithEmojiKey_ignoresKey_imageURLIsNil_perEmojiRemovalSpec() throws {
        let legacyDict: [String: Any] = [
            "name": "Раф",
            "emoji": "☕",
            "ingredients": [
                [
                    "name": "Espresso",
                    "grams": 40.0,
                    "per100g": ["kcal": 5.0, "p": 0.1, "f": 0.0, "c": 0.8],
                    "emoji": "☕"
                ]
            ],
            "rawWeightG": 40.0,
            "totals": ["kcal": 2.0, "p": 0.04, "f": 0.0, "c": 0.32],
            "per100g": ["kcal": 5.0, "p": 0.1, "f": 0.0, "c": 0.8],
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(legacyDict, as: Dish.self, documentPath: "users/uid/dishes/dish-legacy-emoji")
        XCTAssertEqual(
            decoded.name, "Раф",
            "Emoji-removal spec: a legacy dish doc still carrying an 'emoji' key (dish-level and nested inside " +
                "an ingredient snapshot) must decode without throwing — Dish/DishIngredient no longer declare an " +
                "emoji property so the unrecognized key is simply ignored."
        )
        XCTAssertNil(
            decoded.imageURL,
            "Emoji-removal spec: the legacy doc carries no 'imageURL' key (only the old 'emoji' one) — " +
                "imageURL must decode nil, NOT be populated from the ignored emoji value."
        )
        let snapshot = try XCTUnwrap(decoded.ingredients.first)
        XCTAssertNil(
            snapshot.imageURL,
            "Emoji-removal spec: the nested ingredient snapshot's legacy 'emoji' key is ignored the same way — " +
                "snapshot.imageURL decodes nil, not the discarded emoji string."
        )
    }

    func test_dishIngredient_imageURL_roundTrips_perImageWiringSpec() throws {
        let original = Dish.makeMock(
            name: "Raf Coffee",
            ingredients: [
                DishIngredient.makeMock(
                    name: "Espresso",
                    imageURL: "https://caloriest-api.comeodore.services/v1/image/espresso"
                )
            ]
        )
        let decoded = try firestoreRoundTrip(original, documentPath: "users/uid/dishes/dish-image")
        let ingredient = try XCTUnwrap(decoded.ingredients.first,
                                       "Task spec: the embedded snapshot must decode")
        XCTAssertEqual(
            ingredient.imageURL,
            "https://caloriest-api.comeodore.services/v1/image/espresso",
            "Task spec (image wiring): DishIngredient.imageURL must survive the " +
                "embedded-snapshot round-trip inside a Dish document. " +
                "Catches: the field being dropped when nested inside the ingredients array."
        )
    }

    func test_dishIngredient_imageURLAbsent_decodesAsNil_perImageWiringSpec() throws {
        let dict: [String: Any] = [
            "name": "Minimal Dish",
            "ingredients": [
                [
                    "name": "Yellow Onion",
                    "grams": 350.0,
                    "per100g": ["kcal": 40.0, "p": 1.1, "f": 0.1, "c": 9.3]
                ]
            ],
            "rawWeightG": 350.0,
            "totals": ["kcal": 140.0, "p": 3.85, "f": 0.35, "c": 32.55],
            "per100g": ["kcal": 40.0, "p": 1.1, "f": 0.1, "c": 9.3],
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dict, as: Dish.self, documentPath: "users/uid/dishes/dish-no-image")
        let snapshot = try XCTUnwrap(decoded.ingredients.first)
        XCTAssertNil(
            snapshot.imageURL,
            "Task spec: an embedded ingredient snapshot without the imageURL key (pre-image-feature dish) must " +
                "decode nil, never crash or default to an empty string."
        )
    }

    func test_dish_encode_nilCookedWeight_omitsKey_perFirestoreOptionalConvention() throws {
        let fixed = Dish.makeMock(name: "Раф", cookedWeightG: nil)
        let dict = try Firestore.Encoder().encode(fixed)
        XCTAssertNil(dict["cookedWeightG"],
                     "recipes.md §3: a fixed recipe stores NO cookedWeightG key (nil ≡ fixed is the wire contract); " +
                         "encoding a sentinel like 0 would silently flip every fixed recipe to rescaled-by-zero.")
    }
}
