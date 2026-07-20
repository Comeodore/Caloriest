@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class IngredientCodableTests: FirestoreTestCase {

    func test_ingredient_roundTrip_preservesAllFields_perRecipesSpec3() throws {
        let original = Ingredient.makeMock(
            name: "Chicken Thigh Raw",
            brand: "MockFarm",
            barcode: "4820000000017",
            per100g: CachedMacros(kcal: 209, p: 17.2, f: 15.2, c: 0),
            isLiquid: false,
            imageURL: "https://caloriest-api.comeodore.services/v1/image/chicken-thigh-raw",
            source: .zakaz
        )
        let decoded = try firestoreRoundTrip(original, documentPath: "users/uid/ingredients/ing-1")
        XCTAssertEqual(decoded.name, "Chicken Thigh Raw",
                       "recipes.md §3: name must survive round-trip")
        XCTAssertEqual(decoded.brand, "MockFarm",
                       "recipes.md §3: brand must survive round-trip")
        XCTAssertEqual(decoded.barcode, "4820000000017",
                       "recipes.md §3: 'barcode: string? — scan dedupe key' must survive round-trip")
        XCTAssertEqual(decoded.per100g.kcal, 209, accuracy: 0.001,
                       "recipes.md §3: per100g.kcal must survive round-trip")
        XCTAssertEqual(decoded.per100g.p, 17.2, accuracy: 0.001,
                       "recipes.md §3: per100g.p must survive round-trip")
        XCTAssertEqual(decoded.isLiquid, false,
                       "recipes.md §3: isLiquid must survive round-trip")
        XCTAssertEqual(decoded.imageURL, "https://caloriest-api.comeodore.services/v1/image/chicken-thigh-raw",
                       "Task spec (image wiring): Ingredient.imageURL must survive round-trip.")
        XCTAssertEqual(decoded.source, .zakaz,
                       "CLAUDE.md §6: FoodSource is 'userCreated|zakaz|silpo|off|gemini' — " +
                           "the proxy-threaded source must round-trip exactly, never coerced to a different case.")
    }

    func test_ingredient_decode_unknownRawValueSource_throwsDecodingError_expectedFromSpec() {
        let dict: [String: Any] = [
            "name": "Legacy tk Ingredient",
            "per100g": ["kcal": 40.0, "p": 1.1, "f": 0.1, "c": 9.3],
            "source": "tk",
            "lastUsedAt": NSNull(),
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        XCTAssertThrowsError(
            try firestoreDecodeDict(dict, as: Ingredient.self, documentPath: "users/uid/ingredients/legacy-tk"),
            "docs/decisions/food-data-source.md rev 2.3: strict FoodSource decoding applies identically to " +
                "Ingredient.source — a stored legacy 'tk' raw value must throw a DecodingError, not silently " +
                "resolve to a removed catch-all or any live case."
        ) { error in
            guard case DecodingError.dataCorrupted = error else {
                XCTFail("Expected DecodingError.dataCorrupted for an unrecognised FoodSource raw value, got \(error)")
                return
            }
        }
    }

    func test_ingredient_decode_geminiSource_roundTrips_perOwnerDecision() throws {
        let dict: [String: Any] = [
            "name": "Burger",
            "per100g": ["kcal": 225.0, "p": 9.7, "f": 14.4, "c": 13.7],
            "source": "gemini",
            "lastUsedAt": NSNull(),
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dict, as: Ingredient.self, documentPath: "users/uid/ingredients/ing-gemini")
        XCTAssertEqual(decoded.source, .gemini,
                       "Owner decision: ingredients acquired via the Gemini AI path carry source:.gemini. " +
                           "Catches the raw value 'gemini' being mapped to any other live FoodSource case.")
    }

    func test_ingredient_imageURL_roundTrips_perImageWiringSpec() throws {
        let original = Ingredient.makeMock(
            name: "Chicken Thigh Raw",
            imageURL: "https://caloriest-api.comeodore.services/v1/image/chicken-thigh"
        )
        let decoded = try firestoreRoundTrip(original, documentPath: "users/uid/ingredients/ing-image")
        XCTAssertEqual(
            decoded.imageURL,
            "https://caloriest-api.comeodore.services/v1/image/chicken-thigh",
            "Task spec (image wiring): Ingredient.imageURL must survive Firestore round-trip. " +
                "Catches: the field being dropped by the encoder."
        )
    }

    func test_ingredient_imageURLAbsent_decodesAsNil_perImageWiringSpec() throws {
        let dict: [String: Any] = [
            "name": "Yellow Onion",
            "per100g": ["kcal": 40.0, "p": 1.1, "f": 0.1, "c": 9.3],
            "source": "zakaz",
            "lastUsedAt": NSNull(),
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dict, as: Ingredient.self, documentPath: "users/uid/ingredients/ing-no-image")
        XCTAssertNil(
            decoded.imageURL,
            "Task spec: a history doc without the imageURL key must decode nil, never crash or default to '' " +
                "(catches a non-optional field declaration)."
        )
    }

    func test_ingredient_identity_usesBarcodeWhenPresent_perSpec3Dedupe() {
        let ingredient = Ingredient.makeMock(name: "Milk", barcode: "4820000000099")
        XCTAssertEqual(ingredient.identity.barcode, "4820000000099",
                       "recipes.md §3: the history doc's identity carries its barcode so scan dedupe matches by EAN first")
        XCTAssertTrue(ingredient.identity.matches(
            IngredientIdentity(barcode: "4820000000099", name: "Totally Different", brand: nil)
        ),
        "recipes.md §3: barcode match wins regardless of the name on the other side")
    }
}
