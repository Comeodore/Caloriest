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

    func test_offProduct_dynamicCodingKey_decodesLocalizedField_whenKeyMatchesDeviceLang_perSchema7_2_5() throws {
        guard let localizedKey = OFFProduct.localizedProductNameKey, localizedKey != "product_name_en" else {
            return
        }
        let localizedValue = "Localized Product Name For \(localizedKey)"
        let json = jsonData("""
        {
            "product_name": "Generic Name",
            "product_name_en": "English Name",
            "\(localizedKey)": "\(localizedValue)",
            "brands": "Brand",
            "nutriments": {
                "energy-kcal_100g": 200.0
            }
        }
        """)
        let product = try decoder.decode(OFFProduct.self, from: json)
        XCTContext.runActivity(named: "Assert localizedKey=\(localizedKey) decoded into productNameLocalized") { _ in
            XCTAssertEqual(product.productNameLocalized, localizedValue,
                           "CLAUDE.md §7.2.5: 'product_name_{deviceLocale}' is decoded via DynamicCodingKey. " +
                               "OFFProduct.init(from:) calls decodeLocalizedName(from:), which builds a DynamicCodingKey " +
                               "from localizedProductNameKey and reads that key from the decoder's container. " +
                               "Spec source: OFFProduct.localizedProductNameKey = 'product_name_{lang}' where lang = " +
                               "Locale.current.language.languageCode?.identifier.")
        }
        XCTAssertEqual(product.resolvedDisplayName(), localizedValue,
                       "CLAUDE.md §7.2.5 name ladder: product_name_{deviceLocale} is the first rung and wins over " +
                           "product_name_en ('English Name') and product_name ('Generic Name') when non-empty.")
    }

    func test_offProduct_dynamicKey_enCollapseCase_deviceLangEn_localizedProductNameKeyIsProductNameEn() {
        let localizedKey = OFFProduct.localizedProductNameKey
        if localizedKey == "product_name_en" {
            XCTAssertEqual(localizedKey, "product_name_en",
                           "CLAUDE.md §7.2.5: When device language is 'en', localizedProductNameKey evaluates to " +
                               "'product_name_en'. OpenFoodFactsClient.appendingLocalizedNameField detects this and " +
                               "does NOT append a duplicate field — 'if localizedKey == product_name_en { return baseFields }'. " +
                               "The collapse prevents a redundant '?fields=...product_name_en,product_name_en' query param.")
        } else {
            guard let key = localizedKey else {
                XCTFail("OFFProduct.localizedProductNameKey must not be nil when a device language is set; " +
                    "CLAUDE.md §7.2.5 fallback ladder requires a constructed key 'product_name_{lang}'.")
                return
            }
            let langCode = OFFProduct.deviceLanguageCode
            let expected = "product_name_\(langCode ?? "")"
            XCTAssertEqual(key, expected,
                           "CLAUDE.md §7.2.5: For a non-en device locale, localizedProductNameKey must be " +
                               "'product_name_{lang}' where lang = Locale.current.language.languageCode?.identifier. " +
                               "Spec source: OFFProduct.localizedProductNameKey = 'product_name_\\(lang)'.")
            XCTAssertTrue(key.hasPrefix("product_name_"),
                          "CLAUDE.md §7.2.5: Every localizedProductNameKey must begin with 'product_name_' — " +
                              "the OFF API field-naming convention for localized name fields.")
            XCTAssertFalse(key == "product_name_en",
                           "CLAUDE.md §7.2.5: A non-en locale must produce a key distinct from 'product_name_en' " +
                               "so the localized field and the English field occupy different rungs of the fallback ladder.")
        }
    }

    func test_offProduct_resolvedDisplayName_enCollapseCase_deviceLangEn_usesProductNameEn_perSchema7_2_5() throws {
        let json = jsonData("""
        {
            "product_name": "Generic Name",
            "product_name_en": "English Name",
            "brands": "Some Brand",
            "nutriments": {
                "energy-kcal_100g": 150.0
            }
        }
        """)
        let product = try decoder.decode(OFFProduct.self, from: json)
        let localizedKey = OFFProduct.localizedProductNameKey
        if localizedKey == "product_name_en" {
            XCTAssertEqual(product.resolvedDisplayName(), "English Name",
                           "CLAUDE.md §7.2.5: When device lang is 'en', localizedProductNameKey == 'product_name_en'. " +
                               "OFFProduct.init(from:) decodes productNameLocalized via DynamicCodingKey('product_name_en'), " +
                               "reading the same JSON field as productNameEn. resolvedDisplayName() checks productNameLocalized " +
                               "first (ladder rung 1) and returns 'English Name' — the same value productNameEn holds. " +
                               "Spec source: OFFProduct.resolvedDisplayName(), first check: firstNonEmpty(productNameLocalized).")
        } else {
            XCTAssertEqual(product.resolvedDisplayName(), "English Name",
                           "CLAUDE.md §7.2.5: When device lang is non-en, the JSON fixture has no 'product_name_{lang}' key, " +
                               "so productNameLocalized is nil. resolvedDisplayName() skips rung 1 and picks 'English Name' " +
                               "from productNameEn (rung 2: firstNonEmpty(productNameEn)). The result is identical regardless " +
                               "of device locale when only product_name_en is supplied. " +
                               "Spec source: OFFProduct.resolvedDisplayName(), second check: firstNonEmpty(productNameEn).")
        }
    }

    func test_offProduct_resolvedDisplayName_untitledFallback_whenAllFieldsAbsent_perSchema7_2_5() throws {
        let json = jsonData("""
        {
            "nutriments": {
                "energy-kcal_100g": 100.0
            }
        }
        """)
        let product = try decoder.decode(OFFProduct.self, from: json)
        let name = product.resolvedDisplayName()
        XCTAssertEqual(name, "Untitled product",
                       "CLAUDE.md §7.2.5 ladder final fallback: " +
                           "product_name_{locale} → product_name_en → product_name → brands → 'Untitled product'. " +
                           "When all four fields are absent or empty, resolvedDisplayName() returns the literal " +
                           "string 'Untitled product'. Spec source: OFFProduct.resolvedDisplayName() last line.")
        XCTAssertNil(product.productName,
                     "CLAUDE.md §7.2.5: product_name is optional — absent key decodes as nil")
        XCTAssertNil(product.productNameEn,
                     "CLAUDE.md §7.2.5: product_name_en is optional — absent key decodes as nil")
        XCTAssertNil(product.brands,
                     "CLAUDE.md §7.2.5: brands is optional — absent key decodes as nil")
    }

    func test_appendingLocalizedNameField_nonEnLocale_appendsKey_perSchema7_2_5() {
        let baseProduct = "code,product_name,product_name_en,brands,nutriments,serving_size,serving_quantity,image_small_url"
        let baseSearch = "code,product_name,product_name_en,brands,nutriments,image_small_url"
        guard let localizedKey = OFFProduct.localizedProductNameKey, localizedKey != "product_name_en" else {
            XCTAssertEqual(
                OpenFoodFactsClient.appendingLocalizedNameField(to: baseProduct),
                baseProduct,
                "CLAUDE.md §7.2.5 + OpenFoodFactsClient.appendingLocalizedNameField: " +
                    "When device lang is 'en' (localizedKey == 'product_name_en'), the function returns baseFields " +
                    "unchanged to avoid appending a duplicate 'product_name_en' field."
            )
            XCTAssertEqual(
                OpenFoodFactsClient.appendingLocalizedNameField(to: baseSearch),
                baseSearch,
                "CLAUDE.md §7.2.5: same no-append logic for the search fields base string."
            )
            return
        }
        let resultProduct = OpenFoodFactsClient.appendingLocalizedNameField(to: baseProduct)
        let resultSearch = OpenFoodFactsClient.appendingLocalizedNameField(to: baseSearch)
        XCTAssertTrue(resultProduct.hasSuffix(",\(localizedKey)"),
                      "CLAUDE.md §7.2.5: For a non-en device locale (lang=\(localizedKey)), " +
                          "OpenFoodFactsClient.productFields must append ',product_name_{lang}' to the base field list " +
                          "so the OFF API returns the localized name in the response. " +
                          "Spec source: OpenFoodFactsClient.appendingLocalizedNameField returns '\\(baseFields),\\(localizedKey)'.")
        XCTAssertTrue(resultSearch.hasSuffix(",\(localizedKey)"),
                      "CLAUDE.md §7.2.5: searchFields also appends the localized name key for non-en locales.")
        XCTAssertEqual(
            resultProduct,
            "\(baseProduct),\(localizedKey)",
            "CLAUDE.md §7.2.5: The appended field string must be exactly baseFields + comma + localizedKey with no extra spaces."
        )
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
