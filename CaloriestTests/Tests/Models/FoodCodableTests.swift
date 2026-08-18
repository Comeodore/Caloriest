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
                           "Catches the source being mapped to any other live FoodSource case on decode.")
    }

    func test_food_off_source_roundTrip_perOwnerDecision() throws {
        let food = Food.makeMock(source: .off)
        let decoded = try firestoreRoundTrip(food, documentPath: "users/uid/foods/off-food")
        XCTAssertEqual(decoded.source, .off,
                       "docs/decisions/food-data-source.md rev 2.3: FoodSource.off must survive round-trip with " +
                           "raw value 'off'. Catches the newly added case being dropped on encode or decoded as " +
                           "a different case.")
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

    func test_food_slug_roundTrips_perLibraryDedupeSpec() throws {
        let food = Food.makeMock(slug: "zakaz-bread-400g")
        let decoded = try firestoreRoundTrip(food, documentPath: "users/uid/foods/food-slug")
        XCTAssertEqual(
            decoded.slug,
            "zakaz-bread-400g",
            "Task spec (library-food dedupe): Food.slug must survive Firestore round-trip — this is the field " +
                "FoodRepository.commitCart dedupes remote picks against. Catches: the encoder omitting the new " +
                "field, or the decoder dropping/truncating its value."
        )
    }

    func test_food_init_omittingSlug_defaultsToNil_perMemberwiseInitSpec() {
        let food = Food(
            id: nil,
            name: "No Slug Food",
            brand: nil,
            barcode: nil,
            per100g: CachedMacros(kcal: 100, p: 5, f: 2, c: 15),
            defaultServingG: 100,
            source: .userCreated,
            isLiquid: nil,
            emoji: nil,
            imageURL: nil,
            createdAt: nil,
            updatedAt: nil
        )
        XCTAssertNil(
            food.slug,
            "Task spec: 'Food has an explicit memberwise init where slug defaults to nil.' Calling the " +
                "initializer without a slug argument must yield slug == nil. Catches: the default value being " +
                "removed, forcing every existing call site to break, or defaulting to an empty string instead of nil."
        )
    }

    func test_food_slugNil_roundTrips_asNil_perLibraryDedupeSpec() throws {
        let food = Food.makeMock(slug: nil, source: .userCreated)
        let decoded = try firestoreRoundTrip(food, documentPath: "users/uid/foods/food-no-slug")
        XCTAssertNil(
            decoded.slug,
            "Task spec: a userCreated Food (never remote, never carries a slug) must round-trip slug as nil " +
                "through the real Firestore.Encoder/Decoder pair, not just a hand-rolled dictionary. Catches: " +
                "the encoder emitting a non-nil sentinel (e.g. empty string) for a nil optional String."
        )
    }

    func test_food_slugAbsent_decodesAsNil_perBackCompatSpec() throws {
        let dictWithoutSlug: [String: Any] = [
            "name": "Legacy Food Predating Slug",
            "per100g": ["kcal": 120.0, "p": 6.0, "f": 3.0, "c": 18.0],
            "source": "zakaz",
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dictWithoutSlug, as: Food.self,
                                              documentPath: "users/uid/foods/legacy-no-slug-food")
        XCTAssertNil(
            decoded.slug,
            "Task spec: 'a payload WITHOUT slug decodes with slug == nil (back-compat with all existing docs)'. " +
                "A Food document written before the slug field existed must not fail to decode, and must not " +
                "default to an empty string or throw a missing-key error. Catches: slug being declared as a " +
                "non-optional String, which would make every pre-existing Food document undecodable."
        )
    }

    func test_food_defaultServingG_nil_encodesWithKeyAbsent_notNull() throws {
        let food = Food.makeMock(defaultServingG: nil)
        let encoded = try Firestore.Encoder().encode(food)
        XCTAssertNil(
            encoded["defaultServingG"],
            "Portion feature delta-3 spec (post-review): 'portionEdited && defaultServingG nil ⇒ the Firestore doc " +
                "has NO defaultServingG key at all (cleared = absent, not null, not grams)'. Firestore.Encoder() " +
                "must omit a nil Optional<Double> entirely — encoded[\"defaultServingG\"] as Any? must itself be " +
                "nil (key absent), not .some(NSNull()) (key present holding an explicit null). " +
                "Catches: an @ExplicitNull-style annotation being added to Food.defaultServingG, which would write " +
                "an explicit null instead and break the 'absent, not null' contract that FoodRepository's cleared-" +
                "portion write relies on."
        )
    }

    func test_food_defaultServingG_present_encodesWithValue() throws {
        let food = Food.makeMock(defaultServingG: 250)
        let encoded = try Firestore.Encoder().encode(food)
        XCTAssertEqual(
            encoded["defaultServingG"] as? Double,
            250,
            "Contrast case for the absent-key test above: a non-nil defaultServingG must encode as a present " +
                "numeric value, not be dropped or coerced to null. Catches: the encoder omitting every optional " +
                "regardless of nil-ness, which would also hide legitimately-set servings."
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
