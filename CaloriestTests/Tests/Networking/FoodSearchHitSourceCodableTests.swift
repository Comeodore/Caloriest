import Foundation
import XCTest
@testable import Caloriest

@MainActor
final class FoodSearchHitSourceCodableTests: BaseTestCase {

    private func jsonData(_ string: String) -> Data {
        Data(string.utf8)
    }

    func test_foodSearchHit_decode_sourcePresent_zakaz_decodesRawValue() throws {
        let json = jsonData("""
        {
            "id": "42",
            "slug": "moloko-1-galichyna",
            "name": "Молоко 1% Галичина",
            "brand": "Галичина",
            "kcal100": 38.0,
            "protein100": 3.2,
            "fat100": 1.0,
            "carbs100": 4.7,
            "unit": "г",
            "isLiquid": true,
            "source": "zakaz",
            "imageURL": "https://cdn.zakaz.ua/images/moloko-1-galichyna.jpg"
        }
        """)
        let hit = try XCTContext.runActivity(named: "Decode FoodSearchHit /v1/search item with source present") { _ in
            try JSONDecoder().decode(FoodSearchHit.self, from: json)
        }
        XCTAssertEqual(hit.source, "zakaz",
                       "Task spec: /v1/search items now include source (\"zakaz\"/\"silpo\") and FoodSearchHit gained " +
                           "let source: String?. A payload carrying the key must decode its raw value verbatim. " +
                           "Catches: the field being dropped, hardcoded, or renamed/mismapped from another key.")
    }

    func test_foodSearchHit_decode_sourceAbsent_decodesNil_backwardCompat() throws {
        let json = jsonData("""
        {
            "slug": "legacy-old-shape-product",
            "name": "Legacy Old-Shape Product",
            "kcal100": 200.0,
            "unit": "г",
            "isLiquid": false
        }
        """)
        let hit = try JSONDecoder().decode(FoodSearchHit.self, from: json)
        XCTAssertNil(hit.source,
                     "Task spec: an old-shape /v1/search item WITHOUT the source key must decode source as nil — " +
                         "backward compatibility with pre-source payloads. Catches: a non-optional decode crashing " +
                         "on the missing key, or a default non-nil value (e.g. \"userCreated\") being substituted.")
    }
}
