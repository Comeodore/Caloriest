@preconcurrency import Alamofire
import Foundation
import XCTest
@testable import Caloriest

@MainActor
final class FoodSearchClientTests: BaseTestCase {

    private func jsonData(_ string: String) -> Data {
        Data(string.utf8)
    }

    func test_foodSearchHit_decode_allFields() throws {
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
            "isLiquid": true,
            "imageURL": "https://cdn.zakaz.ua/images/moloko-1-galichyna.jpg"
        }
        """)
        let hit = try XCTContext.runActivity(named: "Decode FoodSearchHit from /v1/search items element") { _ in
            try JSONDecoder().decode(FoodSearchHit.self, from: json)
        }
        XCTAssertEqual(hit.slug, "moloko-1-galichyna",
                       "slug is the stable product key used by /v1/product")
        XCTAssertEqual(hit.name, "Молоко 1% Галичина",
                       "name field must decode")
        XCTAssertEqual(hit.brand, "Галичина",
                       "brand field must decode when present")
        XCTAssertEqual(hit.kcal100 ?? -1, 38.0, accuracy: 0.001,
                       "kcal100 (Double?) must decode from JSON number")
        XCTAssertEqual(hit.protein100 ?? -1, 3.2, accuracy: 0.001,
                       "protein100 must decode its value. Catches: field dropped, renamed, or mapped from the " +
                           "wrong JSON key (e.g. reading fat100's value into protein100).")
        XCTAssertEqual(hit.fat100 ?? -1, 1.0, accuracy: 0.001,
                       "fat100 must decode its value. Catches: field dropped or swapped with another macro key.")
        XCTAssertEqual(hit.carbs100 ?? -1, 4.7, accuracy: 0.001,
                       "carbs100 must decode its value. Catches: field dropped or swapped with another macro key.")
        XCTAssertEqual(hit.isLiquid, true,
                       "isLiquid (Bool) must decode")
        XCTAssertEqual(hit.imageURL, "https://cdn.zakaz.ua/images/moloko-1-galichyna.jpg",
                       "imageURL is the direct address of the shop's picture. Catches: field renamed but not " +
                           "re-decoded, or the value being dropped/truncated.")
    }

    func test_foodSearchHit_decode_missingFields_stayNil() throws {
        let json = jsonData("""
        {
            "slug": "minimal-slug",
            "name": "Minimal Product"
        }
        """)
        let hit = try JSONDecoder().decode(FoodSearchHit.self, from: json)
        XCTAssertNil(hit.brand,
                     "brand is optional")
        XCTAssertNil(hit.kcal100,
                     "kcal100 is optional")
        XCTAssertNil(hit.protein100,
                     "A product whose shop gives no protein must decode protein100 as nil. Catches: a non-optional " +
                         "decode crashing, or a default-zero substitution.")
        XCTAssertNil(hit.fat100,
                     "Unknown fat must decode as nil, never 0.")
        XCTAssertNil(hit.carbs100,
                     "Unknown carbs must decode as nil, never 0.")
        XCTAssertNil(hit.isLiquid,
                     "isLiquid is optional")
        XCTAssertNil(hit.imageURL,
                     "imageURL is String? — an absent key (e.g. a product with no retailer photo) must decode as " +
                         "nil, never an empty string or a crash.")
    }

    func test_foodProduct_decode_barcodeHit() throws {
        let json = jsonData("""
        {
            "found": true,
            "source": "zakaz",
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
                      "/v1/barcode hit has found:true")
        XCTAssertEqual(product.barcode, "2999300112866",
                       "/v1/barcode/{ean} response carries the matched barcode field.")
        XCTAssertEqual(product.per100g.kcal ?? -1, 421.0, accuracy: 0.001,
                       "The kcal of the real UA product must decode")
        XCTAssertEqual(product.per100g.protein ?? -1, 9.0, accuracy: 0.001,
                       "protein decodes correctly")
        XCTAssertEqual(product.per100g.fat ?? -1, 5.0, accuracy: 0.001,
                       "fat decodes correctly")
        XCTAssertEqual(product.per100g.carbs ?? -1, 84.0, accuracy: 0.001,
                       "carbs decodes correctly")
        XCTAssertNil(product.brand,
                     "brand is null for some products — decodes as nil")
    }

    func test_search_includesQAndPageQueryItems() async throws {
        URLProtocolStub.reset()
        let baseURL = "https://caloriest-api.comeodore.services"
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(baseURL)/v1/search"))
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 200, url: anyURL),
             Data("{\"items\":[]}".utf8))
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
                "GET /v1/search?q={query} — q param must carry the query string verbatim"
            )
        }
        XCTContext.runActivity(named: "Assert page query item") { _ in
            let pageItem = items.first { $0.name == "page" }
            XCTAssertEqual(
                pageItem?.value, "2",
                "GET /v1/search?q={query}&page={page} — page param must carry the page number"
            )
        }
    }

    func test_product_asksTheProductRoute() async throws {
        URLProtocolStub.reset()
        let baseURL = "https://caloriest-api.comeodore.services"
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(baseURL)/v1/product"))
        let hitJSON = Data("""
        {"found":true,"source":"zakaz","per100g":{"kcal":100,"protein":5,"fat":2,"carbs":10}}
        """.utf8)
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 200, url: anyURL), hitJSON)
        }
        let client = FoodSearchClient(baseURL: baseURL, session: stubSession) { "stub-token" }
        _ = try await client.product(slug: "test-slug")
        let captured = URLProtocolStub.captured()
        let capturedURL = try XCTUnwrap(captured.first?.url)
        XCTContext.runActivity(named: "Assert /v1/product path") { _ in
            XCTAssertEqual(
                capturedURL.path,
                "/v1/product",
                "GET {base}/v1/product?slug= — path must be exactly '/v1/product'"
            )
        }
    }

    func test_barcode_asksTheBarcodeRoute_withTheCodeInThePath() async throws {
        URLProtocolStub.reset()
        let baseURL = "https://caloriest-api.comeodore.services"
        let ean = "2999300112866"
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(baseURL)/v1/barcode/\(ean)"))
        let hitJSON = Data("""
        {"found":true,"source":"zakaz","barcode":"\(ean)","per100g":{"kcal":421,"protein":9,"fat":5,"carbs":84}}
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
                "GET {base}/v1/barcode/{ean} — path must be '/v1/barcode/' followed by the EAN with no extra slash. " +
                    "EAN used: \(ean) (a real UA 29-prefix barcode)"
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
            "HTTP 404 from /v1/barcode/{ean} is an honest miss — must return nil, not throw. Honest numbers: a miss " +
                "is never zero-filled. The client validates statusCode in [200,404], then 404 → nil"
        )
    }

    func test_search_withoutASession_asksToSignInAgain() async throws {
        let baseURL = "https://caloriest-api.comeodore.services"
        let client = FoodSearchClient(baseURL: baseURL) { nil }
        do {
            _ = try await client.search(query: "banana", page: 0)
            XCTFail("Expected ProxyError.signInAgain — nil tokenProvider must throw before any network call. " +
                "bearerHeaders(): guard let token else throw .signInAgain")
        } catch let error as ProxyError {
            XCTAssertEqual(
                error,
                .signInAgain,
                "tokenProvider returning nil means no authenticated user → bearerHeaders() throws .signInAgain. " +
                    "Catches: not throwing, or throwing another error instead"
            )
        }
    }

    func test_search_withToken_requestCarriesAuthorizationBearerHeader() async throws {
        URLProtocolStub.reset()
        let baseURL = "https://caloriest-api.comeodore.services"
        let token = "session-token-abc123"
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(baseURL)/v1/search"))
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 200, url: anyURL),
             Data("{\"items\":[]}".utf8))
        }
        let client = FoodSearchClient(baseURL: baseURL, session: stubSession) { token }
        _ = try await client.search(query: "banana", page: 0)
        let captured = URLProtocolStub.captured()
        let request = try XCTUnwrap(
            captured.first,
            "search() must fire exactly one HTTP request when token is present"
        )
        XCTContext.runActivity(named: "Assert Authorization: Bearer <token> on /v1/search") { _ in
            let authHeader = request.allHTTPHeaderFields?["Authorization"]
            XCTAssertEqual(
                authHeader,
                "Bearer \(token)",
                "Non-nil token → Authorization: Bearer <token> on /v1/search. Catches: missing header, wrong scheme " +
                    "(Token vs Bearer), wrong header key"
            )
        }
    }
}
