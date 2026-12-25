import XCTest
@testable import Caloriest

@MainActor
final class FoodImageDisplayStyleTests: BaseTestCase {

    func test_resolved_validRecipeImageURL_returnsPhoto_expectedFromSpec() throws {
        let url = try XCTUnwrap(
            URL(string: "https://caloriest-api.comeodore.services/v1/recipe-image/N3xR7hQ_9mZpT2yLwKd5fA")
        )

        XCTAssertEqual(
            FoodImageDisplayStyle.resolved(for: url), .photo,
            "Task spec: '.photo for valid recipe-image URLs' — resolved(for:) must delegate to " +
                "RecipeImageURL.isUserPhoto and return .photo for a well-formed recipe-image URL. " +
                "Mutant: resolved(for:) always returns .packshot, silently disabling the aspect-fill photo rendering."
        )
    }

    func test_resolved_packshotProxyImageURL_returnsPackshot_expectedFromSpec() throws {
        let url = try XCTUnwrap(URL(string: "https://caloriest-api.comeodore.services/v1/image/moloko-1-galichyna"))

        XCTAssertEqual(
            FoodImageDisplayStyle.resolved(for: url), .packshot,
            "Task spec: '.packshot otherwise' — a proxy-hosted but non-recipe-image URL (the retailer packshot " +
                "form) must resolve to .packshot, keeping the trimmed/aspect-fit rendering path."
        )
    }
}
