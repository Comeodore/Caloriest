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
}
