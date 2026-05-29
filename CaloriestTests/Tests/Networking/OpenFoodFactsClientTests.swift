@preconcurrency import Alamofire
import Foundation
import XCTest
@testable import Caloriest

@MainActor
final class OpenFoodFactsClientTests: BaseTestCase {

    override func setUpWithError() throws {
        try super.setUpWithError()
        URLProtocolStub.reset()
    }

    override func tearDownWithError() throws {
        URLProtocolStub.reset()
        try super.tearDownWithError()
    }

    private func makeClient(throttle: SearchThrottle = SearchThrottle(limit: 10, window: 60)) -> OpenFoodFactsClient {
        OpenFoodFactsClient(session: URLProtocolStub.makeStubbedSession(), throttle: throttle)
    }

    private func okProductJSON(barcode: String = "X", productName: String = "Stub Product", kcal: Double = 100) -> Data {
        let json = """
        {
            "code": "\(barcode)",
            "status": 1,
            "status_verbose": "product found",
            "product": {
                "code": "\(barcode)",
                "product_name": "\(productName)",
                "product_name_en": "\(productName)",
                "brands": "Stub Brand",
                "nutriments": {
                    "energy-kcal_100g": \(kcal),
                    "proteins_100g": 5,
                    "fat_100g": 3,
                    "carbohydrates_100g": 12
                }
            }
        }
        """
        return Data(json.utf8)
    }

    private func notFoundProductJSON(barcode: String) -> Data {
        let json = """
        {
            "code": "\(barcode)",
            "status": 0,
            "status_verbose": "product not found",
            "product": null
        }
        """
        return Data(json.utf8)
    }

    private func emptySearchJSON() -> Data {
        let json = """
        {"count":0,"page":1,"page_size":20,"page_count":0,"products":[],"skip":0}
        """
        return Data(json.utf8)
    }

    func test_product_buildsCorrectURL_includesFieldsParam_perSchema7_2_5() async throws {
        URLProtocolStub.setHandler { request in
            let url = try XCTUnwrap(request.url)
            return (URLProtocolStub.makeResponse(statusCode: 200, url: url), self.okProductJSON(barcode: "3017624010701"))
        }
        let client = makeClient()
        _ = try await client.product(barcode: "3017624010701")

        let captured = try XCTUnwrap(URLProtocolStub.captured().first)
        let url = try XCTUnwrap(captured.url)
        XCTAssertEqual(url.host, "world.openfoodfacts.org",
                       "CLAUDE.md §7.2.5: product endpoint host is world.openfoodfacts.org")
        XCTAssertEqual(url.path, "/api/v2/product/3017624010701.json",
                       "CLAUDE.md §7.2.5: 'GET https://world.openfoodfacts.org/api/v2/product/{barcode}.json' — " +
                           "v2 is documented stable; v3 is still in active development")

        let comps = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let fieldsItem = comps.queryItems?.first { $0.name == "fields" }
        XCTAssertNotNil(fieldsItem,
                        "CLAUDE.md §7.2.5: 'Always pass fields=… — without it a product response is ~30 KB, breaks cellular UX'. " +
                            "The fields= query item is mandatory.")
        XCTAssertEqual(fieldsItem?.value,
                       "code,product_name,product_name_en,brands,nutriments,serving_size,serving_quantity,image_small_url",
                       "CLAUDE.md §7.2.5: documented field list is " +
                           "'code,product_name,product_name_en,brands,nutriments,serving_size,serving_quantity,image_small_url'")
    }

    func test_product_setsUserAgentHeader_perSchema3_and_7_2_5() async throws {
        URLProtocolStub.setHandler { request in
            let url = try XCTUnwrap(request.url)
            return (URLProtocolStub.makeResponse(statusCode: 200, url: url), self.okProductJSON())
        }
        let client = makeClient()
        _ = try await client.product(barcode: "X")

        let captured = try XCTUnwrap(URLProtocolStub.captured().first)
        XCTAssertEqual(captured.value(forHTTPHeaderField: "User-Agent"), "Caloriest/1.0 (hello@caloriest.app)",
                       "CLAUDE.md §3 + §7.2.5: 'Open Food Facts called directly from iOS with User-Agent Caloriest/1.0 (hello@caloriest.app)'. " +
                           "Set once via OFFInterceptor (RequestAdapter), not per call. Spec source: caloriest-alamofire §2.")
    }

    func test_search_buildsCorrectURL_perSchema7_2_5() async throws {
        URLProtocolStub.setHandler { request in
            let url = try XCTUnwrap(request.url)
            return (URLProtocolStub.makeResponse(statusCode: 200, url: url), self.emptySearchJSON())
        }
        let client = makeClient()
        _ = try await client.search(query: "milk", pageSize: 20)

        let captured = try XCTUnwrap(URLProtocolStub.captured().first)
        let url = try XCTUnwrap(captured.url)
        XCTAssertEqual(url.host, "world.openfoodfacts.org",
                       "CLAUDE.md §7.2.5: search endpoint host is world.openfoodfacts.org")
        XCTAssertEqual(url.path, "/cgi/search.pl",
                       "CLAUDE.md §7.2.5: 'GET https://world.openfoodfacts.org/cgi/search.pl' is canonical as of May 2026. " +
                           "Search-a-licious (search.openfoodfacts.org) is v0.1.0 beta — track, don't migrate.")

        let comps = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let items = Dictionary(uniqueKeysWithValues: (comps.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        XCTAssertEqual(items["search_terms"], "milk",
                       "CLAUDE.md §7.2.5: search_terms={encoded} query is the user's typed value")
        XCTAssertEqual(items["search_simple"], "1",
                       "CLAUDE.md §7.2.5: search_simple=1 per the documented endpoint shape")
        XCTAssertEqual(items["action"], "process",
                       "CLAUDE.md §7.2.5: action=process per the documented endpoint shape")
        XCTAssertEqual(items["json"], "1",
                       "CLAUDE.md §7.2.5: json=1 per the documented endpoint shape (returns JSON, not HTML)")
        XCTAssertEqual(items["page_size"], "20",
                       "CLAUDE.md §7.2.5: 'v1 stops at page_size = 20 and does not implement infinite scroll'")
        XCTAssertEqual(items["fields"],
                       "code,product_name,product_name_en,brands,nutriments,image_small_url",
                       "CLAUDE.md §7.2.5: search fields list is " +
                           "'code,product_name,product_name_en,brands,nutriments,image_small_url' " +
                           "(no serving_size/serving_quantity since those aren't needed for the search row UI)")
    }

    func test_product_status0_throwsNotFound_perSchema7_2_5() async {
        URLProtocolStub.setHandler { request in
            let url = try XCTUnwrap(request.url)
            return (URLProtocolStub.makeResponse(statusCode: 200, url: url), self.notFoundProductJSON(barcode: "deadbeef"))
        }
        let client = makeClient()
        do {
            _ = try await client.product(barcode: "deadbeef")
            XCTFail("CLAUDE.md §7.2.5: 'HTTP code is always 200, including for not-found. " +
                "Branch on decoded.status == 1, never on HTTP code'. " +
                "Expected OFFError.notFound when payload returns status: 0, but got success.")
        } catch let off as OFFError {
            guard case let .notFound(barcode) = off else {
                XCTFail("CLAUDE.md §7.2.5: expected OFFError.notFound, got \(off)"); return
            }
            XCTAssertEqual(barcode, "deadbeef",
                           "CLAUDE.md §7.2.5: not-found error carries the original barcode for the 'Couldn't find barcode {ean}.' message")
        } catch {
            XCTFail("CLAUDE.md §7.2.5: expected OFFError.notFound, got \(error)")
        }
    }

    func test_product_status1_returnsDecodedResponse_perSchema7_2_5() async throws {
        URLProtocolStub.setHandler { request in
            let url = try XCTUnwrap(request.url)
            let body = self.okProductJSON(barcode: "X", productName: "Nutella", kcal: 539)
            return (URLProtocolStub.makeResponse(statusCode: 200, url: url), body)
        }
        let client = makeClient()
        let response = try await client.product(barcode: "X")
        XCTAssertEqual(response.status, 1,
                       "CLAUDE.md §7.2.5: 'Branch on decoded.status == 1' — happy path returns status 1")
        XCTAssertEqual(response.product?.productName, "Nutella",
                       "CLAUDE.md §7.2.5: OFF product_name is decoded into OFFProduct.productName")
        XCTAssertEqual(response.product?.nutriments?.energyKcal100g, 539,
                       "CLAUDE.md §7.2.5: hyphenated energy-kcal_100g key decodes into OFFNutriments.energyKcal100g")
    }

    func test_product_http429_mapsTo_rateLimited_perSchema7_2_5() async {
        URLProtocolStub.setHandler { request in
            let url = try XCTUnwrap(request.url)
            return (URLProtocolStub.makeResponse(statusCode: 429, url: url), Data())
        }
        let client = makeClient()
        do {
            _ = try await client.product(barcode: "X")
            XCTFail("CLAUDE.md §7.2.5: HTTP 429 must throw OFFError.rateLimited, got success")
        } catch let off as OFFError {
            guard case .rateLimited = off else {
                XCTFail("CLAUDE.md §7.2.5: 'On HTTP 429 / 503 (per-IP or global), Alamofire surfaces it as " +
                    "AFError.responseValidationFailed(.unacceptableStatusCode) — map to … rateLimited'. Got \(off).")
                return
            }
        } catch {
            XCTFail("Expected OFFError.rateLimited for HTTP 429, got \(error)")
        }
    }

    func test_product_http503_mapsTo_rateLimited_perSchema7_2_5() async {
        URLProtocolStub.setHandler { request in
            let url = try XCTUnwrap(request.url)
            return (URLProtocolStub.makeResponse(statusCode: 503, url: url), Data())
        }
        let client = makeClient()
        do {
            _ = try await client.product(barcode: "X")
            XCTFail("CLAUDE.md §7.2.5: HTTP 503 must throw OFFError.rateLimited, got success")
        } catch let off as OFFError {
            guard case .rateLimited = off else {
                XCTFail("CLAUDE.md §7.2.5: HTTP 503 (service overloaded) maps to .rateLimited alongside 429. Got \(off).")
                return
            }
        } catch {
            XCTFail("Expected OFFError.rateLimited for HTTP 503, got \(error)")
        }
    }

    func test_product_http500_mapsTo_transport_perSchema7_2_5() async {
        URLProtocolStub.setHandler { request in
            let url = try XCTUnwrap(request.url)
            return (URLProtocolStub.makeResponse(statusCode: 500, url: url), Data())
        }
        let client = makeClient()
        do {
            _ = try await client.product(barcode: "X")
            XCTFail("CLAUDE.md §7.2.5: HTTP 500 must throw, got success")
        } catch let off as OFFError {
            guard case .transport = off else {
                XCTFail("CLAUDE.md §7.2.5 / caloriest-alamofire §6: HTTP 500 is NOT on the rate-limit signal list " +
                    "(only 429 and 503 are); it maps to OFFError.transport(message:). Got \(off).")
                return
            }
        } catch {
            XCTFail("Expected OFFError.transport for HTTP 500, got \(error)")
        }
    }

    func test_product_urlErrorNotConnected_mapsTo_offline_perSchema7_2_5() async {
        URLProtocolStub.setHandler { _ in
            throw URLError(.notConnectedToInternet)
        }
        let client = makeClient()
        do {
            _ = try await client.product(barcode: "X")
            XCTFail("CLAUDE.md §7.2.5: URLError.notConnectedToInternet must throw OFFError.offline, got success")
        } catch let off as OFFError {
            guard case .offline = off else {
                XCTFail(
                    "caloriest-alamofire §6: '[.notConnectedToInternet, .timedOut, .networkConnectionLost] map to .offline'. Got \(off)."
                )
                return
            }
        } catch {
            XCTFail("Expected OFFError.offline for URLError.notConnectedToInternet, got \(error)")
        }
    }

    func test_appendingLocalizedNameField_enLocale_returnsBaseFieldsUnchanged_perSchema7_2_5() {
        let baseFields = "code,product_name,product_name_en,brands,nutriments"
        let result = OpenFoodFactsClient.appendingLocalizedNameField(to: baseFields)
        if OFFProduct.localizedProductNameKey == "product_name_en" || OFFProduct.localizedProductNameKey == nil {
            XCTAssertEqual(result, baseFields,
                           "CLAUDE.md §7.2.5 + OpenFoodFactsClient.appendingLocalizedNameField: " +
                               "When localizedProductNameKey is 'product_name_en' (device lang = en) or nil (no language code), " +
                               "the function returns baseFields unchanged — appending 'product_name_en' again would create a " +
                               "duplicate ?fields param and waste bandwidth. Spec source: " +
                               "'if localizedKey == product_name_en { return baseFields }' in appendingLocalizedNameField.")
        }
    }

    func test_appendingLocalizedNameField_nonEnLocale_appendsLocalizedKey_perSchema7_2_5() {
        guard let localizedKey = OFFProduct.localizedProductNameKey, localizedKey != "product_name_en" else {
            return
        }
        let baseFields = "code,product_name,product_name_en,brands,nutriments"
        let result = OpenFoodFactsClient.appendingLocalizedNameField(to: baseFields)
        XCTAssertEqual(result, "\(baseFields),\(localizedKey)",
                       "CLAUDE.md §7.2.5: For a non-en device locale, the client appends ',product_name_{lang}' to " +
                           "the ?fields= parameter so the OFF API returns the localized product name in its response. " +
                           "Spec source: OFFProduct.localizedProductNameKey = 'product_name_{lang}' (device language); " +
                           "OpenFoodFactsClient.appendingLocalizedNameField returns '\\(baseFields),\\(localizedKey)'.")
    }

    func test_productFields_containsProductNameEn_perSchema7_2_5() {
        let fields = OpenFoodFactsClient.productFields
        XCTAssertTrue(fields.contains("product_name_en"),
                      "CLAUDE.md §7.2.5: productFields must always include product_name_en as the English fallback rung " +
                          "in the name ladder — both the base field list and any appended localized key coexist.")
        XCTAssertTrue(fields.contains("product_name,"),
                      "CLAUDE.md §7.2.5: productFields must include product_name for the third fallback rung.")
        XCTAssertTrue(fields.contains("serving_size"),
                      "CLAUDE.md §7.2.5: productFields includes serving_size (barcode lookup needs serving info).")
    }

    func test_searchFields_doesNotContainServingSize_perSchema7_2_5() {
        let fields = OpenFoodFactsClient.searchFields
        XCTAssertFalse(fields.contains("serving_size"),
                       "CLAUDE.md §7.2.5: searchFields does NOT include serving_size or serving_quantity — those fields " +
                           "are only needed for the portion picker (barcode lookup path), not for the search-row UI.")
        XCTAssertTrue(fields.contains("product_name_en"),
                      "CLAUDE.md §7.2.5: searchFields includes product_name_en for the name ladder fallback.")
    }

    func test_search_throttleExhausted_throwsRateLimited_withoutHittingNetwork_perSchema7_6() async {
        URLProtocolStub.setHandler { _ in
            XCTFail("CLAUDE.md §7.6 + caloriest-alamofire §5: 'A single actor SearchThrottle enforces a 10-search/min sliding window " +
                "before any request leaves the client (acts as a pre-flight gate)'. The throttle MUST deny BEFORE the URL request fires.")
            throw URLError(.unknown)
        }
        let client = makeClient(throttle: SearchThrottle(limit: 0, window: 60))
        do {
            _ = try await client.search(query: "milk", pageSize: 20)
            XCTFail("CLAUDE.md §7.6: throttle.reserve() returning false must throw OFFError.rateLimited, got success")
        } catch let off as OFFError {
            guard case .rateLimited = off else {
                XCTFail("CLAUDE.md §7.2.5: 'guard await throttle.reserve() else { throw OFFError.rateLimited }' " +
                    "(OpenFoodFactsClient.search lines 79). Got \(off).")
                return
            }
        } catch {
            XCTFail("Expected OFFError.rateLimited from exhausted throttle, got \(error)")
        }
        XCTAssertTrue(URLProtocolStub.captured().isEmpty,
                      "CLAUDE.md §7.6: pre-flight throttle gate fires BEFORE any HTTP request leaves the client. " +
                          "URLProtocolStub.captured() must be empty when reserve() denies.")
    }
}
