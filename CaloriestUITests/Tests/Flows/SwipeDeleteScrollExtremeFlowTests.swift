import CaloriestShared
import XCTest

final class SwipeDeleteScrollExtremeFlowTests: BaseUITest {

    override var launchArguments: [UITestLaunchArgument] {
        [.uiTesting, .resetState, .disableAnimations, .bypassFirebase, .mockSignedIn, .skipOnboarding, .seedDiaryFixtureLarge]
    }

    override var launchEnvironment: [UITestLaunchEnvironment: String] {
        [
            .mockUid: "uitest-swipe-extreme-uid",
            .mockUsername: "uitest_swipe",
            .mockDisplayName: "UITest Swipe",
            .mockProfileCompleteRaw: "true",
            .undoWindowMs: "800"
        ]
    }

    func test_swipeDeleteAtScrollBottom_showsUndoToast() {
        let calories = CaloriesTabScreen(app)
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be hittable before scroll-extreme swipe test"
        )

        softAssertTrue(
            calories.heroIsDisplayed,
            message: "Hero card must load before scroll-bottom swipe test"
        )

        let otherSection = MealSectionScreen(app, meal: .other)
        _ = app.swipeUpUntil(otherSection.row(at: 4), maxSwipes: 8)
        _ = otherSection.row(at: 4).waitForExistence(timeout: Wait.longTimeout)

        otherSection.coordinateSwipeRowToDelete(at: 4)

        softAssertTrue(
            calories.undoToastIsDisplayed,
            message: "Undo toast must appear after swipe-delete at scroll bottom per caloriest-undo-delete skill"
        )
    }

    func test_swipeDeleteAtScrollTop_showsUndoToast() {
        let calories = CaloriesTabScreen(app)
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be hittable before scroll-extreme swipe test"
        )

        softAssertTrue(
            calories.heroIsDisplayed,
            message: "Hero card must load before scroll-top swipe test"
        )

        let breakfast = MealSectionScreen(app, meal: .breakfast)
        _ = app.swipeDownUntil(breakfast.row(at: 0), maxSwipes: 5)
        _ = breakfast.row(at: 0).waitForExistence(timeout: Wait.longTimeout)

        breakfast.coordinateSwipeRowToDelete(at: 0)

        softAssertTrue(
            calories.undoToastIsDisplayed,
            message: "Undo toast must appear after swipe-delete at scroll top per caloriest-undo-delete skill"
        )
    }
}
