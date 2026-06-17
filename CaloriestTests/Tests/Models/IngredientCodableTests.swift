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
            emoji: "🍗",
            source: .tk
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
        XCTAssertEqual(decoded.emoji, "🍗",
                       "recipes.md §3: emoji (Gemini-supplied when applicable) must survive round-trip")
        XCTAssertEqual(decoded.source, .tk,
                       "Owner decision: FoodSource split — search/scan acquisitions carry source:.tk. " +
                           "Catches .tkProxy (deleted case) or .gemini being used for TK search results.")
    }

    func test_ingredient_decode_legacyTkProxy_roundTrip_decodesAsTk_perDefensiveShim() throws {
        let dict: [String: Any] = [
            "name": "Yellow Onion",
            "per100g": ["kcal": 40.0, "p": 1.1, "f": 0.1, "c": 9.3],
            "source": "tkProxy",
            "lastUsedAt": NSNull(),
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dict, as: Ingredient.self, documentPath: "users/uid/ingredients/ing-2")
        XCTAssertEqual(decoded.name, "Yellow Onion",
                       "recipes.md §3: the minimal spec-shaped history doc must decode")
        XCTAssertNil(decoded.brand,
                     "recipes.md §3: brand optional — absent decodes nil")
        XCTAssertNil(decoded.barcode,
                     "recipes.md §3: barcode optional (search hits carry none) — absent decodes nil")
        XCTAssertNil(decoded.isLiquid,
                     "recipes.md §3: isLiquid optional — absent decodes nil (≡ solid, g)")
        XCTAssertNil(decoded.emoji,
                     "recipes.md §3: emoji optional — absent decodes nil")
        XCTAssertEqual(decoded.source, .tk,
                       "Owner decision: legacy 'tkProxy' raw value decodes to .tk via the defensive shim. " +
                           "Catches old Ingredient documents written with source='tkProxy' failing to decode after the split.")
    }

    func test_ingredient_decode_geminiSource_roundTrips_perOwnerDecision() throws {
        let dict: [String: Any] = [
            "name": "Burger",
            "per100g": ["kcal": 225.0, "p": 9.7, "f": 14.4, "c": 13.7],
            "source": "gemini",
            "emoji": "🍔",
            "lastUsedAt": NSNull(),
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dict, as: Ingredient.self, documentPath: "users/uid/ingredients/ing-gemini")
        XCTAssertEqual(decoded.source, .gemini,
                       "Owner decision: ingredients acquired via the Gemini AI path carry source:.gemini. " +
                           "Catches .tk or .system being returned for the gemini raw value.")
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
