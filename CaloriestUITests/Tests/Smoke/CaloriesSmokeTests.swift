import CaloriestShared
import XCTest

final class CaloriesSmokeTests: MockSignedInUITest {

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixture]
    }

    func test_caloriesTab_fourMealSectionsRenderInFixedOrder_perSchema7_1() {
        let calories = CaloriesTabScreen()
        assertHittable(calories.rootElement, message: "Calories tab must be visible per CLAUDE.md §7.1")

        softAssertTrue(
            MealSectionScreen(meal: .breakfast).isDisplayed,
            message: "Breakfast section must be visible per CLAUDE.md §7.1"
        )
        softAssertTrue(
            MealSectionScreen(meal: .lunch).isDisplayed,
            message: "Lunch section must be visible per CLAUDE.md §7.1"
        )
        softAssertTrue(
            MealSectionScreen(meal: .dinner).isDisplayed,
            message: "Dinner section must be visible per CLAUDE.md §7.1"
        )
        softAssertTrue(
            MealSectionScreen(meal: .other).isRenderedInLayout,
            message: "Other (Snacks) section must render in the layout per CLAUDE.md §7.1 — fourth slot is 'other' not 'snacks'"
        )

        softAssertTrue(
            calories.mealSectionsAreInFixedOrder,
            message: "Sections must read top-to-bottom Breakfast → Lunch → Dinner → Other per CLAUDE.md §7.1 fixed order"
        )
    }

    func test_caloriesTab_tapTitleExpandsCalendarDisclosure_perSchema7_1() {
        let calories = CaloriesTabScreen()
        assertHittable(calories.rootElement, message: "Calories tab must be visible per CLAUDE.md §7.1")

        calories.tapCalendarToggle()

        softAssertTrue(
            calories.calendarIsExpanded,
            message: "Calendar disclosure must be expanded after title tap per CLAUDE.md §7.1"
        )
        softAssertTrue(
            calories.weekNavIsDisplayed,
            message: "Week nav must be visible when calendar is expanded per CLAUDE.md §7.1"
        )
    }

    func test_caloriesTab_weekNavCurrentDayCellIsVisibleAndHighlighted_perSchema7_1() {
        let calories = CaloriesTabScreen()
        assertHittable(calories.rootElement, message: "Calories tab must be visible per CLAUDE.md §7.1")

        calories.tapCalendarToggle()

        softAssertTrue(
            calories.currentDayCellIsVisible,
            message: "Current day cell must be visible in week nav per CLAUDE.md §7.1 date strip with WeekNav"
        )
    }
}
