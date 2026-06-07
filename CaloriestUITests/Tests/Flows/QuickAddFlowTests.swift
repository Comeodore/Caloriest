import CaloriestShared
import XCTest

final class QuickAddFlowTests: MockSignedInUITest {

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixture]
    }

    func test_quickAdd_endToEnd_filledForm_dismisses_to_diary_with_new_row() {
        let calories = CaloriesTabScreen()
        assertHittable(calories.rootElement, message: "Calories tab must be visible before logging per CLAUDE.md §7.2")

        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(sheet.rootElement, timeout: Wait.defaultTimeout, message: "AddFoodSheet must be visible per CLAUDE.md §7.2")

        let quickAdd = sheet.searchScreen().tapQuickChip()
        assertHittable(quickAdd.rootElement, timeout: Wait.defaultTimeout, message: "Quick Add must be reachable per CLAUDE.md §7.2.3")

        quickAdd
            .typeName("Trail mix")
            .setKcal(300)

        softAssertTrue(
            quickAdd.saveButtonIsEnabled,
            message: "Header Save must enable once name + kcal are filled per CLAUDE.md §7.2.3"
        )

        let caloriesAfter = quickAdd.tapSave()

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

        softAssertTrue(
            MealSectionScreen(meal: .breakfast).diaryRowIsVisible(named: "Trail mix", timeout: Wait.longTimeout),
            message: "The Quick Add entry must appear immediately in the Breakfast diary section (optimistic UI) per CLAUDE.md §7.2.3"
        )
    }

    func test_quickAdd_nonDefaultGrams_diaryRowSubtitleShowsEnteredWeight() {
        let calories = CaloriesTabScreen()
        assertHittable(calories.rootElement, message: "Calories tab must be visible per CLAUDE.md §7.2")

        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(sheet.rootElement, timeout: Wait.defaultTimeout, message: "AddFoodSheet must be visible per CLAUDE.md §7.2")

        let quickAdd = sheet.searchScreen().tapQuickChip()
        assertHittable(quickAdd.rootElement, timeout: Wait.defaultTimeout, message: "Quick Add must be reachable per CLAUDE.md §7.2.3")

        quickAdd
            .typeName("Porridge")
            .setKcal(300)
            .setWeight(150)

        softAssertTrue(
            quickAdd.saveButtonIsEnabled,
            message: "Header Save must be enabled once name + kcal are filled per CLAUDE.md §7.2.3"
        )

        let caloriesAfter = quickAdd.tapSave()

        assertHittable(
            caloriesAfter.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Sheet must dismiss to Calories after commit per caloriest-add-food-sheet §5"
        )

        let mealSection = MealSectionScreen(meal: .breakfast)
        softAssertTrue(
            mealSection.diaryRowIsVisible(named: "Porridge", timeout: Wait.longTimeout),
            message: "The Quick Add entry must appear in Breakfast immediately (optimistic UI) per CLAUDE.md §7.2.3"
        )
        softAssertTrue(
            mealSection.diaryRowSubtitleIsVisible("150 g", timeout: Wait.longTimeout),
            message: "MealRow subtitle must show the user-entered weight '150 g'. " +
                "Spec: MealRow.infoSubtitle = MacroFormat.grams(entry.grams) + ' g'; entry.grams = 150 per CLAUDE.md §7.2.3"
        )
    }
}
