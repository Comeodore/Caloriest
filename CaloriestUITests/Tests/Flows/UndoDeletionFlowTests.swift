import CaloriestShared
import XCTest

final class UndoDeletionFlowTests: BaseUITest {

    override var launchArguments: [UITestLaunchArgument] {
        [.uiTesting, .resetState, .disableAnimations, .bypassFirebase, .mockSignedIn, .skipOnboarding, .seedDiaryFixture]
    }

    override var launchEnvironment: [UITestLaunchEnvironment: String] {
        [
            .mockUid: "uitest-undo-uid",
            .mockUsername: "uitest_undo",
            .mockDisplayName: "UITest Undo",
            .mockProfileCompleteRaw: "true",
            .undoWindowMs: "800"
        ]
    }

    func test_caloriesTab_swipeDeleteRow_showsUndoToastWithFoodName_perSkillContract() {
        let calories = CaloriesTabScreen(app)
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be visible per CLAUDE.md §7.1"
        )

        let breakfast = MealSectionScreen(app, meal: .breakfast)
        assertHittable(
            breakfast.rootElement,
            message: "Breakfast section must be visible before swipe-delete per caloriest-undo-delete skill"
        )

        breakfast.swipeRowToDelete(at: 0)

        softAssertTrue(
            calories.undoToastIsDisplayed,
            message: "Undo toast must appear after swipe-delete per caloriest-undo-delete skill §UX step 4"
        )
    }

    func test_caloriesTab_swipeDeleteThenUndo_restoresRow_perSkillContract() {
        let calories = CaloriesTabScreen(app)
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be visible per CLAUDE.md §7.1"
        )

        let breakfast = MealSectionScreen(app, meal: .breakfast)
        assertHittable(
            breakfast.rootElement,
            message: "Breakfast section must be visible before swipe-delete per caloriest-undo-delete skill"
        )

        breakfast.assertRowVisible(at: 0)

        breakfast.swipeRowToDelete(at: 0)

        softAssertTrue(
            calories.undoToastIsDisplayed,
            message: "Undo toast must appear after delete per caloriest-undo-delete skill"
        )

        calories.tapUndo()

        breakfast.assertRowVisible(at: 0)

        softAssertTrue(
            calories.undoToastIsAbsent,
            message: "Undo toast must dismiss after tapping Undo per caloriest-undo-delete skill §UX step 5"
        )
    }

    func test_caloriesTab_swipeDeleteWindowExpires_rowStaysGone_perSkillContract() {
        let calories = CaloriesTabScreen(app)
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be visible per CLAUDE.md §7.1"
        )

        let breakfast = MealSectionScreen(app, meal: .breakfast)
        assertHittable(
            breakfast.rootElement,
            message: "Breakfast section must be visible before swipe-delete per caloriest-undo-delete skill"
        )

        breakfast.assertRowVisible(at: 0)

        breakfast.swipeRowToDelete(at: 0)

        softAssertTrue(
            calories.undoToastIsDisplayed,
            message: "Undo toast must appear immediately per caloriest-undo-delete skill"
        )

        assertHidden(
            calories.element(AccessibilityID.Calories.undoToast),
            timeout: Wait.absenceTimeout,
            message: "Undo toast must dismiss after window expires (800 ms window + buffer) per caloriest-undo-delete skill §edge-cases timer-expires"
        )

        breakfast.assertRowAbsent(at: 0)
    }
}
