import CaloriestShared
import XCTest

final class QuickAddSmokeTests: MockSignedInUITest {

    override var mockUid: String {
        "uitest-smoke-quickadd-uid"
    }

    override var mockUsername: String {
        "uitest_smoke_quickadd"
    }

    override var mockDisplayName: String {
        "UITest QuickAdd"
    }

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixture]
    }

    private func openQuickAdd() -> QuickAddScreen {
        let calories = CaloriesTabScreen(app)
        assertHittable(calories.rootElement, message: "Calories tab must be visible before opening sheet per CLAUDE.md §7.2")
        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen(app)
        assertHittable(sheet.rootElement, timeout: Wait.defaultTimeout, message: "AddFoodSheet must be visible per CLAUDE.md §7.2")
        return sheet.searchScreen().tapQuickChip()
    }

    func test_quickAdd_reaches_via_AddFoodSheet_quick_chip() {
        let quickAdd = openQuickAdd()
        assertHittable(
            quickAdd.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Quick Add kcal field must be visible after tapping the Quick chip per CLAUDE.md §7.2.3"
        )
        softAssertTrue(
            quickAdd.kcalFieldIsVisible,
            message: "Quick Add kcal field is the landing control per CLAUDE.md §7.2.3"
        )
        softAssertTrue(
            quickAdd.nameFieldIsVisible,
            message: "Quick Add name field must be present per CLAUDE.md §7.2.3"
        )
    }

    func test_quickAdd_keyboardDone_dismisses_keyboard() {
        let quickAdd = openQuickAdd()
        assertHittable(
            quickAdd.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Quick Add must be reachable per CLAUDE.md §7.2.3"
        )

        quickAdd
            .typeName("Mock Oats")
            .setKcal(120)

        softAssertTrue(
            quickAdd.keyboardIsVisible,
            message: "numberPad keyboard is up while editing kcal"
        )

        quickAdd.tapKeyboardDone()
        softAssertTrue(
            quickAdd.keyboardIsHidden,
            message: "The toolbar Done checkmark dismisses the keyboard per CLAUDE.md §7.2.3 UIKit toolbar contract"
        )
    }

    func test_quickAdd_addButton_disabled_when_kcal_zero_and_name_empty() {
        let quickAdd = openQuickAdd()
        assertHittable(
            quickAdd.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Quick Add must be reachable per CLAUDE.md §7.2.3"
        )
        softAssertTrue(
            quickAdd.addButtonIsDisabled,
            message: "Header 'Add' is disabled until canSave (kcal > 0 && name non-empty) per CLAUDE.md §7.2.3"
        )
    }

    func test_quickAdd_addButton_enabled_after_filling_required_fields() {
        let quickAdd = openQuickAdd()
        assertHittable(
            quickAdd.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Quick Add must be reachable per CLAUDE.md §7.2.3"
        )

        softAssertTrue(
            quickAdd.addButtonIsDisabled,
            message: "Header 'Add' starts disabled when kcal == 0 and name empty per CLAUDE.md §7.2.3"
        )

        quickAdd
            .typeName("Greek Yogurt")
            .setKcal(100)
            .tapKeyboardDone()

        softAssertTrue(
            quickAdd.addButtonIsEnabled,
            message: "Header 'Add' must enable once name non-empty and kcal > 0 per CLAUDE.md §7.2.3"
        )
    }
}
