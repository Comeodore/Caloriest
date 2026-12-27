import XCTest
@testable import Caloriest

@MainActor
final class CatalogPictureTests: BaseTestCase {

    private let pictures = "https://caloriest-api.comeodore.services/v1/image/"

    func test_address_keepsTheSlugAsItIs_andGivesItBack() {
        for slug in ["zakaz:04823063125352", "gemini-борщ-зі-сметаною"] {
            XCTAssertEqual(CatalogPicture.address(slug: slug), pictures + slug)
            XCTAssertEqual(CatalogPicture.slug(in: pictures + slug), slug)
        }
        XCTAssertEqual(CatalogPicture.slug(in: pictures + "gemini-%D0%B1%D0%BE%D1%80%D1%89"), "gemini-борщ")
    }

    func test_slug_isAlwaysOnePartOfThePath() {
        for slug in ["", ".", "..", "a/b", "../a", "a\\b", "a?b", "a#b", "a%2Fb", "a b", "a\u{0}b"] {
            XCTAssertNil(CatalogPicture.address(slug: slug), slug)
        }
        for encoded in ["", "%2E%2E", "a%2Fb", "%2E%2E%2Fa", "a%252Fb", "a%3Fb", "a%23b", "a%00b"] {
            XCTAssertNil(CatalogPicture.slug(in: pictures + encoded), encoded)
        }
    }
}
