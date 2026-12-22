import XCTest
@testable import Caloriest

@MainActor
final class CountedTextTests: BaseTestCase {

    func test_theAppIsInEnglishOnly() {
        XCTAssertEqual(Bundle.main.localizations.filter { $0 != "Base" }, ["en"])
    }

    func test_countedTexts_haveASingularAndAPlural() {
        for (count, text) in [0: "0 items", 1: "1 item", 2: "2 items", 21: "21 items"] {
            XCTAssertEqual(String(localized: "\(count) items"), text)
        }
    }

    func test_shareButton_namesTheNumberOnlyForSeveralRecipes() {
        XCTAssertEqual(String(localized: "Share \(1) recipes"), "Share recipe")
        XCTAssertEqual(String(localized: "Share \(3) recipes"), "Share 3 recipes")
    }
}
