@testable import Caloriest
import CaloriestShared
@preconcurrency import FirebaseFirestore
import XCTest

@MainActor
final class FoodCodableTests: FirestoreTestCase {

    func test_food_roundTrip_preservesAllFields_perSchema6() throws {
        let original = Food.makeMock(
            name: "Brown Rice",
            brand: "Organic Valley",
            barcode: "0123456789012",
            per100g: CachedMacros(kcal: 362, p: 7, f: 2, c: 76),
            defaultServingG: 80,
            source: .openFoodFacts,
            isFavorite: true
        )
        let decoded = try firestoreRoundTrip(original, documentPath: "users/uid/foods/food-1")
        XCTAssertEqual(decoded.name, "Brown Rice",
            "CLAUDE.md §6: name field must survive round-trip")
        XCTAssertEqual(decoded.brand, "Organic Valley",
            "CLAUDE.md §6: brand field must survive round-trip")
        XCTAssertEqual(decoded.barcode, "0123456789012",
            "CLAUDE.md §6: barcode field must survive round-trip")
        XCTAssertEqual(decoded.per100g.kcal, 362, accuracy: 0.001,
            "CLAUDE.md §6: per100g.kcal must survive round-trip")
        XCTAssertEqual(decoded.defaultServingG, 80,
            "CLAUDE.md §6: defaultServingG field must survive round-trip")
        XCTAssertEqual(decoded.source, .openFoodFacts,
            "CLAUDE.md §6: source field must survive round-trip")
        XCTAssertEqual(decoded.isFavorite, true,
            "CLAUDE.md §6: isFavorite field must survive round-trip when explicitly set")
    }

    func test_food_decode_isFavoriteAbsent_meansNilNotFalse_perSchema6() throws {
        let dictWithoutFavorite: [String: Any] = [
            "name": "Plain Yogurt",
            "per100g": ["kcal": 59.0, "p": 10.0, "f": 0.4, "c": 3.6],
            "source": "userCreated",
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dictWithoutFavorite, as: Food.self,
                                              documentPath: "users/uid/foods/food-2")
        XCTAssertNil(decoded.isFavorite,
            "CLAUDE.md §6: isFavorite is 'bool? — lazily added — absent ≡ false'. " +
            "Production Food.isFavorite is Bool? so absent key decodes as nil.")
    }

    func test_food_encode_isFavoriteFalse_documentsBehaviour() throws {
        let food = Food.makeMock(isFavorite: false)
        let dict = try Firestore.Encoder().encode(food)
        let isFavoriteValue = dict["isFavorite"]
        if let value = isFavoriteValue as? Bool {
            XCTAssertFalse(value,
                "When isFavorite=false is explicitly set, encoded value must be false if present")
        } else {
            XCTAssertNil(isFavoriteValue,
                "Firestore encoder omits false Bool? — callers treat absent key as false per §6")
        }
    }

    func test_food_source_rawValuesMatchSchema6() {
        XCTAssertEqual(FoodSource.userCreated.rawValue, "userCreated",
            "CLAUDE.md §6: source 'userCreated' raw value must be 'userCreated'")
        XCTAssertEqual(FoodSource.openFoodFacts.rawValue, "openFoodFacts",
            "CLAUDE.md §6: source 'openFoodFacts' raw value must be 'openFoodFacts'")
        XCTAssertEqual(FoodSource.system.rawValue, "system",
            "CLAUDE.md §6: source 'system' raw value must be 'system'")
    }

    func test_food_per100g_kcalProteinFatCarbs_roundTrip() throws {
        let macros = CachedMacros(kcal: 547.0, p: 25.0, f: 33.0, c: 38.0)
        let food = Food.makeMock(per100g: macros)
        let decoded = try firestoreRoundTrip(food, documentPath: "users/uid/foods/food-3")
        XCTAssertEqual(decoded.per100g.kcal, 547.0, accuracy: 0.001,
            "CLAUDE.md §6: per100g.kcal round-trip")
        XCTAssertEqual(decoded.per100g.p, 25.0, accuracy: 0.001,
            "CLAUDE.md §6: per100g.p round-trip")
        XCTAssertEqual(decoded.per100g.f, 33.0, accuracy: 0.001,
            "CLAUDE.md §6: per100g.f round-trip")
        XCTAssertEqual(decoded.per100g.c, 38.0, accuracy: 0.001,
            "CLAUDE.md §6: per100g.c round-trip")
    }

    func test_food_barcode_optional_canBeNil_forUserCreatedFoods() throws {
        let food = Food.makeMock(barcode: nil, source: .userCreated)
        let decoded = try firestoreRoundTrip(food, documentPath: "users/uid/foods/food-4")
        XCTAssertNil(decoded.barcode,
            "CLAUDE.md §6: barcode is 'string?' — nil must round-trip for userCreated foods")
        XCTAssertEqual(decoded.source, .userCreated,
            "CLAUDE.md §6: source must round-trip for userCreated food without barcode")
    }

    func test_food_allSourceCases_roundTrip_perSchema6() throws {
        for source in FoodSource.allCases {
            let food = Food.makeMock(source: source)
            let decoded = try firestoreRoundTrip(food,
                                                 documentPath: "users/uid/foods/\(source.rawValue)")
            XCTAssertEqual(decoded.source, source,
                "CLAUDE.md §6: FoodSource '\(source)' must round-trip correctly")
        }
    }
}
