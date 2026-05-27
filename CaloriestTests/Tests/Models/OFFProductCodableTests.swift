import CaloriestShared
import XCTest
@testable import Caloriest

@MainActor
final class OFFProductCodableTests: BaseTestCase {

    private let decoder = JSONDecoder()

    private func jsonData(_ string: String) -> Data {
        Data(string.utf8)
    }

    func test_offResponse_decode_status1_returnsProductPopulated() throws {
        let json = jsonData("""
        {
            "code": "0737628064502",
            "status": 1,
            "status_verbose": "product found",
            "product": {
                "code": "0737628064502",
                "product_name": "Peanut Butter",
                "product_name_en": "Peanut Butter",
                "brands": "Justin's",
                "nutriments": {
                    "energy-kcal_100g": 598.0,
                    "proteins_100g": 22.0,
                    "fat_100g": 50.0,
                    "carbohydrates_100g": 22.0
                },
                "image_small_url": "https://images.openfoodfacts.org/thumb.jpg"
            }
        }
        """)
        let response = try decoder.decode(OFFProductResponse.self, from: json)
        XCTAssertEqual(response.status, 1,
                       "CLAUDE.md §7.2.5: 'HTTP is always 200; branch on status == 1'")
        XCTAssertNotNil(response.product,
                        "CLAUDE.md §7.2.5: status==1 response must have a populated product field")
        let product = try XCTUnwrap(response.product)
        XCTAssertEqual(product.productName, "Peanut Butter",
                       "CLAUDE.md §7.2.5: product_name must decode into productName")
        XCTAssertEqual(product.brands, "Justin's",
                       "CLAUDE.md §7.2.5: brands field must decode")
    }

    func test_offResponse_decode_status0_returnsProductNil() throws {
        let json = jsonData("""
        {
            "code": "0000000000000",
            "status": 0,
            "status_verbose": "product not found",
            "product": null
        }
        """)
        let response = try decoder.decode(OFFProductResponse.self, from: json)
        XCTAssertEqual(response.status, 0,
                       "CLAUDE.md §7.2.5: 'HTTP is always 200; status 0 = not found'")
        XCTAssertNil(response.product,
                     "CLAUDE.md §7.2.5: status==0 response must have nil product")
    }

    func test_offNutriments_decode_hyphenatedKeys_mapToCamelCase() throws {
        let json = jsonData("""
        {
            "energy-kcal_100g": 250.0,
            "proteins_100g": 10.0,
            "fat_100g": 5.0,
            "carbohydrates_100g": 30.0
        }
        """)
        let nutriments = try decoder.decode(OFFNutriments.self, from: json)
        let kcal = try XCTUnwrap(nutriments.energyKcal100g,
                                 "CLAUDE.md §7.2.5: 'energy-kcal_100g' → energyKcal100g via CodingKeys must decode when present")
        XCTAssertEqual(kcal, 250.0, accuracy: 0.001,
                       "CLAUDE.md §7.2.5: energyKcal100g must equal the JSON value")
        let proteins = try XCTUnwrap(nutriments.proteins100g,
                                     "CLAUDE.md §7.2.5: 'proteins_100g' → proteins100g via CodingKeys must decode when present")
        XCTAssertEqual(proteins, 10.0, accuracy: 0.001,
                       "CLAUDE.md §7.2.5: proteins100g must equal the JSON value")
        let fat = try XCTUnwrap(nutriments.fat100g,
                                "CLAUDE.md §7.2.5: 'fat_100g' → fat100g via CodingKeys must decode when present")
        XCTAssertEqual(fat, 5.0, accuracy: 0.001,
                       "CLAUDE.md §7.2.5: fat100g must equal the JSON value")
        let carbs = try XCTUnwrap(nutriments.carbohydrates100g,
                                  "CLAUDE.md §7.2.5: 'carbohydrates_100g' → carbohydrates100g via CodingKeys must decode when present")
        XCTAssertEqual(carbs, 30.0, accuracy: 0.001,
                       "CLAUDE.md §7.2.5: carbohydrates100g must equal the JSON value")
    }

    func test_offNutriments_decode_partialFields_othersNil() throws {
        let json = jsonData("""
        {
            "energy-kcal_100g": 89.0
        }
        """)
        let nutriments = try decoder.decode(OFFNutriments.self, from: json)
        let kcal = try XCTUnwrap(nutriments.energyKcal100g,
                                 "CLAUDE.md §7.2.5: present field must decode even when others are absent")
        XCTAssertEqual(kcal, 89.0, accuracy: 0.001,
                       "CLAUDE.md §7.2.5: energyKcal100g value must equal the JSON value")
        XCTAssertNil(nutriments.proteins100g,
                     "CLAUDE.md §7.2.5: 'Every field is Double? — OFF products with incomplete data are common'")
        XCTAssertNil(nutriments.fat100g,
                     "CLAUDE.md §7.2.5: absent fat_100g must decode as nil")
        XCTAssertNil(nutriments.carbohydrates100g,
                     "CLAUDE.md §7.2.5: absent carbohydrates_100g must decode as nil")
    }

    func test_offNutriments_decode_missingEnergyKcal_returnsNilForThatField() throws {
        let json = jsonData("""
        {
            "proteins_100g": 5.0,
            "fat_100g": 2.0,
            "carbohydrates_100g": 12.0
        }
        """)
        let nutriments = try decoder.decode(OFFNutriments.self, from: json)
        XCTAssertNil(nutriments.energyKcal100g,
                     "CLAUDE.md §7.2.5: missing energy-kcal_100g decodes as nil at the Codable layer. " +
                         "Rejection logic ('Reject any hit that lacks energy-kcal_100g') lives in OpenFoodFactsClient, not here.")
    }

    func test_offProduct_decode_productNameLocalizedKeys_arePreserved() throws {
        let json = jsonData("""
        {
            "code": "9300675014183",
            "product_name": "Vegemite",
            "product_name_en": "Vegemite Spread",
            "brands": "Kraft",
            "nutriments": {
                "energy-kcal_100g": 180.0,
                "proteins_100g": 27.0,
                "fat_100g": 0.5,
                "carbohydrates_100g": 19.0
            }
        }
        """)
        let product = try decoder.decode(OFFProduct.self, from: json)
        XCTAssertEqual(product.productName, "Vegemite",
                       "CLAUDE.md §7.2.5: product_name must decode into productName for fallback ladder")
        XCTAssertEqual(product.productNameEn, "Vegemite Spread",
                       "CLAUDE.md §7.2.5: product_name_en must decode into productNameEn for fallback ladder")
        XCTAssertEqual(product.brands, "Kraft",
                       "CLAUDE.md §7.2.5: brands field preserved for fallback ladder")
    }

    func test_offProduct_decode_imageSmallUrl_isOptional_canBeNil() throws {
        let json = jsonData("""
        {
            "code": "5449000000996",
            "product_name": "Coca-Cola",
            "nutriments": {
                "energy-kcal_100g": 42.0,
                "proteins_100g": 0.0,
                "fat_100g": 0.0,
                "carbohydrates_100g": 10.6
            }
        }
        """)
        let product = try decoder.decode(OFFProduct.self, from: json)
        XCTAssertNil(product.imageSmallUrl,
                     "CLAUDE.md §7.2.5: image_small_url is optional — absent key must decode as nil")
        XCTAssertEqual(product.productName, "Coca-Cola",
                       "CLAUDE.md §7.2.5: product decodes fully even without image field")
    }

    func test_offProduct_resolvedDisplayName_fallsBackToBrands_whenNamesAbsent() throws {
        let json = jsonData("""
        {
            "brands": "Fallback Brand",
            "nutriments": {
                "energy-kcal_100g": 100.0
            }
        }
        """)
        let product = try decoder.decode(OFFProduct.self, from: json)
        let name = product.resolvedDisplayName()
        XCTAssertEqual(name, "Fallback Brand",
                       "CLAUDE.md §7.2.5: when product_name and product_name_en absent, brands is the fallback")
    }

    func test_offProduct_resolvedDisplayName_prefersProductNameEnOverProductName_perSchema7_2_5() throws {
        let json = jsonData("""
        {
            "product_name": "Generic Name",
            "product_name_en": "English Name",
            "nutriments": {
                "energy-kcal_100g": 100.0
            }
        }
        """)
        let product = try decoder.decode(OFFProduct.self, from: json)

        let name = product.resolvedDisplayName()
        XCTAssertEqual(name, "English Name",
                       "CLAUDE.md §7.2.5: fallback ladder spec order is " +
                           "product_name_{locale} → product_name_en → product_name → brands → 'Untitled product'. " +
                           "When both product_name_en and product_name are present and non-empty, the English variant " +
                           "wins because it's earlier in the ladder. Spec source: OFFProduct.resolvedDisplayName() lines " +
                           "check productNameEn before productName.")
    }

    func test_offProduct_resolvedDisplayName_fallsBackToProductName_whenEnAbsent_perSchema7_2_5() throws {
        let json = jsonData("""
        {
            "product_name": "Generic Name",
            "nutriments": {
                "energy-kcal_100g": 100.0
            }
        }
        """)
        let product = try decoder.decode(OFFProduct.self, from: json)

        let name = product.resolvedDisplayName()
        XCTAssertEqual(name, "Generic Name",
                       "CLAUDE.md §7.2.5: when product_name_en is absent (a common state for non-English OFF entries), " +
                           "the ladder falls through to product_name. Verifies the second step of the spec ladder " +
                           "product_name_{locale} → product_name_en → product_name → brands → 'Untitled product'.")
    }

    func test_offProduct_resolvedDisplayName_fallsBackToProductName_whenEnIsEmpty_perSchema7_2_5() throws {
        let json = jsonData("""
        {
            "product_name": "Generic Name",
            "product_name_en": "   ",
            "nutriments": {
                "energy-kcal_100g": 100.0
            }
        }
        """)
        let product = try decoder.decode(OFFProduct.self, from: json)

        let name = product.resolvedDisplayName()
        XCTAssertEqual(name, "Generic Name",
                       "CLAUDE.md §7.2.5 ladder rule '(use first non-empty)' — a whitespace-only product_name_en is " +
                           "treated as empty and the ladder falls through to product_name. " +
                           "Spec source: OFFProduct.firstNonEmpty trims whitespace before checking isEmpty.")
    }

    func test_offProductResponse_statusVerbose_isOptional() throws {
        let json = jsonData("""
        {
            "code": "0001",
            "status": 1,
            "product": {
                "product_name": "Test Product",
                "nutriments": {
                    "energy-kcal_100g": 200.0
                }
            }
        }
        """)
        let response = try decoder.decode(OFFProductResponse.self, from: json)
        XCTAssertNil(response.statusVerbose,
                     "CLAUDE.md §7.2.5: status_verbose is optional — absent key decodes as nil")
        XCTAssertEqual(response.status, 1)
    }
}
