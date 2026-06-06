import CaloriestShared
import XCTest

final class SwipeDeleteScrollExtremeFlowTests: MockSignedInUITest {

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixtureLarge]
    }

    override var extraEnvironment: [UITestLaunchEnvironment: String] {
        [.undoWindowMs: "800"]
    }

    func test_swipeDeleteAtScrollBottom_showsUndoToast() {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be hittable before scroll-extreme swipe test"
        )

        softAssertTrue(
            calories.heroIsDisplayed,
            message: "Hero card must load before scroll-bottom swipe test"
        )

        let otherSection = MealSectionScreen(meal: .other)
        otherSection.scrollToRow(at: 4)

        otherSection.coordinateSwipeRowToDelete(at: 4)

        softAssertTrue(
            calories.undoToastIsDisplayed,
            message: "Undo toast must appear after swipe-delete at scroll bottom per caloriest-undo-delete skill"
        )
    }

    func test_swipeDeleteAtScrollTop_showsUndoToast() {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be hittable before scroll-extreme swipe test"
        )

        softAssertTrue(
            calories.heroIsDisplayed,
            message: "Hero card must load before scroll-top swipe test"
        )

        let breakfast = MealSectionScreen(meal: .breakfast)
        breakfast.scrollUpToRow(at: 0)

        breakfast.coordinateSwipeRowToDelete(at: 0)

        softAssertTrue(
            calories.undoToastIsDisplayed,
            message: "Undo toast must appear after swipe-delete at scroll top per caloriest-undo-delete skill"
        )
    }
}
