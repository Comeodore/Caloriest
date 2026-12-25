import XCTest
@testable import Caloriest

@MainActor
final class FoodSourceTests: BaseTestCase {

    func test_foodSource_rawValue_userCreated_expectedFromSpec() {
        XCTAssertEqual(FoodSource.userCreated.rawValue, "userCreated",
                       "CLAUDE.md §6: FoodSource wire raw value for userCreated must be exactly 'userCreated'")
    }

    func test_foodSource_rawValue_zakaz_expectedFromSpec() {
        XCTAssertEqual(FoodSource.zakaz.rawValue, "zakaz",
                       "CLAUDE.md §6: FoodSource is 'userCreated|zakaz|silpo|off|gemini' — " +
                           "raw value must be exactly 'zakaz'. Catches a typo'd raw string.")
    }

    func test_foodSource_rawValue_silpo_expectedFromSpec() {
        XCTAssertEqual(FoodSource.silpo.rawValue, "silpo",
                       "CLAUDE.md §6: FoodSource is 'userCreated|zakaz|silpo|off|gemini' — " +
                           "raw value must be exactly 'silpo'. Catches a typo'd raw string.")
    }

    func test_foodSource_rawValue_gemini_expectedFromSpec() {
        XCTAssertEqual(FoodSource.gemini.rawValue, "gemini",
                       "CLAUDE.md §6: FoodSource wire raw value for gemini must be exactly 'gemini'")
    }

    func test_foodSource_rawValue_off_expectedFromSpec() {
        XCTAssertEqual(FoodSource.off.rawValue, "off",
                       "docs/decisions/food-data-source.md rev 2.3: '.off added' — Open Food Facts' wire raw " +
                           "value must be exactly 'off'. Catches a typo'd raw string like 'OFF' or 'openFoodFacts'.")
    }
}
