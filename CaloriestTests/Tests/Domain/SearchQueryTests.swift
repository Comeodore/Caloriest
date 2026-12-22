@testable import Caloriest
import XCTest

final class SearchQueryTests: XCTestCase {

    func test_words_matchInAnyOrder_acrossNameAndBrand() {
        XCTAssertTrue(SearchQuery("яготинське молоко 2,5").matches("Молоко 2,5%", "Яготинське"))
    }

    func test_everyWord_mustBeFound() {
        XCTAssertFalse(SearchQuery("молоко сир").matches("Молоко 2,5%", "Яготинське"))
    }

    func test_partOfAWord_matches() {
        XCTAssertTrue(SearchQuery("греч").matches("Гречка ядриця", nil))
    }

    func test_case_andAccents_areIgnored() {
        XCTAssertTrue(SearchQuery("CREME brulee").matches("Crème Brûlée", nil))
        XCTAssertTrue(SearchQuery("ЙОГУРТ").matches("йогурт", nil))
    }

    func test_anyApostrophe_orNone_matches() {
        for typed in ["м'ясо", "м\u{2019}ясо", "м\u{02BC}ясо", "мясо"] {
            XCTAssertTrue(SearchQuery(typed).matches("М\u{2019}ясо куряче", nil), typed)
        }
    }

    func test_g_withUpturn_equalsPlainG() {
        XCTAssertTrue(SearchQuery("грунт").matches("Ґрунт", nil))
    }

    func test_emptyQuery_matchesNothing() {
        XCTAssertTrue(SearchQuery("  \n").isEmpty)
        XCTAssertFalse(SearchQuery("  ").matches("Молоко", nil))
    }
}
