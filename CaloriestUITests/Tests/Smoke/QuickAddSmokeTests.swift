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
    }

    func test_quickAdd_macrosSection_collapsedByDefault_expandsOnTap() {
        let quickAdd = openQuickAdd()
        assertHittable(
            quickAdd.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Quick Add must be reachable per CLAUDE.md §7.2.3"
        )
        softAssertTrue(
            quickAdd.proteinFieldIsAbsent,
            message: "Macros section is collapsed by default — macro fields are hidden per CLAUDE.md §7.2.3"
        )
        quickAdd.expandMacros()
        softAssertTrue(
            quickAdd.proteinFieldIsVisible,
            message: "Tapping the Macros disclosure reveals the macro fields per CLAUDE.md §7.2.3"
        )
    }

    func test_quickAdd_kcal_input_capped_to_four_digits() {
        let quickAdd = openQuickAdd()
        assertHittable(
            quickAdd.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Quick Add must be reachable per CLAUDE.md §7.2.3"
        )
        quickAdd.setKcal(22_222)
        softAssertTrue(
            quickAdd.kcalValue == "2222",
            message: "kcal input is blocked beyond 4 digits — the 5th digit is rejected, not reset, per CLAUDE.md §7.2.3"
        )
    }

    func test_quickAdd_protein_input_capped_to_three_digits() {
        let quickAdd = openQuickAdd()
        assertHittable(
            quickAdd.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Quick Add must be reachable per CLAUDE.md §7.2.3"
        )
        quickAdd.expandMacros()
        softAssertTrue(
            quickAdd.proteinFieldIsVisible,
            message: "Protein field must be visible after expanding Macros section per CLAUDE.md §7.2.3"
        )
        quickAdd.setProtein(1234)
        softAssertTrue(
            quickAdd.proteinValue == "123",
            message: "Macro input is blocked beyond 3 digits — the 4th digit is rejected per CLAUDE.md §7.2.3"
        )
    }

    func test_quickAdd_name_input_capped_to_40_chars() {
        let quickAdd = openQuickAdd()
        assertHittable(
            quickAdd.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Quick Add must be reachable per CLAUDE.md §7.2.3"
        )
        quickAdd.typeName(String(repeating: "a", count: 45))
        softAssertTrue(
            quickAdd.nameValue.count == 40,
            message: "Name input is capped at 40 chars so a long name fits the truncated MealRow per CLAUDE.md §7.2.3"
        )
    }
}
