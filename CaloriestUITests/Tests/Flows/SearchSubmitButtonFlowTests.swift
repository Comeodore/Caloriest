import CaloriestShared
import XCTest

final class SearchSubmitButtonFlowTests: MockSignedInUITest {

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixture, .mockFoodSearchResults]
    }

    func test_searchSubmitButton_whenQueryEmpty_isDisabled_perSchema7_2_1() {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be visible before opening sheet per CLAUDE.md §7.2"
        )

        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(
            sheet.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Sheet must be visible per CLAUDE.md §7.2"
        )

        let search = sheet.searchScreen()
        assertHittable(
            search.rootElement,
            message: "Search field must be visible as default landing per CLAUDE.md §7.2"
        )

        XCTAssertTrue(
            search.submitButtonIsDisabled,
            "Submit button must be disabled when query is empty — spec: CLAUDE.md §7.2.1 'disabled when trimmed query is empty'."
        )
    }

    func test_searchSubmitButton_whenQueryNonEmpty_isEnabled_perSchema7_2_1() {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be visible before opening sheet per CLAUDE.md §7.2"
        )

        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(
            sheet.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Sheet must be visible per CLAUDE.md §7.2"
        )

        let search = sheet.searchScreen()
        search.enterQuery("apple")

        XCTAssertTrue(
            search.submitButtonIsHittable,
            "Submit button must be hittable once query is non-empty — spec: CLAUDE.md §7.2.1 'disabled when trimmed query is empty'."
        )
    }

    func test_searchSubmitButton_triggersSearch_sameResultsAsKeyboard_perSchema7_2_1() {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be visible before opening sheet per CLAUDE.md §7.2"
        )

        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(
            sheet.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Sheet must be visible per CLAUDE.md §7.2"
        )

        let search = sheet.searchScreen()
        assertHittable(
            search.rootElement,
            message: "Search field must be visible as default landing per CLAUDE.md §7.2"
        )

        search
            .enterQuery("apple")
            .tapSubmit()

        XCTAssertTrue(
            search.resultsListIsVisible,
            "Results must appear after tapping Search — spec CLAUDE.md §7.2.1: same handleSearchSubmit() as keyboard Return."
        )

        search.assertResultRowVisible("Mock Apple")
    }
}
