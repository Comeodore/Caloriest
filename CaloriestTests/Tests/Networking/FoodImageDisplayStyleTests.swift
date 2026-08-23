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

    func test_resolved_retailerDirectCDNURL_returnsPackshot_expectedFromSpec() throws {
        let url = try XCTUnwrap(URL(string: "https://img2.zakaz.ua/abc123hash/123-s350x350.jpg"))

        XCTAssertEqual(
            FoodImageDisplayStyle.resolved(for: url), .packshot,
            "A direct retailer CDN URL is never a user photo — must resolve to .packshot."
        )
    }

    func test_resolved_foreignHostMimickingRecipeImagePath_returnsPackshot_securitySpec() throws {
        let url = try XCTUnwrap(
            URL(string: "https://evil.example.com/v1/recipe-image/N3xR7hQ_9mZpT2yLwKd5fA")
        )

        XCTAssertEqual(
            FoodImageDisplayStyle.resolved(for: url), .packshot,
            "A URL that merely LOOKS like a recipe-image path but is hosted on a foreign domain must fail closed " +
                "to .packshot, not .photo — resolved(for:) must not pattern-match on the path alone."
        )
    }

    func test_resolved_pathTraversalIdOnCanonicalHost_returnsPackshot_securitySpec() throws {
        let url = try XCTUnwrap(URL(string: "https://caloriest-api.comeodore.services/v1/recipe-image/.."))

        XCTAssertEqual(
            FoodImageDisplayStyle.resolved(for: url), .packshot,
            "A path-traversal id on the correct host must still fail closed to .packshot, mirroring " +
                "RecipeImageURL.isUserPhoto's SECURITY table."
        )
    }
}
