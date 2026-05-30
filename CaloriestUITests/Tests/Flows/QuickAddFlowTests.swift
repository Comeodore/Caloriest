import CaloriestShared
import XCTest

final class QuickAddFlowTests: BaseUITest {

    override var launchArguments: [UITestLaunchArgument] {
        [
            .uiTesting, .resetState, .disableAnimations, .bypassFirebase,
            .mockSignedIn, .skipOnboarding, .seedDiaryFixture
        ]
    }

    override var launchEnvironment: [UITestLaunchEnvironment: String] {
        [
            .mockUid: "uitest-flow-quickadd-uid",
            .mockUsername: "uitest_flow_quickadd",
            .mockDisplayName: "UITest QuickAdd Flow",
            .mockProfileCompleteRaw: "true"
        ]
    }

    func test_quickAdd_endToEnd_filledForm_dismisses_to_diary_with_new_row() {
        let calories = CaloriesTabScreen(app)
        assertHittable(calories.rootElement, message: "Calories tab must be visible before logging per CLAUDE.md §7.2")

        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen(app)
        assertHittable(sheet.rootElement, timeout: Wait.defaultTimeout, message: "AddFoodSheet must be visible per CLAUDE.md §7.2")

        let quickAdd = sheet.searchScreen().tapQuickChip()
        assertHittable(quickAdd.rootElement, timeout: Wait.defaultTimeout, message: "Quick Add must be reachable per CLAUDE.md §7.2.3")

        quickAdd
            .typeName("Trail mix")
            .setKcal(300)
            .dismissKeyboard()

        softAssertTrue(
            quickAdd.addToMealButtonIsEnabled,
            message: "'Add to Breakfast' must enable once name + kcal are filled per CLAUDE.md §7.2.3"
        )

        let caloriesAfter = quickAdd.tapAddToMeal()

        assertHittable(
            caloriesAfter.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Sheet must dismiss back to Calories after committing per caloriest-add-food-sheet §5"
        )
        assertHidden(
            sheet.rootElement,
            timeout: Wait.defaultTimeout,
            message: "AddFoodSheet must be absent after a successful Quick Add commit per CLAUDE.md §7.2.3"
        )

        let newRow = app.staticTexts.element(matching: Predicate.labelContains("Trail mix").nsPredicate)
        assertExists(
            newRow,
            timeout: Wait.longTimeout,
            message: "The Quick Add entry must appear immediately in the Breakfast diary section (optimistic UI) per CLAUDE.md §7.2.3"
        )
    }
}
