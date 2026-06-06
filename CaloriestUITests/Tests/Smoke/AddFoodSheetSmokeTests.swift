import CaloriestShared
import XCTest

final class AddFoodSheetSmokeTests: MockSignedInUITest {

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixture, .mockFoodSearchResults]
    }

    func test_addFoodSheet_presentsFromMealAdd_perSchema7_2() {
        let calories = CaloriesTabScreen()
        assertHittable(calories.rootElement, message: "Calories tab must be visible before opening sheet per CLAUDE.md §7.2")

        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(
            sheet.rootElement,
            timeout: Wait.defaultTimeout,
            message: "AddFoodSheet root must be visible after tapping '+' on Breakfast per CLAUDE.md §7.2"
        )

        let search = sheet.searchScreen()
        softAssertTrue(
            sheet.dismissButtonIsHittable,
            message: "Dismiss button must be hittable per CLAUDE.md §7.2"
        )
        softAssertTrue(
            search.fieldIsVisible,
            message: "Search field must be visible — proxy for Search being the default landing per CLAUDE.md §7.2"
        )
    }

    func test_addFoodSheet_dismissReturnsToCalories_perSchema7_2() {
        let calories = CaloriesTabScreen()
        assertHittable(calories.rootElement, message: "Calories tab must be visible before opening sheet per CLAUDE.md §7.2")

        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(
            sheet.rootElement,
            timeout: Wait.defaultTimeout,
            message: "AddFoodSheet must be visible before dismissing per CLAUDE.md §7.2"
        )

        let caloriesAfterDismiss = sheet.tapDismiss()
        assertHittable(
            caloriesAfterDismiss.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Calories tab must be visible after sheet is dismissed per CLAUDE.md §7.2"
        )
        assertHidden(
            sheet.rootElement,
            timeout: Wait.defaultTimeout,
            message: "AddFoodSheet must be absent after dismiss per CLAUDE.md §7.2"
        )
    }

    func test_searchSubScreen_threeTabsHittable_perSchema7_2_1() {
        let calories = CaloriesTabScreen()
        assertHittable(calories.rootElement, message: "Calories tab must be visible before opening sheet per CLAUDE.md §7.2")

        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(sheet.rootElement, timeout: Wait.defaultTimeout, message: "Sheet must be visible per CLAUDE.md §7.2")

        let search = sheet.searchScreen()
        softAssertTrue(
            search.libraryTabIsHittable,
            message: "Library tab must be hittable per CLAUDE.md §7.2.1 three local tab sources"
        )
        softAssertTrue(
            search.recentTabIsHittable,
            message: "Recent tab must be hittable per CLAUDE.md §7.2.1 three local tab sources"
        )
        softAssertTrue(
            search.favoritesTabIsHittable,
            message: "Favorites tab must be hittable per CLAUDE.md §7.2.1 three local tab sources"
        )
    }

    func test_searchSubmitButton_isVisible_perSchema7_2_1() {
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

        softAssertTrue(
            search.submitButtonIsDisabled,
            message: "Search submit button must be disabled when query is empty per CLAUDE.md §7.2.1 'disabled when trimmed query is empty'"
        )
    }
}
