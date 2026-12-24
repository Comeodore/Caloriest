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

    func test_foodSource_allCases_hasExactlyFiveCases_expectedFromSpec() {
        XCTAssertEqual(FoodSource.allCases.count, 5,
                       "docs/decisions/food-data-source.md rev 2.3 + CLAUDE.md: FoodSource is exactly " +
                           "'userCreated|zakaz|silpo|off|gemini' — 5 cases, '.system' removed. " +
                           "Catches a stray case left over from the .system removal, or a missing case.")
    }

    func test_foodSource_allCases_matchesExactSpecSet_expectedFromSpec() {
        XCTAssertEqual(Set(FoodSource.allCases), Set([.userCreated, .zakaz, .silpo, .off, .gemini]),
                       "docs/decisions/food-data-source.md rev 2.3: FoodSource is EXACTLY " +
                           "userCreated|zakaz|silpo|off|gemini, no more, no less. Catches the count staying 5 while " +
                           "the actual case membership drifted (e.g. a case swapped for a different one).")
    }
}
