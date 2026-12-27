import XCTest
@testable import Caloriest

@MainActor
final class CountedTextTests: BaseTestCase {

    func test_shareButton_namesTheNumberOnlyForSeveralRecipes() {
        XCTAssertEqual(String(localized: "Share \(1) recipes"), "Share recipe")
        XCTAssertEqual(String(localized: "Share \(3) recipes"), "Share 3 recipes")
    }
}
