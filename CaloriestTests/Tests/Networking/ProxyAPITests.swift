import XCTest
@testable import Caloriest

@MainActor
final class ProxyAPITests: BaseTestCase {

    func test_baseURL_matchesSpecDefinedHost_expectedFromSpec() {
        XCTAssertEqual(
            ProxyAPI.baseURL,
            "https://caloriest-api.comeodore.services",
            "CLAUDE.md §7.2.5: proxy base URL is 'https://caloriest-api.comeodore.services'. " +
                "Catches: host typo, scheme downgrade to http, trailing slash added or host changed during refactor."
        )
    }

    func test_baseURL_usesHTTPS_notHTTP_expectedFromSpec() {
        XCTAssertTrue(
            ProxyAPI.baseURL.hasPrefix("https://"),
            "CLAUDE.md §3 + §10: HTTPS only — no ATS exceptions. " +
                "Catches: scheme accidentally changed to http (e.g. during local dev override left in production)."
        )
    }

    func test_baseURL_containsExpectedHost_expectedFromSpec() {
        XCTAssertTrue(
            ProxyAPI.baseURL.contains("comeodore.services"),
            "CLAUDE.md §7.2.5: the proxy is hosted at caloriest-api.comeodore.services. " +
                "Catches: host portion changed to a different domain entirely."
        )
    }

    func test_logName_neverHoldsSearchText_barcode_orToken() throws {
        let paths = [
            "/v1/search?q=%D0%BC%D0%BE%D0%BB%D0%BE%D0%BA%D0%BE&page=0": "GET /v1/search",
            "/v1/ai?q=borsch": "GET /v1/ai",
            "/v1/barcode/04820000000017": "GET /v1/barcode",
            "/v1/recipe-share/secret-token": "GET /v1/recipe-share",
            "/v1/recipe-image/photo-id": "GET /v1/recipe-image",
            "/healthz": "GET /healthz"
        ]
        for (path, name) in paths {
            let url = try XCTUnwrap(URL(string: ProxyAPI.productionURL + path))
            XCTAssertEqual(ProxyRoute.name(of: URLRequest(url: url)), name)
        }
    }
}
