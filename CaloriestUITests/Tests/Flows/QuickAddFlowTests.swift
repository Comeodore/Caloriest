import CaloriestShared
import XCTest

final class QuickAddFlowTests: MockSignedInUITest {

    override var mockUid: String {
        "uitest-flow-quickadd-uid"
    }

    override var mockUsername: String {
        "uitest_flow_quickadd"
    }

    override var mockDisplayName: String {
        "UITest QuickAdd Flow"
    }

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixture]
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
            .tapKeyboardDone()

        softAssertTrue(
            quickAdd.addButtonIsEnabled,
            message: "Header 'Add' must enable once name + kcal are filled per CLAUDE.md §7.2.3"
        )

        let caloriesAfter = quickAdd.tapAdd()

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

    func test_quickAdd_toolbarNavigation_walksFieldsForward() {
        let calories = CaloriesTabScreen(app)
        assertHittable(calories.rootElement, message: "Calories tab must be visible before logging per CLAUDE.md §7.2")

        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen(app)
        assertHittable(sheet.rootElement, timeout: Wait.defaultTimeout, message: "AddFoodSheet must be visible per CLAUDE.md §7.2")

        let quickAdd = sheet.searchScreen().tapQuickChip()
        assertHittable(quickAdd.rootElement, timeout: Wait.defaultTimeout, message: "Quick Add must be reachable per CLAUDE.md §7.2.3")

        quickAdd
            .setKcal(200)
            .tapKeyboardNext()
            .tapKeyboardNext()
            .tapKeyboardNext()
            .tapKeyboardNext()
            .typeName("Granola bar")
            .tapKeyboardDone()

        softAssertTrue(
            quickAdd.addButtonIsEnabled,
            message: "Header 'Add' must enable after all required fields filled via toolbar navigation per CLAUDE.md §7.2.3"
        )
    }
}
