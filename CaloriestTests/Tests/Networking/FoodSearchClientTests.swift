@preconcurrency import Alamofire
import Foundation
import XCTest
@testable import Caloriest

@MainActor
final class FoodSearchClientTests: BaseTestCase {

    private func jsonData(_ string: String) -> Data {
        Data(string.utf8)
    }

    func test_foodSearchHit_decode_allFields_matchesProxyContract() throws {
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
            "imageURL": "https://cdn.zakaz.ua/images/moloko-1-galichyna.jpg"
        }
        """)
        let hit = try XCTContext.runActivity(named: "Decode FoodSearchHit from /v1/search items element") { _ in
            try JSONDecoder().decode(FoodSearchHit.self, from: json)
        }
        XCTAssertEqual(hit.id, "42",
                       "docs/decisions/food-data-source.md §Contract: search hit id field must decode")
        XCTAssertEqual(hit.slug, "moloko-1-galichyna",
                       "docs/decisions/food-data-source.md §Contract: slug is the stable product key used by /v1/product")
        XCTAssertEqual(hit.name, "Молоко 1% Галичина",
                       "docs/decisions/food-data-source.md §Contract: name field must decode")
        XCTAssertEqual(hit.brand, "Галичина",
                       "docs/decisions/food-data-source.md §Contract: brand field must decode when present")
        XCTAssertEqual(hit.kcal100 ?? -1, 38.0, accuracy: 0.001,
                       "docs/decisions/food-data-source.md §Contract: kcal100 (Double?) must decode from JSON number")
        XCTAssertEqual(hit.protein100 ?? -1, 3.2, accuracy: 0.001,
                       "Task spec §1: FoodSearchHit gained optional protein100 — a /v1/search item WITH the key must " +
                           "decode its value. Catches: field dropped, renamed, or mapped from the wrong JSON key " +
                           "(e.g. reading fat100's value into protein100).")
        XCTAssertEqual(hit.fat100 ?? -1, 1.0, accuracy: 0.001,
                       "Task spec §1: FoodSearchHit gained optional fat100 — a /v1/search item WITH the key must " +
                           "decode its value. Catches: field dropped or swapped with another macro key.")
        XCTAssertEqual(hit.carbs100 ?? -1, 4.7, accuracy: 0.001,
                       "Task spec §1: FoodSearchHit gained optional carbs100 — a /v1/search item WITH the key must " +
                           "decode its value. Catches: field dropped or swapped with another macro key.")
        XCTAssertEqual(hit.unit, "г",
                       "docs/decisions/food-data-source.md §Contract: unit field must decode")
        XCTAssertEqual(hit.isLiquid, true,
                       "docs/decisions/food-data-source.md §Contract: isLiquid (Bool) must decode")
        XCTAssertEqual(hit.imageURL, "https://cdn.zakaz.ua/images/moloko-1-galichyna.jpg",
                       "CLAUDE.md §6/§7.2.5 (image wiring): FoodSearchHit.imageURL is a direct retailer CDN URL " +
                           "String? — replaces the removed hasImage Bool. Catches: field renamed but not re-decoded, " +
                           "or the value being dropped/truncated.")
    }

    func test_foodSearchHit_decode_brandNil_whenAbsent_matchesProxyContract() throws {
        let json = jsonData("""
        {
            "id": "99",
            "slug": "moloko-25-selyanske",
            "name": "Молоко 2.5% Селянське",
            "kcal100": 52.0,
            "unit": "мл",
            "isLiquid": true,
            "imageURL": "https://cdn.zakaz.ua/images/moloko-25.jpg"
        }
        """)
        let hit = try JSONDecoder().decode(FoodSearchHit.self, from: json)
        XCTAssertNil(hit.brand,
                     "docs/decisions/food-data-source.md §Contract: brand is optional; absent JSON key must decode as nil.")
    }

    func test_foodSearchHit_decode_optionalFieldsNil_whenAllAbsent() throws {
        let json = jsonData("""
        {
            "slug": "minimal-slug",
            "name": "Minimal Product"
        }
        """)
        let hit = try JSONDecoder().decode(FoodSearchHit.self, from: json)
        XCTAssertNil(hit.id,
                     "docs/decisions/food-data-source.md §Contract: id is optional — absent key decodes as nil")
        XCTAssertNil(hit.brand,
                     "docs/decisions/food-data-source.md §Contract: brand is optional")
        XCTAssertNil(hit.kcal100,
                     "docs/decisions/food-data-source.md §Contract: kcal100 is optional")
        XCTAssertNil(hit.protein100,
                     "Task spec §1: an old-shape /v1/search item WITHOUT protein100/fat100/carbs100 keys must decode " +
                         "protein100 as nil — backward compatibility with pre-macros payloads. " +
                         "Catches: a non-optional decode crashing, or a default-zero substitution.")
        XCTAssertNil(hit.fat100,
                     "Task spec §1: an old-shape /v1/search item WITHOUT the macro keys must decode fat100 as nil.")
        XCTAssertNil(hit.carbs100,
                     "Task spec §1: an old-shape /v1/search item WITHOUT the macro keys must decode carbs100 as nil.")
        XCTAssertNil(hit.unit,
                     "docs/decisions/food-data-source.md §Contract: unit is optional")
        XCTAssertNil(hit.isLiquid,
                     "docs/decisions/food-data-source.md §Contract: isLiquid is optional")
        XCTAssertNil(hit.imageURL,
                     "CLAUDE.md §6 (image wiring): imageURL is String? — an absent key (e.g. a product with no " +
                         "retailer photo) must decode as nil, never an empty string or a crash.")
    }

    func test_foodSearchHit_decode_partialMacros_onlyProteinPresent_decodesRestNil() throws {
        let json = jsonData("""
        {
            "slug": "partial-macros-product",
            "name": "Partial Macros Product",
            "kcal100": 120.0,
            "protein100": 6.5
        }
        """)
        let hit = try JSONDecoder().decode(FoodSearchHit.self, from: json)
        XCTAssertEqual(hit.protein100 ?? -1, 6.5, accuracy: 0.001,
                       "Task spec §1: protein100/fat100/carbs100 are three INDEPENDENT optionals — a payload " +
                           "carrying only protein100 must still decode that value.")
        XCTAssertNil(hit.fat100,
                     "Task spec §1: fat100 absent from the payload must decode as nil even though protein100 is " +
                         "present. Catches: the three macros being modeled as a single all-or-nothing group " +
                         "(e.g. one nested Codable struct) instead of three independent Double? fields.")
        XCTAssertNil(hit.carbs100,
                     "Task spec §1: carbs100 absent from the payload must decode as nil even though protein100 is " +
                         "present.")
    }

    func test_foodSearchHit_decode_imageURLAbsent_whenNoRetailerPhoto_perImageWiringSpec() throws {
        let json = jsonData("""
        {
            "id": "7",
            "slug": "no-photo-product",
            "name": "No Photo Product",
            "kcal100": 100.0,
            "unit": "г",
            "isLiquid": false
        }
        """)
        let hit = try JSONDecoder().decode(FoodSearchHit.self, from: json)
        XCTAssertNil(hit.imageURL,
                     "CLAUDE.md §6 (image wiring): a search hit with no imageURL key (product has no retailer photo) " +
                         "must decode to nil, never a placeholder string or empty string. " +
                         "Catches: a default '' being substituted for a missing key.")
    }

    func test_foodProduct_decode_hitPayload_matchesProxyContract() throws {
        let json = jsonData("""
        {
            "found": true,
            "cached": true,
            "source": "tk",
            "barcode": null,
            "slug": "moloko-1-galichyna",
            "name": "Молоко 1% Галичина",
            "brand": "Галичина",
            "per100g": {
                "kcal": 38.0,
                "protein": 3.0,
                "fat": 1.0,
                "carbs": 4.9
            }
        }
        """)
        let product = try XCTContext.runActivity(named: "Decode FoodProduct from /v1/product hit payload") { _ in
            try JSONDecoder().decode(FoodProduct.self, from: json)
        }
        XCTAssertTrue(product.found,
                      "docs/decisions/food-data-source.md §Contract: HTTP 200 product hit has found:true")
        XCTAssertEqual(product.cached, true,
                       "docs/decisions/food-data-source.md §Contract: cached:true means the proxy Postgres already had the product")
        XCTAssertEqual(product.source, "tk",
                       "docs/decisions/food-data-source.md §Contract: source:'tk' is the only source in the current proxy")
        XCTAssertNil(product.barcode,
                     "docs/decisions/food-data-source.md §Contract: barcode is null when reached via /v1/product (not /v1/barcode)")
        XCTAssertEqual(product.slug, "moloko-1-galichyna",
                       "docs/decisions/food-data-source.md §Contract: slug field must decode")
        XCTAssertEqual(product.name, "Молоко 1% Галичина",
                       "docs/decisions/food-data-source.md §Contract: name field must decode")
        XCTAssertEqual(product.brand, "Галичина",
                       "docs/decisions/food-data-source.md §Contract: brand field must decode")
        XCTAssertNil(product.imageURL,
                     "CLAUDE.md §6 (image wiring): imageURL is absent from this legacy-shaped payload — must decode nil.")
    }

    func test_foodProduct_decode_stableProxyImageURL_matchesImageWiringSpec() throws {
        let json = jsonData("""
        {
            "found": true,
            "cached": true,
            "source": "zakaz",
            "barcode": null,
            "slug": "moloko-1-galichyna",
            "name": "Молоко 1% Галичина",
            "imageURL": "https://caloriest-api.comeodore.services/v1/image/moloko-1-galichyna",
            "per100g": {
                "kcal": 38.0,
                "protein": 3.0,
                "fat": 1.0,
                "carbs": 4.9
            }
        }
        """)
        let product = try XCTContext.runActivity(named: "Decode FoodProduct.imageURL — stable proxy URL shape") { _ in
            try JSONDecoder().decode(FoodProduct.self, from: json)
        }
        XCTAssertEqual(
            product.imageURL,
            "https://caloriest-api.comeodore.services/v1/image/moloko-1-galichyna",
            "Task spec: FoodProduct.imageURL is the stable proxy URL 'https://caloriest-api.comeodore.services/v1/image/{slug}' " +
                "for retailer-sourced products. Catches: field dropped, or the raw retailer CDN URL leaking through " +
                "/v1/product instead of the proxy-stable form."
        )
    }

    func test_foodProduct_decode_geminiProduct_imageURLIsNil_perImageWiringSpec() throws {
        let json = jsonData("""
        {
            "found": true,
            "cached": false,
            "source": "gemini",
            "slug": "gemini-mock-burger",
            "name": "Burger",
            "per100g": {
                "kcal": 225.0,
                "protein": 9.7,
                "fat": 14.4,
                "carbs": 13.7
            }
        }
        """)
        let product = try JSONDecoder().decode(FoodProduct.self, from: json)
        XCTAssertNil(
            product.imageURL,
            "Task spec: 'nil for Gemini/AI products' — an AI-resolved product payload omits imageURL entirely and " +
                "must decode as nil, never a fabricated placeholder URL. Catches: a default image URL being " +
                "substituted for AI-resolved foods."
        )
    }

    func test_proxyMacros_decode_kcalProteinFatCarbs_matchesProxyContract() throws {
        let json = jsonData("""
        {
            "kcal": 38.0,
            "protein": 3.0,
            "fat": 1.0,
            "carbs": 4.9
        }
        """)
        let macros = try XCTContext.runActivity(named: "Decode ProxyMacros from per100g payload") { _ in
            try JSONDecoder().decode(ProxyMacros.self, from: json)
        }
        XCTAssertEqual(macros.kcal ?? -1, 38.0, accuracy: 0.001,
                       "docs/decisions/food-data-source.md §Contract: per100g.kcal must decode")
        XCTAssertEqual(macros.protein ?? -1, 3.0, accuracy: 0.001,
                       "docs/decisions/food-data-source.md §Contract: per100g.protein must decode (maps to CachedMacros.p in VMs)")
        XCTAssertEqual(macros.fat ?? -1, 1.0, accuracy: 0.001,
                       "docs/decisions/food-data-source.md §Contract: per100g.fat must decode (maps to CachedMacros.f in VMs)")
        XCTAssertEqual(macros.carbs ?? -1, 4.9, accuracy: 0.001,
                       "docs/decisions/food-data-source.md §Contract: per100g.carbs must decode (maps to CachedMacros.c in VMs)")
    }

    func test_proxyMacros_decode_allFieldsOptional_canAllBeNil() throws {
        let json = jsonData("{}")
        let macros = try JSONDecoder().decode(ProxyMacros.self, from: json)
        XCTAssertNil(macros.kcal,
                     "docs/decisions/food-data-source.md §Contract: kcal is Double? — absent decodes as nil")
        XCTAssertNil(macros.protein,
                     "docs/decisions/food-data-source.md §Contract: protein is Double? — absent decodes as nil")
        XCTAssertNil(macros.fat,
                     "docs/decisions/food-data-source.md §Contract: fat is Double? — absent decodes as nil")
        XCTAssertNil(macros.carbs,
                     "docs/decisions/food-data-source.md §Contract: carbs is Double? — absent decodes as nil")
    }

    func test_foodProduct_decode_notFoundShape_matchesProxyContract() throws {
        let json = jsonData("""
        {
            "found": false,
            "slug": "no-such-product",
            "reason": "no_macros",
            "per100g": {}
        }
        """)
        let product = try XCTContext.runActivity(named: "Decode FoodProduct from /v1/product miss payload") { _ in
            try JSONDecoder().decode(FoodProduct.self, from: json)
        }
        XCTAssertFalse(product.found,
                       "docs/decisions/food-data-source.md §Contract: /v1/product miss shape has found:false")
        XCTAssertNil(product.cached,
                     "docs/decisions/food-data-source.md §Contract: cached is absent from the miss shape — decodes as nil")
        XCTAssertNil(product.name,
                     "docs/decisions/food-data-source.md §Contract: name is absent from the miss shape — decodes as nil")
        XCTAssertNil(product.per100g.kcal,
                     "docs/decisions/food-data-source.md §Contract: per100g fields absent in the miss shape — all nil")
    }

    func test_foodProduct_decode_barcodeHit_nonNullBarcode_matchesProxyContract() throws {
        let json = jsonData("""
        {
            "found": true,
            "cached": false,
            "source": "tk",
            "barcode": "2999300112866",
            "slug": "sushky-malyushky",
            "name": "Сушки Малюшки Розумний вибір",
            "brand": null,
            "per100g": {
                "kcal": 421.0,
                "protein": 9.0,
                "fat": 5.0,
                "carbs": 84.0
            }
        }
        """)
        let product = try XCTContext.runActivity(named: "Decode FoodProduct from /v1/barcode hit — real UA product") { _ in
            try JSONDecoder().decode(FoodProduct.self, from: json)
        }
        XCTAssertTrue(product.found,
                      "docs/decisions/food-data-source.md §Contract: /v1/barcode hit has found:true")
        XCTAssertEqual(product.barcode, "2999300112866",
                       "docs/decisions/food-data-source.md §Contract: /v1/barcode/{ean} response carries the matched barcode field. " +
                           "Real TK barcode from the ADR UA-specific example (internal 29-prefix code).")
        XCTAssertEqual(product.cached, false,
                       "docs/decisions/food-data-source.md §Contract: cached:false means the proxy just parsed TK for the first time")
        XCTAssertEqual(product.per100g.kcal ?? -1, 421.0, accuracy: 0.001,
                       "docs/decisions/food-data-source.md §Contract: real product kcal from ADR UA-specific barcode example")
        XCTAssertEqual(product.per100g.protein ?? -1, 9.0, accuracy: 0.001,
                       "docs/decisions/food-data-source.md §Contract: protein decodes correctly")
        XCTAssertEqual(product.per100g.fat ?? -1, 5.0, accuracy: 0.001,
                       "docs/decisions/food-data-source.md §Contract: fat decodes correctly")
        XCTAssertEqual(product.per100g.carbs ?? -1, 84.0, accuracy: 0.001,
                       "docs/decisions/food-data-source.md §Contract: carbs decodes correctly")
        XCTAssertNil(product.brand,
                     "docs/decisions/food-data-source.md §Contract: brand is null from TK for some products — decodes as nil")
    }

    func test_foodProduct_decode_barcodeMissShape_matchesProxyContract() throws {
        let json = jsonData("""
        {
            "found": false,
            "barcode": "0000000000000",
            "per100g": {}
        }
        """)
        let product = try JSONDecoder().decode(FoodProduct.self, from: json)
        XCTAssertFalse(product.found,
                       "docs/decisions/food-data-source.md §Contract: /v1/barcode miss has found:false")
        XCTAssertEqual(product.barcode, "0000000000000",
                       "docs/decisions/food-data-source.md §Contract: barcode miss shape carries the queried EAN back")
    }

    func test_mapError_http5xx_mapsTo_proxyUnavailable() {
        let af = AFError.responseValidationFailed(
            reason: .unacceptableStatusCode(code: 503)
        )
        let mapped = FoodSearchClient.mapError(af)
        XCTAssertEqual(mapped, .proxyUnavailable,
                       "CLAUDE.md §7.2.5 + FoodSearchClient.mapError: HTTP 503 → .proxyUnavailable. " +
                           "Spec source: 'code >= 500 → .proxyUnavailable'")
    }

    func test_mapError_http500_mapsTo_proxyUnavailable() {
        let af = AFError.responseValidationFailed(
            reason: .unacceptableStatusCode(code: 500)
        )
        let mapped = FoodSearchClient.mapError(af)
        XCTAssertEqual(mapped, .proxyUnavailable,
                       "CLAUDE.md §7.2.5 + FoodSearchClient.mapError: HTTP 500 → .proxyUnavailable. " +
                           "Spec source: 'code >= 500 → .proxyUnavailable'")
    }

    func test_mapError_serializationFailure_mapsTo_malformed() {
        let af = AFError.responseSerializationFailed(reason: .inputDataNilOrZeroLength)
        let mapped = FoodSearchClient.mapError(af)
        XCTAssertEqual(mapped, .malformed,
                       "CLAUDE.md §7.2.5 + FoodSearchClient.mapError: AFError.responseSerializationFailed → .malformed. " +
                           "Spec source: 'case .responseSerializationFailed: return .malformed'")
    }

    func test_mapError_notConnectedToInternet_mapsTo_offline() {
        let urlError = URLError(.notConnectedToInternet)
        let af = AFError.sessionTaskFailed(error: urlError)
        let mapped = FoodSearchClient.mapError(af)
        XCTAssertEqual(mapped, .offline,
                       "CLAUDE.md §7.2.5 + FoodSearchClient.mapError: URLError.notConnectedToInternet → .offline. " +
                           "Spec source: 'offlineCodes = [.notConnectedToInternet, .timedOut, .networkConnectionLost]'")
    }

    func test_mapError_timedOut_mapsTo_offline() {
        let urlError = URLError(.timedOut)
        let af = AFError.sessionTaskFailed(error: urlError)
        let mapped = FoodSearchClient.mapError(af)
        XCTAssertEqual(mapped, .offline,
                       "CLAUDE.md §7.2.5 + FoodSearchClient.mapError: URLError.timedOut → .offline")
    }

    func test_mapError_networkConnectionLost_mapsTo_offline() {
        let urlError = URLError(.networkConnectionLost)
        let af = AFError.sessionTaskFailed(error: urlError)
        let mapped = FoodSearchClient.mapError(af)
        XCTAssertEqual(mapped, .offline,
                       "CLAUDE.md §7.2.5 + FoodSearchClient.mapError: URLError.networkConnectionLost → .offline")
    }

    func test_mapError_cannotFindHost_mapsTo_proxyUnavailable() {
        let urlError = URLError(.cannotFindHost)
        let af = AFError.sessionTaskFailed(error: urlError)
        let mapped = FoodSearchClient.mapError(af)
        XCTAssertEqual(mapped, .proxyUnavailable,
                       "CLAUDE.md §7.2.5 + FoodSearchClient.mapError: URLError.cannotFindHost → .proxyUnavailable " +
                           "(proxy mini-PC DNS name unreachable)")
    }

    func test_mapError_cannotConnectToHost_mapsTo_proxyUnavailable() {
        let urlError = URLError(.cannotConnectToHost)
        let af = AFError.sessionTaskFailed(error: urlError)
        let mapped = FoodSearchClient.mapError(af)
        XCTAssertEqual(mapped, .proxyUnavailable,
                       "CLAUDE.md §7.2.5 + FoodSearchClient.mapError: URLError.cannotConnectToHost → .proxyUnavailable")
    }

    func test_foodSearchError_errorDescription_offline_matchesSpec() {
        let error = FoodSearchError.offline
        XCTAssertEqual(error.errorDescription, "You're offline. Library and Recent still work.",
                       "CLAUDE.md §7.2.5: FoodSearchError.offline localised description must match the user-facing string " +
                           "defined in FoodSearchClient.swift — used in search toast and offloading error display.")
    }

    func test_foodSearchError_errorDescription_proxyUnavailable_matchesSpec() {
        let error = FoodSearchError.proxyUnavailable
        XCTAssertEqual(error.errorDescription, "Couldn't reach the food service. Try again.",
                       "CLAUDE.md §7.2.5: FoodSearchError.proxyUnavailable localised description must match the spec string.")
    }

    func test_foodSearchError_errorDescription_malformed_matchesSpec() {
        let error = FoodSearchError.malformed
        XCTAssertEqual(error.errorDescription, "Got an unexpected response. Try again.",
                       "CLAUDE.md §7.2.5: FoodSearchError.malformed localised description must match the spec string.")
    }

    func test_search_buildsCorrectPath_v1Search() async throws {
        URLProtocolStub.reset()
        let baseURL = "https://caloriest-api.comeodore.services"
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(baseURL)/v1/search"))
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 200, url: anyURL),
             Data("{\"count\":0,\"items\":[]}".utf8))
        }
        let client = FoodSearchClient(baseURL: baseURL, session: stubSession) { "stub-token" }
        _ = try await client.search(query: "banana", page: 0)
        let captured = URLProtocolStub.captured()
        let capturedURL = try XCTUnwrap(
            captured.first?.url,
            "CLAUDE.md §7.2.5: search() must fire exactly one HTTP request"
        )
        XCTContext.runActivity(named: "Assert /v1/search path") { _ in
            XCTAssertEqual(
                capturedURL.path,
                "/v1/search",
                "CLAUDE.md §7.2.5 contract table: GET {base}/v1/search — path must be exactly '/v1/search'"
            )
        }
    }

    func test_search_includesQAndPageQueryItems() async throws {
        URLProtocolStub.reset()
        let baseURL = "https://caloriest-api.comeodore.services"
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(baseURL)/v1/search"))
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 200, url: anyURL),
             Data("{\"count\":0,\"items\":[]}".utf8))
        }
        let client = FoodSearchClient(baseURL: baseURL, session: stubSession) { "stub-token" }
        _ = try await client.search(query: "молоко", page: 2)
        let captured = URLProtocolStub.captured()
        let capturedURL = try XCTUnwrap(captured.first?.url)
        let components = try XCTUnwrap(URLComponents(url: capturedURL, resolvingAgainstBaseURL: false))
        let items = components.queryItems ?? []
        XCTContext.runActivity(named: "Assert q query item") { _ in
            let qItem = items.first { $0.name == "q" }
            XCTAssertEqual(
                qItem?.value, "молоко",
                "CLAUDE.md §7.2.5: GET /v1/search?q={query} — q param must carry the query string verbatim"
            )
        }
        XCTContext.runActivity(named: "Assert page query item") { _ in
            let pageItem = items.first { $0.name == "page" }
            XCTAssertEqual(
                pageItem?.value, "2",
                "CLAUDE.md §7.2.5: GET /v1/search?q={query}&page={page} — page param must carry the page number"
            )
        }
    }

    func test_search_envelope_mixedOldAndNewShapeItems_decodesMacrosOnlyWhenPresent() async throws {
        URLProtocolStub.reset()
        let baseURL = "https://caloriest-api.comeodore.services"
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(baseURL)/v1/search"))
        let envelopeJSON = Data("""
        {
            "query": "молоко",
            "page": 0,
            "count": 2,
            "items": [
                {
                    "id": "1",
                    "slug": "moloko-1-galichyna",
                    "name": "Молоко 1% Галичина",
                    "brand": "Галичина",
                    "kcal100": 38.0,
                    "protein100": 3.2,
                    "fat100": 1.0,
                    "carbs100": 4.7,
                    "unit": "мл",
                    "isLiquid": true
                },
                {
                    "id": "2",
                    "slug": "legacy-old-shape-product",
                    "name": "Legacy Old-Shape Product",
                    "kcal100": 200.0,
                    "unit": "г",
                    "isLiquid": false
                }
            ]
        }
        """.utf8)
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 200, url: anyURL), envelopeJSON)
        }
        let client = FoodSearchClient(baseURL: baseURL, session: stubSession) { "stub-token" }
        let hits = try await client.search(query: "молоко", page: 0)
        XCTAssertEqual(hits.count, 2,
                       "Task spec §1: search() must forward every /v1/search item regardless of macro-key presence")
        let newShapeHit = try XCTUnwrap(hits.first { $0.slug == "moloko-1-galichyna" })
        XCTContext.runActivity(named: "New-shape item decodes all three per-100g macros") { _ in
            XCTAssertEqual(newShapeHit.protein100 ?? -1, 3.2, accuracy: 0.001,
                           "Task spec §1: a /v1/search item WITH protein100/fat100/carbs100 keys decodes them " +
                               "through the full search() → SearchEnvelope → [FoodSearchHit] pipeline.")
            XCTAssertEqual(newShapeHit.fat100 ?? -1, 1.0, accuracy: 0.001)
            XCTAssertEqual(newShapeHit.carbs100 ?? -1, 4.7, accuracy: 0.001)
        }
        let oldShapeHit = try XCTUnwrap(hits.first { $0.slug == "legacy-old-shape-product" })
        XCTContext.runActivity(named: "Old-shape item without macro keys decodes nil for all three, unchanged otherwise") { _ in
            XCTAssertNil(oldShapeHit.protein100,
                        "Task spec §1: an item WITHOUT the macro keys (old proxy payload shape) must decode nil for " +
                            "protein100 — backward compatible, not a decode failure that drops the whole envelope.")
            XCTAssertNil(oldShapeHit.fat100,
                        "Task spec §1: old-shape item must decode nil for fat100.")
            XCTAssertNil(oldShapeHit.carbs100,
                        "Task spec §1: old-shape item must decode nil for carbs100.")
            XCTAssertEqual(oldShapeHit.name, "Legacy Old-Shape Product",
                           "Task spec §1: 'everything else unchanged' — name must still decode for an old-shape item " +
                               "sharing an envelope with a new-shape item.")
            XCTAssertEqual(oldShapeHit.kcal100 ?? -1, 200.0, accuracy: 0.001,
                           "Task spec §1: 'everything else unchanged' — kcal100 must still decode for an old-shape item.")
            XCTAssertEqual(oldShapeHit.isLiquid, false,
                           "Task spec §1: 'everything else unchanged' — isLiquid must still decode for an old-shape item.")
        }
    }

    func test_product_buildsCorrectPath_v1Product() async throws {
        URLProtocolStub.reset()
        let baseURL = "https://caloriest-api.comeodore.services"
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(baseURL)/v1/product"))
        let hitJSON = Data("""
        {"found":true,"cached":true,"source":"tk","per100g":{"kcal":100,"protein":5,"fat":2,"carbs":10}}
        """.utf8)
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 200, url: anyURL), hitJSON)
        }
        let client = FoodSearchClient(baseURL: baseURL, session: stubSession) { "stub-token" }
        _ = try await client.product(slug: "test-slug", name: nil, brand: nil)
        let captured = URLProtocolStub.captured()
        let capturedURL = try XCTUnwrap(captured.first?.url)
        XCTContext.runActivity(named: "Assert /v1/product path") { _ in
            XCTAssertEqual(
                capturedURL.path,
                "/v1/product",
                "CLAUDE.md §7.2.5 contract table: GET {base}/v1/product?slug= — path must be exactly '/v1/product'"
            )
        }
    }

    func test_product_includesNameAndBrandWhenNonNil() async throws {
        URLProtocolStub.reset()
        let baseURL = "https://caloriest-api.comeodore.services"
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(baseURL)/v1/product"))
        let hitJSON = Data("""
        {"found":true,"cached":false,"source":"tk","per100g":{"kcal":200,"protein":8,"fat":3,"carbs":30}}
        """.utf8)
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 200, url: anyURL), hitJSON)
        }
        let client = FoodSearchClient(baseURL: baseURL, session: stubSession) { "stub-token" }
        _ = try await client.product(slug: "moloko-1", name: "Молоко 1%", brand: "Галичина")
        let captured = URLProtocolStub.captured()
        let capturedURL = try XCTUnwrap(captured.first?.url)
        let components = try XCTUnwrap(URLComponents(url: capturedURL, resolvingAgainstBaseURL: false))
        let items = components.queryItems ?? []
        XCTContext.runActivity(named: "Assert slug, name, brand params present") { _ in
            XCTAssertNotNil(
                items.first { $0.name == "slug" },
                "CLAUDE.md §7.2.5: /v1/product must include slug param"
            )
            XCTAssertEqual(
                items.first { $0.name == "name" }?.value, "Молоко 1%",
                "CLAUDE.md §7.2.5: /v1/product includes name only when non-nil — must carry provided name value"
            )
            XCTAssertEqual(
                items.first { $0.name == "brand" }?.value, "Галичина",
                "CLAUDE.md §7.2.5: /v1/product includes brand only when non-nil — must carry provided brand value"
            )
        }
    }

    func test_product_omitsNameAndBrandWhenNil() async throws {
        URLProtocolStub.reset()
        let baseURL = "https://caloriest-api.comeodore.services"
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(baseURL)/v1/product"))
        let hitJSON = Data("""
        {"found":true,"cached":true,"source":"tk","per100g":{"kcal":50,"protein":2,"fat":1,"carbs":5}}
        """.utf8)
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 200, url: anyURL), hitJSON)
        }
        let client = FoodSearchClient(baseURL: baseURL, session: stubSession) { "stub-token" }
        _ = try await client.product(slug: "generic-slug", name: nil, brand: nil)
        let captured = URLProtocolStub.captured()
        let capturedURL = try XCTUnwrap(captured.first?.url)
        let components = try XCTUnwrap(URLComponents(url: capturedURL, resolvingAgainstBaseURL: false))
        let items = components.queryItems ?? []
        XCTContext.runActivity(named: "Assert name and brand params absent when nil") { _ in
            XCTAssertNil(
                items.first { $0.name == "name" },
                "CLAUDE.md §7.2.5: name param must be absent from /v1/product request when name is nil"
            )
            XCTAssertNil(
                items.first { $0.name == "brand" },
                "CLAUDE.md §7.2.5: brand param must be absent from /v1/product request when brand is nil"
            )
        }
    }

    func test_barcode_buildsCorrectPathWithEAN_v1Barcode() async throws {
        URLProtocolStub.reset()
        let baseURL = "https://caloriest-api.comeodore.services"
        let ean = "2999300112866"
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(baseURL)/v1/barcode/\(ean)"))
        let hitJSON = Data("""
        {"found":true,"cached":false,"source":"tk","barcode":"\(ean)","per100g":{"kcal":421,"protein":9,"fat":5,"carbs":84}}
        """.utf8)
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 200, url: anyURL), hitJSON)
        }
        let client = FoodSearchClient(baseURL: baseURL, session: stubSession) { "stub-token" }
        _ = try await client.barcode(ean)
        let captured = URLProtocolStub.captured()
        let capturedURL = try XCTUnwrap(captured.first?.url)
        XCTContext.runActivity(named: "Assert /v1/barcode/{ean} path with exact EAN interpolation") { _ in
            XCTAssertEqual(
                capturedURL.path,
                "/v1/barcode/\(ean)",
                "CLAUDE.md §7.2.5 contract table: GET {base}/v1/barcode/{ean} — " +
                    "path must be '/v1/barcode/' followed by the EAN with no extra slash. " +
                    "EAN used: \(ean) (UA 29-prefix barcode from ADR example)"
            )
        }
    }

    func test_barcode_http404_returnsNil_honestMiss() async throws {
        URLProtocolStub.reset()
        let baseURL = "https://caloriest-api.comeodore.services"
        let ean = "0000000000000"
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(baseURL)/v1/barcode/\(ean)"))
        let missJSON = Data("{\"found\":false,\"per100g\":{}}".utf8)
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 404, url: anyURL), missJSON)
        }
        let client = FoodSearchClient(baseURL: baseURL, session: stubSession) { "stub-token" }
        let result = try await client.barcode(ean)
        XCTAssertNil(
            result,
            "CLAUDE.md §7.2.5: HTTP 404 from /v1/barcode/{ean} is an honest miss — " +
                "must return nil, not throw. Spec: 'A miss returns found:false — never zero-filled (Rule #1 honesty)'. " +
                "caloriest-alamofire §4: .validate(statusCode:[200,404]) then statusCode==404 → nil"
        )
    }

    func test_product_http404_returnsNil_honestMiss() async throws {
        URLProtocolStub.reset()
        let baseURL = "https://caloriest-api.comeodore.services"
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(baseURL)/v1/product"))
        let missJSON = Data("{\"found\":false,\"per100g\":{}}".utf8)
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 404, url: anyURL), missJSON)
        }
        let client = FoodSearchClient(baseURL: baseURL, session: stubSession) { "stub-token" }
        let result = try await client.product(slug: "no-such-product", name: nil, brand: nil)
        XCTAssertNil(
            result,
            "CLAUDE.md §7.2.5: HTTP 404 from /v1/product is an honest miss — " +
                "must return nil, not throw. Spec: 'A miss returns found:false — never zero-filled (Rule #1 honesty)'. " +
                "caloriest-alamofire §4: .validate(statusCode:[200,404]) then statusCode==404 → nil"
        )
    }

    func test_foodProduct_decode_liquidPayload_isLiquidTrueAndUnitMl_perProxyContract() throws {
        let json = jsonData("""
        {
            "found": true,
            "cached": true,
            "source": "tk",
            "slug": "moloko-1-galichyna",
            "name": "Молоко 1% Галичина",
            "brand": "Галичина",
            "isLiquid": true,
            "unit": "мл",
            "per100g": {
                "kcal": 38.0,
                "protein": 3.0,
                "fat": 1.0,
                "carbs": 4.9
            }
        }
        """)
        let product = try XCTContext.runActivity(named: "Decode FoodProduct liquid payload from /v1/product") { _ in
            try JSONDecoder().decode(FoodProduct.self, from: json)
        }
        XCTAssertEqual(
            product.isLiquid,
            true,
            "CLAUDE.md §7.2.5 + isLiquid spec: FoodProduct.isLiquid must decode as true from liquid proxy payload. " +
                "Catches: ignoring the isLiquid field, or returning false for a true value"
        )
        XCTAssertEqual(
            product.unit,
            "мл",
            "CLAUDE.md §7.2.5 + isLiquid spec: FoodProduct.unit must decode from the proxy payload. " +
                "Catches: unit field being lost in decoding"
        )
    }

    func test_foodProduct_decode_solidPayload_isLiquidFalseAndUnitG_perProxyContract() throws {
        let json = jsonData("""
        {
            "found": true,
            "cached": true,
            "source": "tk",
            "slug": "ovsyanka-galicka",
            "name": "Вівсянка Галицька",
            "brand": "Галичина",
            "isLiquid": false,
            "unit": "г",
            "per100g": {
                "kcal": 352.0,
                "protein": 11.0,
                "fat": 7.0,
                "carbs": 60.0
            }
        }
        """)
        let product = try JSONDecoder().decode(FoodProduct.self, from: json)
        XCTAssertEqual(
            product.isLiquid,
            false,
            "CLAUDE.md §7.2.5 + isLiquid spec: FoodProduct.isLiquid must decode as false from solid proxy payload. " +
                "Catches: treating any isLiquid present as true"
        )
        XCTAssertEqual(
            product.unit,
            "г",
            "CLAUDE.md §7.2.5 + isLiquid spec: FoodProduct.unit='г' must decode for a solid product"
        )
    }

    func test_foodProduct_decode_legacyPayloadWithoutIsLiquidOrUnit_bothDecodedAsNil_perProxyContract() throws {
        let json = jsonData("""
        {
            "found": true,
            "cached": true,
            "source": "tk",
            "slug": "legacy-product",
            "name": "Legacy Product",
            "per100g": {
                "kcal": 200.0,
                "protein": 10.0,
                "fat": 5.0,
                "carbs": 25.0
            }
        }
        """)
        let product = try JSONDecoder().decode(FoodProduct.self, from: json)
        XCTAssertNil(
            product.isLiquid,
            "CLAUDE.md §7.2.5 + isLiquid spec: absent isLiquid key in legacy proxy payload decodes as nil. " +
                "Absent ≡ solid/g per spec. " +
                "Catches: a default-false shim that overrides nil semantics"
        )
        XCTAssertNil(
            product.unit,
            "CLAUDE.md §7.2.5: absent unit key in legacy proxy payload decodes as nil. " +
                "Catches: a hardcoded 'г' default replacing the optional nil"
        )
    }

    func test_foodSearchHit_decode_isLiquidTrue_unit_ml_perProxyContract() throws {
        let json = jsonData("""
        {
            "id": "7",
            "slug": "kefir-25-galichyna",
            "name": "Кефір 2.5%",
            "brand": "Галичина",
            "kcal100": 51.0,
            "unit": "мл",
            "isLiquid": true,
            "imageURL": "https://cdn.zakaz.ua/images/kefir-25.jpg"
        }
        """)
        let hit = try JSONDecoder().decode(FoodSearchHit.self, from: json)
        XCTAssertEqual(
            hit.isLiquid,
            true,
            "CLAUDE.md §7.2.5 + isLiquid spec: FoodSearchHit.isLiquid must decode as true for a liquid search hit. " +
                "Catches: isLiquid being treated as nil/false for search results"
        )
        XCTAssertEqual(
            hit.unit,
            "мл",
            "CLAUDE.md §7.2.5: FoodSearchHit.unit must decode 'мл' for a liquid product"
        )
    }

    func test_bearerHeaders_tokenProviderReturnsNil_search_throwsOffline() async throws {
        let baseURL = "https://caloriest-api.comeodore.services"
        let client = FoodSearchClient(baseURL: baseURL) { nil }
        do {
            _ = try await client.search(query: "banana", page: 0)
            XCTFail("Expected FoodSearchError.offline — nil tokenProvider must throw before any network call. " +
                "CLAUDE.md §7.2.5/§7.8: bearerHeaders() guard let token else throw .offline")
        } catch let error as FoodSearchError {
            XCTAssertEqual(
                error,
                .offline,
                "CLAUDE.md §7.2.5: tokenProvider returning nil means no authenticated user → " +
                    "bearerHeaders() throws .offline. " +
                    "Catches: not throwing, or throwing .proxyUnavailable/.unknown instead"
            )
        }
    }

    func test_bearerHeaders_tokenProviderThrows_search_throwsOffline() async throws {
        struct StubTokenError: Error {}
        let baseURL = "https://caloriest-api.comeodore.services"
        let client = FoodSearchClient(baseURL: baseURL) { throw StubTokenError() }
        do {
            _ = try await client.search(query: "banana", page: 0)
            XCTFail("Expected FoodSearchError.offline — throwing tokenProvider must be wrapped as .offline. " +
                "CLAUDE.md §7.2.5: bearerHeaders() catch { throw FoodSearchError.offline }")
        } catch let error as FoodSearchError {
            XCTAssertEqual(
                error,
                .offline,
                "CLAUDE.md §7.2.5: tokenProvider throwing an error must be caught and re-thrown as " +
                    "FoodSearchError.offline — not propagated as the inner StubTokenError. " +
                    "Catches: re-throwing the inner error verbatim instead of wrapping"
            )
        }
    }

    func test_search_withToken_requestCarriesAuthorizationBearerHeader() async throws {
        URLProtocolStub.reset()
        let baseURL = "https://caloriest-api.comeodore.services"
        let token = "firebase-id-token-abc123"
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(baseURL)/v1/search"))
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 200, url: anyURL),
             Data("{\"count\":0,\"items\":[]}".utf8))
        }
        let client = FoodSearchClient(baseURL: baseURL, session: stubSession) { token }
        _ = try await client.search(query: "banana", page: 0)
        let captured = URLProtocolStub.captured()
        let request = try XCTUnwrap(
            captured.first,
            "CLAUDE.md §7.2.5: search() must fire exactly one HTTP request when token is present"
        )
        XCTContext.runActivity(named: "Assert Authorization: Bearer <token> on /v1/search") { _ in
            let authHeader = request.allHTTPHeaderFields?["Authorization"]
            XCTAssertEqual(
                authHeader,
                "Bearer \(token)",
                "CLAUDE.md §7.2.5/§7.8: non-nil token → Authorization: Bearer <token> on /v1/search. " +
                    "Catches: missing header, wrong scheme (Token vs Bearer), wrong header key"
            )
        }
    }

    func test_product_withToken_requestCarriesAuthorizationBearerHeader() async throws {
        URLProtocolStub.reset()
        let baseURL = "https://caloriest-api.comeodore.services"
        let token = "firebase-id-token-xyz789"
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(baseURL)/v1/product"))
        let hitJSON = Data("""
        {"found":true,"cached":true,"source":"tk","per100g":{"kcal":100,"protein":5,"fat":2,"carbs":10}}
        """.utf8)
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 200, url: anyURL), hitJSON)
        }
        let client = FoodSearchClient(baseURL: baseURL, session: stubSession) { token }
        _ = try await client.product(slug: "test-slug", name: nil, brand: nil)
        let captured = URLProtocolStub.captured()
        let request = try XCTUnwrap(captured.first)
        XCTContext.runActivity(named: "Assert Authorization: Bearer <token> on /v1/product") { _ in
            let authHeader = request.allHTTPHeaderFields?["Authorization"]
            XCTAssertEqual(
                authHeader,
                "Bearer \(token)",
                "CLAUDE.md §7.2.5: non-nil token → Authorization: Bearer <token> on /v1/product. " +
                    "Catches: /v1/product forgetting to call bearerHeaders()"
            )
        }
    }

    func test_barcode_withToken_requestCarriesAuthorizationBearerHeader() async throws {
        URLProtocolStub.reset()
        let baseURL = "https://caloriest-api.comeodore.services"
        let ean = "2999300112866"
        let token = "firebase-id-token-barcode"
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(baseURL)/v1/barcode/\(ean)"))
        let hitJSON = Data("""
        {"found":true,"cached":false,"source":"tk","barcode":"\(ean)","per100g":{"kcal":421,"protein":9,"fat":5,"carbs":84}}
        """.utf8)
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 200, url: anyURL), hitJSON)
        }
        let client = FoodSearchClient(baseURL: baseURL, session: stubSession) { token }
        _ = try await client.barcode(ean)
        let captured = URLProtocolStub.captured()
        let request = try XCTUnwrap(captured.first)
        XCTContext.runActivity(named: "Assert Authorization: Bearer <token> on /v1/barcode/{ean}") { _ in
            let authHeader = request.allHTTPHeaderFields?["Authorization"]
            XCTAssertEqual(
                authHeader,
                "Bearer \(token)",
                "CLAUDE.md §7.2.5: non-nil token → Authorization: Bearer <token> on /v1/barcode/{ean}. " +
                    "Catches: /v1/barcode forgetting to call bearerHeaders() via fetchProduct"
            )
        }
    }

    func test_aiLookup_withToken_requestCarriesAuthorizationBearerHeader() async throws {
        URLProtocolStub.reset()
        let baseURL = "https://caloriest-api.comeodore.services"
        let token = "firebase-id-token-ai"
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(baseURL)/v1/ai"))
        let hitJSON = Data("""
        {
            "found": true, "cached": false, "source": "gemini",
            "slug": "banana", "name": "Banana",
            "per100g": {"kcal": 89, "protein": 1.1, "fat": 0.3, "carbs": 23.0}
        }
        """.utf8)
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 200, url: anyURL), hitJSON)
        }
        let client = FoodSearchClient(baseURL: baseURL, session: stubSession) { token }
        _ = try await client.aiLookup(query: "banana")
        let captured = URLProtocolStub.captured()
        let request = try XCTUnwrap(captured.first)
        XCTContext.runActivity(named: "Assert Authorization: Bearer <token> on /v1/ai") { _ in
            let authHeader = request.allHTTPHeaderFields?["Authorization"]
            XCTAssertEqual(
                authHeader,
                "Bearer \(token)",
                "CLAUDE.md §7.2.5: non-nil token → Authorization: Bearer <token> on /v1/ai. " +
                    "Catches: /v1/ai forgetting to call bearerHeaders()"
            )
        }
    }
}
