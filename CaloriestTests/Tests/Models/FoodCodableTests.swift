import CaloriestShared
@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class FoodCodableTests: FirestoreTestCase {

    func test_food_roundTrip_preservesAllFields_perSchema6() throws {
        let original = Food.makeMock(
            name: "Brown Rice",
            brand: "Organic Valley",
            barcode: "0123456789012",
            per100g: CachedMacros(kcal: 362, p: 7, f: 2, c: 76),
            defaultServingG: 80,
            source: .zakaz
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
        XCTAssertEqual(decoded.source, .zakaz,
                       "CLAUDE.md §6: source field must survive round-trip")
    }

    func test_food_source_rawValuesMatchSchema6() {
        XCTAssertEqual(FoodSource.userCreated.rawValue, "userCreated",
                       "CLAUDE.md §6: source 'userCreated' raw value must be 'userCreated'")
        XCTAssertEqual(FoodSource.zakaz.rawValue, "zakaz",
                       "CLAUDE.md §6: FoodSource is 'userCreated|zakaz|silpo|gemini|system' — adds 'zakaz' as a distinct proxy source.")
        XCTAssertEqual(FoodSource.silpo.rawValue, "silpo",
                       "CLAUDE.md §6: FoodSource is 'userCreated|zakaz|silpo|gemini|system' — adds 'silpo' as a distinct proxy source.")
        XCTAssertEqual(FoodSource.gemini.rawValue, "gemini",
                       "Owner decision: 'gemini' is the wire-format value for AI-resolved foods.")
        XCTAssertEqual(FoodSource.system.rawValue, "system",
                       "CLAUDE.md §6: source 'system' raw value must be 'system'")
    }

    func test_food_source_legacyTkProxy_decodesAs_system_perUpdatedSpec() throws {
        let dictWithLegacySource: [String: Any] = [
            "name": "Legacy TK Food",
            "per100g": ["kcal": 100.0, "p": 5.0, "f": 2.0, "c": 15.0],
            "source": "tkProxy",
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dictWithLegacySource, as: Food.self,
                                              documentPath: "users/uid/foods/food-legacy-tk")
        XCTAssertEqual(decoded.source, .system,
                       "CLAUDE.md §6 (updated): FoodSource dropped case .tk entirely — the legacy alias 'tkProxy' now " +
                           "has nothing to map to and falls through the catch-all to .system. " +
                           "Catches a stale alias-to-.tk shim surviving after .tk was removed from the enum.")
    }

    func test_food_source_legacyOpenFoodFacts_decodesAs_system_perUpdatedSpec() throws {
        let dictWithLegacySource: [String: Any] = [
            "name": "Legacy Food",
            "per100g": ["kcal": 100.0, "p": 5.0, "f": 2.0, "c": 15.0],
            "source": "openFoodFacts",
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dictWithLegacySource, as: Food.self,
                                              documentPath: "users/uid/foods/food-legacy")
        XCTAssertEqual(decoded.source, .system,
                       "CLAUDE.md §6 (updated): the legacy alias 'openFoodFacts' has no matching case since .tk was " +
                           "removed — must decode to .system. Catches the old .tk case being referenced post-removal.")
    }

    func test_food_source_bareRawTk_decodesAs_system_perUpdatedSpec() throws {
        let dictWithBareTk: [String: Any] = [
            "name": "Bare tk raw Food",
            "per100g": ["kcal": 100.0, "p": 5.0, "f": 2.0, "c": 15.0],
            "source": "tk",
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dictWithBareTk, as: Food.self,
                                              documentPath: "users/uid/foods/food-bare-tk")
        XCTAssertEqual(decoded.source, .system,
                       "CLAUDE.md §6 (updated): 'tk' is no longer a live case raw value (dropped, along with the " +
                           "legacy aliases) — a stored 'tk' string must decode to .system, never throw and never " +
                           "resurrect the removed case.")
    }

    func test_food_source_unknownRawValue_decodesAs_system_perDefensiveShim() throws {
        let dictWithUnknownSource: [String: Any] = [
            "name": "Unknown Source Food",
            "per100g": ["kcal": 80.0, "p": 3.0, "f": 1.0, "c": 12.0],
            "source": "futureSource",
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dictWithUnknownSource, as: Food.self,
                                              documentPath: "users/uid/foods/food-unknown")
        XCTAssertEqual(decoded.source, .system,
                       "CLAUDE.md §6: FoodSource.init(from:) defensive shim maps any unknown raw value → .system to prevent " +
                           "decode failures when new source strings are added to the server schema before the app is updated. " +
                           "Spec source: FoodSource.init(from:) guard let resolved = FoodSource(rawValue: raw) else { self = .system }.")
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

    func test_food_zakaz_source_roundTrip_perOwnerDecision() throws {
        let food = Food.makeMock(source: .zakaz)
        let decoded = try firestoreRoundTrip(food, documentPath: "users/uid/foods/zakaz-food")
        XCTAssertEqual(decoded.source, .zakaz,
                       "Owner decision: FoodSource.zakaz must survive round-trip with raw value 'zakaz'. " +
                           "Catches accidental encoding to 'tk' or 'system' after the .tk removal.")
    }

    func test_food_silpo_source_roundTrip_perOwnerDecision() throws {
        let food = Food.makeMock(source: .silpo)
        let decoded = try firestoreRoundTrip(food, documentPath: "users/uid/foods/silpo-food")
        XCTAssertEqual(decoded.source, .silpo,
                       "Owner decision: FoodSource.silpo must survive round-trip with raw value 'silpo'. " +
                           "Catches accidental encoding to 'zakaz' or 'system'.")
    }

    func test_food_gemini_source_roundTrip_perOwnerDecision() throws {
        let food = Food.makeMock(source: .gemini)
        let decoded = try firestoreRoundTrip(food, documentPath: "users/uid/foods/gemini-food")
        XCTAssertEqual(decoded.source, .gemini,
                       "Owner decision: FoodSource.gemini must survive round-trip with raw value 'gemini'. " +
                           "Catches the source being mapped to .tk or .system on decode.")
    }

    func test_food_allSourceCases_roundTrip_perSchema6() throws {
        for source in FoodSource.allCases {
            let food = Food.makeMock(source: source)
            let decoded = try firestoreRoundTrip(food,
                                                 documentPath: "users/uid/foods/\(source.rawValue)")
            XCTAssertEqual(decoded.source, source,
                           "Owner decision: FoodSource '\(source)' must round-trip correctly")
        }
    }

    func test_food_isLiquidTrue_roundTrips_perSchema6() throws {
        let food = Food.makeMock(isLiquid: true)
        let decoded = try firestoreRoundTrip(food, documentPath: "users/uid/foods/liquid-food")
        XCTAssertEqual(
            decoded.isLiquid,
            true,
            "CLAUDE.md §6 + isLiquid spec: Food.isLiquid=true must survive Firestore round-trip. " +
                "Catches: encoder omitting the field, decoder returning nil for explicit true"
        )
    }

    func test_food_isLiquidFalse_roundTrips_perSchema6() throws {
        let food = Food.makeMock(isLiquid: false)
        let decoded = try firestoreRoundTrip(food, documentPath: "users/uid/foods/solid-food")
        let decodedValue = decoded.isLiquid
        XCTAssertTrue(
            decodedValue == nil || decodedValue == false,
            "CLAUDE.md §6 + isLiquid spec: Food.isLiquid=false must survive round-trip as false or nil. " +
                "Firestore may omit false Bool? on encode; absent ≡ solid/g. " +
                "Catches: decoder returning true for a stored false value"
        )
    }

    func test_food_imageURL_roundTrips_perImageWiringSpec() throws {
        let food = Food.makeMock(imageURL: "https://caloriest-api.comeodore.services/v1/image/brown-rice")
        let decoded = try firestoreRoundTrip(food, documentPath: "users/uid/foods/food-image")
        XCTAssertEqual(
            decoded.imageURL,
            "https://caloriest-api.comeodore.services/v1/image/brown-rice",
            "Task spec (image wiring): Food.imageURL must survive Firestore round-trip. " +
                "Catches: encoder omitting the field, or the URL being truncated/mangled."
        )
    }

    func test_food_imageURLAbsent_decodesAsNil_perImageWiringSpec() throws {
        let dictWithoutImageURL: [String: Any] = [
            "name": "Custom User Food",
            "per100g": ["kcal": 100.0, "p": 5.0, "f": 2.0, "c": 15.0],
            "source": "userCreated",
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dictWithoutImageURL, as: Food.self,
                                              documentPath: "users/uid/foods/food-no-image")
        XCTAssertNil(
            decoded.imageURL,
            "Task spec: custom user-created foods carry imageURL nil — a Food doc without the imageURL key " +
                "must decode to nil, never an empty string or a crash. " +
                "Catches: a non-optional field that fails to decode a missing key."
        )
    }

    func test_food_isLiquidAbsent_decodesAsNil_perSchema6() throws {
        let dictWithoutIsLiquid: [String: Any] = [
            "name": "Legacy Solid Food",
            "per100g": ["kcal": 150.0, "p": 6.0, "f": 3.0, "c": 20.0],
            "source": "userCreated",
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dictWithoutIsLiquid, as: Food.self,
                                              documentPath: "users/uid/foods/legacy-food")
        XCTAssertNil(
            decoded.isLiquid,
            "CLAUDE.md §6 + isLiquid spec: 'absent ≡ solid/g'. " +
                "A Food document without the isLiquid key must decode to nil, not false or true. " +
                "Catches: a default-value shim that forces false for missing key"
        )
    }
}
