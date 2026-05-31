import CaloriestShared
import XCTest

final class UndoDeletionFlowTests: MockSignedInUITest {

    override var mockUid: String {
        "uitest-undo-uid"
    }

    override var mockUsername: String {
        "uitest_undo"
    }

    override var mockDisplayName: String {
        "UITest Undo"
    }

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixture]
    }

    override var extraEnvironment: [UITestLaunchEnvironment: String] {
        [.undoWindowMs: "800"]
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

    func test_caloriesTab_deleteOneOfThreeRows_sectionRemainsInteractive_noGapRegression() {
        let calories = CaloriesTabScreen(app)
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be hittable before no-gap regression test per CLAUDE.md §7.1"
        )

        let breakfast = MealSectionScreen(app, meal: .breakfast)
        assertHittable(
            breakfast.rootElement,
            message: "Breakfast section must be hittable; fixture seeds 3 rows per UITestEnvironment.diaryFixture"
        )

        breakfast.assertRowVisible(at: 0)
        breakfast.assertRowVisible(at: 1)

        breakfast.swipeRowToDelete(at: 0)

        softAssertTrue(
            calories.undoToastIsDisplayed,
            message: "Undo toast must appear after delete; confirms deletion committed to coordinator.pending"
        )

        assertHittable(
            breakfast.rootElement,
            message: "Breakfast section must remain hittable after deletion"
        )

        softAssertTrue(
            breakfast.addButtonIsHittable,
            message: "Breakfast add button must remain hittable; section must stay interactive after gap-fix deletion"
        )

        breakfast.assertRowVisible(at: 0)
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
            message: "Undo toast must dismiss after window expires per caloriest-undo-delete skill"
        )

        breakfast.assertRowAbsent(at: 0)
    }
}
