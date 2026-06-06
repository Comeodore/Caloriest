import CaloriestShared
import XCTest

final class SearchFlowTests: MockSignedInUITest {

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixture, .mockFoodSearchResults]
    }

    func test_search_typingDoesNotFireQuery_perSchema7_2_1_searchOnlyOnTap() {
        let calories = CaloriesTabScreen()
        assertHittable(calories.rootElement, message: "Calories tab must be visible per CLAUDE.md §7.2")
        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(sheet.rootElement, timeout: Wait.defaultTimeout)

        let search = sheet.searchScreen()
        XCTAssertTrue(search.fieldIsVisible, "Search field must be visible per CLAUDE.md §7.2 Search default landing")

        search.enterQuery("apple")

        XCTAssertTrue(
            search.resultsListIsHidden,
            "OFF results must NOT appear from typing alone — search-only-on-tap is non-negotiable per CLAUDE.md §7.2.1"
        )
    }

    func test_search_submitTriggersQuery_perSchema7_2_1() {
        let calories = CaloriesTabScreen()
        assertHittable(calories.rootElement, message: "Calories tab must be visible per CLAUDE.md §7.2")
        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(sheet.rootElement, timeout: Wait.defaultTimeout)

        let search = sheet.searchScreen()
        XCTAssertTrue(search.fieldIsVisible, "Search field must be visible per CLAUDE.md §7.2 Search default landing")

        search
            .enterQuery("apple")
            .submitViaKeyboard()

        XCTAssertTrue(
            search.resultsListIsVisible,
            "Results list must appear after tapping Search per CLAUDE.md §7.2.1 runSearch()"
        )

        search.assertResultRowVisible("Mock Apple")
    }

    func test_search_resultRow_showsBrandAndGramBasis_perRowSubtitleSpec() {
        let calories = CaloriesTabScreen()
        assertHittable(calories.rootElement, message: "Calories tab must be visible per CLAUDE.md §7.2")
        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(sheet.rootElement, timeout: Wait.defaultTimeout)

        let search = sheet.searchScreen()
        XCTAssertTrue(search.fieldIsVisible, "Search field must be visible per CLAUDE.md §7.2 Search default landing")

        search
            .enterQuery("apple")
            .submitViaKeyboard()

        XCTAssertTrue(search.resultsListIsVisible, "Results must appear before asserting subtitle per CLAUDE.md §7.2.1")
        search.assertResultRowVisible("Mock Apple")

        search.assertResultSubtitleVisible("MockBrand · 100 g")
    }

    func test_search_clearResetsTypedAndResults_perSchema7_2_1() {
        let calories = CaloriesTabScreen()
        assertHittable(calories.rootElement, message: "Calories tab must be visible per CLAUDE.md §7.2")
        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(sheet.rootElement, timeout: Wait.defaultTimeout)

        let search = sheet.searchScreen()
        XCTAssertTrue(search.fieldIsVisible, "Search field must be visible per CLAUDE.md §7.2 Search default landing")

        search
            .enterQuery("apple")
            .submitViaKeyboard()

        XCTAssertTrue(
            search.resultsListIsVisible,
            "Results must be visible before clearing per CLAUDE.md §7.2.1"
        )

        search.tapClear()

        XCTAssertTrue(
            search.resultsListIsHidden,
            "Results list must be hidden after clear tap per CLAUDE.md §7.2.1 'x clear button: resets typed, searched, offResults'"
        )
    }

    func test_search_tabSwitchToRecent_hidesOFFOverlay_perSchema7_2_1() {
        let calories = CaloriesTabScreen()
        assertHittable(calories.rootElement, message: "Calories tab must be visible per CLAUDE.md §7.2")
        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(sheet.rootElement, timeout: Wait.defaultTimeout)

        let search = sheet.searchScreen()
        XCTAssertTrue(search.fieldIsVisible, "Search field must be visible per CLAUDE.md §7.2 Search default landing")

        search
            .enterQuery("apple")
            .submitViaKeyboard()

        XCTAssertTrue(
            search.resultsListIsVisible,
            "Results must be visible on Library tab per CLAUDE.md §7.2.1 'OFF hits visually overlay the Library tab once searched == true'"
        )

        search.tapTab(.recent)

        XCTAssertTrue(
            search.resultsListIsHidden,
            "OFF overlay must be hidden after switching to Recent tab per CLAUDE.md §7.2.1 'switching to Recent or Favorites hides them'"
        )
    }
}
