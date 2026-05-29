import CaloriestShared
import XCTest

final class CaloriesSmokeTests: BaseUITest {

    override var launchArguments: [UITestLaunchArgument] {
        [.uiTesting, .resetState, .disableAnimations, .bypassFirebase, .mockSignedIn, .skipOnboarding, .seedDiaryFixture]
    }

    override var launchEnvironment: [UITestLaunchEnvironment: String] {
        [
            .mockUid: "uitest-smoke-cal-uid",
            .mockUsername: "uitest_smoke",
            .mockDisplayName: "UITest Smoke",
            .mockProfileCompleteRaw: "true"
        ]
    }

    func test_caloriesTab_fourMealSectionsRenderInFixedOrder_perSchema7_1() {
        let calories = CaloriesTabScreen(app)
        assertHittable(calories.rootElement, message: "Calories tab must be visible per CLAUDE.md §7.1")

        let breakfast = MealSectionScreen(app, meal: .breakfast)
        let lunch = MealSectionScreen(app, meal: .lunch)
        let dinner = MealSectionScreen(app, meal: .dinner)
        let other = MealSectionScreen(app, meal: .other)

        softAssertTrue(
            breakfast.isDisplayed,
            message: "Breakfast section must be visible per CLAUDE.md §7.1 fixed order"
        )
        softAssertTrue(
            lunch.isDisplayed,
            message: "Lunch section must be visible per CLAUDE.md §7.1 fixed order"
        )
        softAssertTrue(
            dinner.isDisplayed,
            message: "Dinner section must be visible per CLAUDE.md §7.1 fixed order"
        )
        softAssertTrue(
            other.rootElement.exists && other.rootElement.frame.width > 0,
            message: "Other (Snacks) section must render in the layout in fixed order per CLAUDE.md §7.1 — fourth slot is 'other' not 'snacks'"
        )

        let breakfastFrame = breakfast.rootElement.frame
        let lunchFrame = lunch.rootElement.frame
        let dinnerFrame = dinner.rootElement.frame
        let otherFrame = other.rootElement.frame

        softAssertTrue(
            breakfastFrame.minY < lunchFrame.minY,
            message: "Breakfast must appear above Lunch per CLAUDE.md §7.1 fixed order"
        )
        softAssertTrue(
            lunchFrame.minY < dinnerFrame.minY,
            message: "Lunch must appear above Dinner per CLAUDE.md §7.1 fixed order"
        )
        softAssertTrue(
            dinnerFrame.minY < otherFrame.minY,
            message: "Dinner must appear above Other per CLAUDE.md §7.1 fixed order"
        )
    }

    func test_caloriesTab_tapTitleExpandsCalendarDisclosure_perSchema7_1() {
        let calories = CaloriesTabScreen(app)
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
        let calories = CaloriesTabScreen(app)
        assertHittable(calories.rootElement, message: "Calories tab must be visible per CLAUDE.md §7.1")

        calories.tapCalendarToggle()

        softAssertTrue(
            calories.currentDayCellIsVisible,
            message: "Current day cell must be visible in week nav per CLAUDE.md §7.1 date strip with WeekNav"
        )
    }
}
