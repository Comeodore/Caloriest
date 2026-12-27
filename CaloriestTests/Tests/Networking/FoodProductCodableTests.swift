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
            "source": "gemini",
            "barcode": null,
            "slug": "gemini-mock-burger",
            "name": "Burger",
            "brand": "Gemini",
            "isLiquid": false,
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
            XCTAssertEqual(
                product.imageURL,
                "https://caloriest-api.comeodore.services/v1/image/gemini-mock-burger",
                "imageURL must decode (catches dropped imageURL field)"
            )
            XCTAssertEqual(product.per100g.kcal ?? -1, 225, accuracy: 0.001, "kcal must be 225 (catches kcal/protein swap)")
            XCTAssertEqual(product.per100g.protein ?? -1, 9.7, accuracy: 0.001, "protein must be 9.7 (catches kcal/protein swap)")
            XCTAssertEqual(product.per100g.fat ?? -1, 14.4, accuracy: 0.001, "fat must be 14.4 (catches fat/carbs swap)")
            XCTAssertEqual(product.per100g.carbs ?? -1, 13.7, accuracy: 0.001, "carbs must be 13.7 (catches fat/carbs swap)")
            XCTAssertEqual(product.isLiquid, false as Bool?, "isLiquid must be false (catches solid/liquid inversion)")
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
}
