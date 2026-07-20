import XCTest
@testable import Caloriest

@MainActor
final class FoodProductCodableTests: XCTestCase {

    private func jsonData(_ string: String) throws -> Data {
        Data(string.utf8)
    }

    func test_foodProduct_decodesFullAIPayload_allFieldsPresent() throws {
        let raw = """
        {
            "found": true,
            "cached": false,
            "source": "gemini",
            "barcode": null,
            "slug": "gemini-mock-burger",
            "name": "Burger",
            "brand": "Gemini",
            "isLiquid": false,
            "unit": "g",
            "defaultServingG": 278,
            "servingName": "1 serving",
            "imageURL": "https://caloriest-api.comeodore.services/v1/image/gemini-mock-burger",
            "per100g": {
                "kcal": 225,
                "protein": 9.7,
                "fat": 14.4,
                "carbs": 13.7
            }
        }
        """
        let data = try jsonData(raw)

        try XCTContext.runActivity(named: "Decode full /v1/ai payload") { _ in
            let product = try JSONDecoder().decode(FoodProduct.self, from: data)

            XCTAssertTrue(product.found, "found must be true (catches inverted found mapping)")
            XCTAssertEqual(product.source, "gemini", "source must be 'gemini' (catches wrong source field mapping)")
            XCTAssertEqual(product.slug, "gemini-mock-burger", "slug must round-trip exactly (catches dropped slug)")
            XCTAssertEqual(product.name, "Burger", "name must decode to 'Burger' (catches name/brand swap)")
            XCTAssertEqual(product.brand, "Gemini", "brand must decode to 'Gemini' (catches name/brand swap)")
            XCTAssertEqual(product.defaultServingG, 278, "defaultServingG must be 278 (catches dropped field or wrong key)")
            XCTAssertEqual(product.servingName, "1 serving", "servingName must be '1 serving' (catches dropped servingName field)")
            XCTAssertEqual(
                product.imageURL,
                "https://caloriest-api.comeodore.services/v1/image/gemini-mock-burger",
                "CLAUDE.md §6 (image wiring): imageURL must decode (catches dropped imageURL field)"
            )
            XCTAssertEqual(product.per100g.kcal ?? -1, 225, accuracy: 0.001, "kcal must be 225 (catches kcal/protein swap)")
            XCTAssertEqual(product.per100g.protein ?? -1, 9.7, accuracy: 0.001, "protein must be 9.7 (catches kcal/protein swap)")
            XCTAssertEqual(product.per100g.fat ?? -1, 14.4, accuracy: 0.001, "fat must be 14.4 (catches fat/carbs swap)")
            XCTAssertEqual(product.per100g.carbs ?? -1, 13.7, accuracy: 0.001, "carbs must be 13.7 (catches fat/carbs swap)")
            XCTAssertEqual(product.isLiquid, false as Bool?, "isLiquid must be false (catches solid/liquid inversion)")
        }
    }

    func test_foodProduct_decodesLegacyPayload_missingOptionalFieldsDefaultToNil() throws {
        let raw = """
        {
            "found": true,
            "per100g": {
                "kcal": 200,
                "protein": 5,
                "fat": 8,
                "carbs": 30
            }
        }
        """
        let data = try jsonData(raw)

        try XCTContext.runActivity(named: "Decode minimal payload without new optional fields") { _ in
            let product = try JSONDecoder().decode(FoodProduct.self, from: data)

            XCTAssertTrue(product.found, "found must survive minimal payload")
            XCTAssertNil(product.servingName, "servingName must be nil when absent (catches non-optional field)")
            XCTAssertNil(product.defaultServingG, "defaultServingG must be nil when absent (catches non-optional field)")
            XCTAssertNil(product.source, "source must be nil when absent")
            XCTAssertNil(product.slug, "slug must be nil when absent")
            XCTAssertNil(product.name, "name must be nil when absent")
            XCTAssertNil(product.imageURL,
                         "CLAUDE.md §6 (image wiring): imageURL must be nil when absent from a legacy/minimal payload " +
                             "(catches a non-optional field that crashes decode, or a default placeholder URL)")
        }
    }

    func test_foodProduct_decodesLegacyPayloadWithEmojiKey_ignoresKey_doesNotThrow_perEmojiRemovalSpec() throws {
        let raw = """
        {
            "found": true,
            "source": "gemini",
            "name": "Legacy Emoji Burger",
            "emoji": "🍔",
            "per100g": {
                "kcal": 225,
                "protein": 9.7,
                "fat": 14.4,
                "carbs": 13.7
            }
        }
        """
        let data = try jsonData(raw)

        try XCTContext.runActivity(named: "Decode legacy /v1/ai payload still carrying the removed emoji key") { _ in
            let product = try JSONDecoder().decode(FoodProduct.self, from: data)

            XCTAssertEqual(
                product.name, "Legacy Emoji Burger",
                "Emoji-removal spec: a proxy response still shaped with the old 'emoji' field must decode " +
                    "without throwing — FoodProduct no longer declares an emoji property so the unrecognized " +
                    "key is simply ignored. Catches: a decode failure from leftover strict-decoding of the removed key."
            )
            XCTAssertNil(
                product.imageURL,
                "Emoji-removal spec: the legacy payload carries no 'imageURL' key — imageURL must decode nil, " +
                    "NOT be populated from the ignored emoji value."
            )
        }
    }

    func test_foodProduct_decodesFoundFalse_preservesFoundField() throws {
        let raw = """
        {
            "found": false,
            "per100g": {
                "kcal": null,
                "protein": null,
                "fat": null,
                "carbs": null
            }
        }
        """
        let data = try jsonData(raw)

        try XCTContext.runActivity(named: "Decode not-found payload") { _ in
            let product = try JSONDecoder().decode(FoodProduct.self, from: data)

            XCTAssertFalse(product.found, "found must be false for not-found response (catches inverted sentinel)")
            XCTAssertNil(product.per100g.kcal, "kcal must be nil in not-found payload")
        }
    }

    func test_foodProduct_roundTrip_encodeThenDecodePreservesAllFields() throws {
        let original = FoodProduct(
            found: true,
            cached: false,
            source: "gemini",
            barcode: nil,
            slug: "gemini-mock-abc",
            name: "Test Food",
            brand: "Test Brand",
            isLiquid: false,
            defaultServingG: 150.0,
            servingName: "1 cup",
            imageURL: "https://caloriest-api.comeodore.services/v1/image/gemini-mock-abc",
            per100g: ProxyMacros(kcal: 100, protein: 5, fat: 3, carbs: 15)
        )

        try XCTContext.runActivity(named: "Encode then decode FoodProduct round-trip") { _ in
            let data = try JSONEncoder().encode(original)
            let decoded = try JSONDecoder().decode(FoodProduct.self, from: data)

            XCTAssertEqual(decoded.found, original.found)
            XCTAssertEqual(decoded.source, original.source)
            XCTAssertEqual(decoded.slug, original.slug)
            XCTAssertEqual(decoded.name, original.name)
            XCTAssertEqual(decoded.brand, original.brand)
            XCTAssertEqual(decoded.servingName, original.servingName, "servingName must survive round-trip")
            XCTAssertEqual(decoded.defaultServingG, original.defaultServingG, "defaultServingG must survive round-trip")
            XCTAssertEqual(decoded.imageURL, original.imageURL,
                           "CLAUDE.md §6 (image wiring): imageURL must survive round-trip (catches dropped field)")
            XCTAssertEqual(decoded.per100g.kcal, original.per100g.kcal)
            XCTAssertEqual(decoded.per100g.protein, original.per100g.protein)
        }
    }
}
