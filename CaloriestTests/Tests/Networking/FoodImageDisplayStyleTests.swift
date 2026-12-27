import XCTest
@testable import Caloriest

@MainActor
final class FoodImageDisplayStyleTests: BaseTestCase {

    func test_resolved_validRecipeImageURL_returnsPhoto() throws {
        let url = try XCTUnwrap(
            URL(string: "https://caloriest-api.comeodore.services/v1/recipe-image/N3xR7hQ_9mZpT2yLwKd5fA")
        )

        XCTAssertEqual(
            FoodImageDisplayStyle.resolved(for: url), .photo,
            "The user's photo of a recipe fills its frame, it is not trimmed like a picture of a product."
        )
    }

    func test_resolved_packshotProxyImageURL_returnsPackshot() throws {
        let url = try XCTUnwrap(URL(string: "https://caloriest-api.comeodore.services/v1/image/moloko-1-galichyna"))

        XCTAssertEqual(
            FoodImageDisplayStyle.resolved(for: url), .packshot,
            "A proxy-hosted but non-recipe-image URL (the retailer packshot form) must resolve to .packshot, keeping " +
                "the trimmed/aspect-fit rendering path."
        )
    }
}
