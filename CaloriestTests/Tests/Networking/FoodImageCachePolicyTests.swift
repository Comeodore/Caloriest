import Nuke
import XCTest
@testable import Caloriest

@MainActor
final class FoodImageCachePolicyTests: BaseTestCase {

    func test_requestOptions_pictureOfOurServer_isKeptOnDisk() throws {
        let url = try XCTUnwrap(URL(string: "https://caloriest-api.comeodore.services/v1/image/zakaz:123"))
        XCTAssertEqual(
            FoodImageCachePolicy.requestOptions(for: url),
            [],
            "Proxy-hosted images get full disk caching — no cache-disabling options"
        )
    }
}
