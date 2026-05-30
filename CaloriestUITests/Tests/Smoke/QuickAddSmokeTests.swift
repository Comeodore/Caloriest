import CaloriestShared
import XCTest

final class QuickAddSmokeTests: BaseUITest {

    override var launchArguments: [UITestLaunchArgument] {
        [
            .uiTesting, .resetState, .disableAnimations, .bypassFirebase,
            .mockSignedIn, .skipOnboarding, .seedDiaryFixture
        ]
    }

    override var launchEnvironment: [UITestLaunchEnvironment: String] {
        [
            .mockUid: "uitest-smoke-quickadd-uid",
            .mockUsername: "uitest_smoke_quickadd",
            .mockDisplayName: "UITest QuickAdd",
            .mockProfileCompleteRaw: "true"
        ]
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

    func test_quickAdd_footerCTA_reachableWhileEditing_and_done_dismisses_keyboard() {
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
        softAssertTrue(
            quickAdd.addToMealButtonIsHittable,
            message: "'Add to {Meal}' stays above the keyboard (safeAreaInset) so it is tappable while a numeric field is focused — owner-approved P20 keyboard contract"
        )

        quickAdd.dismissKeyboard()
        softAssertTrue(
            quickAdd.keyboardIsHidden,
            message: "The keyboard 'Done' accessory dismisses the keyboard — owner-approved P20 keyboard contract"
        )
    }

    func test_quickAdd_save_disabled_when_kcal_zero_and_name_empty() {
        let quickAdd = openQuickAdd()
        assertHittable(
            quickAdd.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Quick Add must be reachable per CLAUDE.md §7.2.3"
        )
        softAssertTrue(
            quickAdd.saveButtonIsDisabled,
            message: "Header Save is disabled until canSave (kcal > 0 && name non-empty) per CLAUDE.md §7.2.3"
        )
        softAssertTrue(
            quickAdd.addToMealButtonIsDisabled,
            message: "Footer 'Add to {Meal}' is disabled until canSave per CLAUDE.md §7.2.3"
        )
    }
}
