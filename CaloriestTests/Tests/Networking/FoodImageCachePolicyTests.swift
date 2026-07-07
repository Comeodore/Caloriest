import Nuke
import XCTest
@testable import Caloriest

@MainActor
final class FoodImageCachePolicyTests: BaseTestCase {

    func test_isProxyHosted_proxyImageURL_expectedFromSpec() throws {
        let url = try XCTUnwrap(URL(string: "https://caloriest-api.comeodore.services/v1/image/zakaz:04823063125352"))
        XCTAssertTrue(
            FoodImageCachePolicy.isProxyHosted(url),
            "CLAUDE.md §6: persisted imageURL is always the stable proxy /v1/image/{slug} form and gets full disk caching"
        )
    }

    func test_isProxyHosted_zakazDirectCDNURL_expectedFromSpec() throws {
        let url = try XCTUnwrap(URL(string: "https://img2.zakaz.ua/abc123hash/123-s350x350.jpg"))
        XCTAssertFalse(
            FoodImageCachePolicy.isProxyHosted(url),
            "CLAUDE.md §6: direct retailer CDN URLs are display-only, never persisted — must be memory-only"
        )
    }

    func test_isProxyHosted_silpoDirectCDNURL_expectedFromSpec() throws {
        let url = try XCTUnwrap(URL(string: "https://images.silpo.ua/products/300x300/9c1f2b3a-uuid.png"))
        XCTAssertFalse(
            FoodImageCachePolicy.isProxyHosted(url),
            "CLAUDE.md §6: Silpo direct CDN URLs are display-only search-row images, never the persisted form"
        )
    }

    func test_isProxyHosted_uppercaseHost_expectedFromSpec() throws {
        let url = try XCTUnwrap(URL(string: "https://CALORIEST-API.COMEODORE.SERVICES/v1/image/x"))
        XCTAssertTrue(
            FoodImageCachePolicy.isProxyHosted(url),
            "RFC 3986 §3.2.2: the host subcomponent is case-insensitive — an uppercased proxy host is the same host"
        )
    }

    func test_isProxyHosted_dataURLWithNoHost_expectedFromSpec() throws {
        let url = try XCTUnwrap(URL(string: "data:image/png;base64,AAAA"))
        XCTAssertFalse(
            FoodImageCachePolicy.isProxyHosted(url),
            "a hostless URL can never be the proxy host — catches a nil-coalesced default of true or a force-unwrap crash"
        )
    }

    func test_isProxyHosted_relativeURLWithNoHost_expectedFromSpec() throws {
        let url = try XCTUnwrap(URL(string: "food-placeholder.png"))
        XCTAssertFalse(
            FoodImageCachePolicy.isProxyHosted(url),
            "a relative file-path URL has no host component and must never be treated as proxy-hosted"
        )
    }

    func test_isProxyHosted_suffixLookalikeHost_expectedFromSpec() throws {
        let url = try XCTUnwrap(URL(string: "https://caloriest-api.comeodore.services.evil.com/x"))
        XCTAssertFalse(
            FoodImageCachePolicy.isProxyHosted(url),
            "host equality must be exact, not hasPrefix/contains — this host merely starts with the proxy host"
        )
    }

    func test_isProxyHosted_prefixLookalikeHost_expectedFromSpec() throws {
        let url = try XCTUnwrap(URL(string: "https://evil-caloriest-api.comeodore.services/x"))
        XCTAssertFalse(
            FoodImageCachePolicy.isProxyHosted(url),
            "host equality must be exact, not hasSuffix/contains — this host merely ends with the proxy host"
        )
    }

    func test_requestOptions_proxyHostedURL_returnsEmptyOptions_expectedFromSpec() throws {
        let url = try XCTUnwrap(URL(string: "https://caloriest-api.comeodore.services/v1/image/zakaz:123"))
        XCTAssertEqual(
            FoodImageCachePolicy.requestOptions(for: url),
            [],
            "CLAUDE.md §6: proxy-hosted images get full disk caching — no cache-disabling options"
        )
    }

    func test_requestOptions_retailerURL_returnsDiskCacheDisabledOptions_expectedFromSpec() throws {
        let url = try XCTUnwrap(URL(string: "https://img2.zakaz.ua/abc123hash/123-s350x350.jpg"))
        XCTAssertEqual(
            FoodImageCachePolicy.requestOptions(for: url),
            [.disableDiskCacheReads, .disableDiskCacheWrites],
            "CLAUDE.md §6: direct retailer CDN URLs are memory-only — both disk-cache read and write must be disabled, exactly"
        )
    }
}
