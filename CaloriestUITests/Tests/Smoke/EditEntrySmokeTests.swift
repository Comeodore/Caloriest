import CaloriestShared
import XCTest

final class EditEntrySmokeTests: MockSignedInUITest {

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixture]
    }

    func test_editEntry_sheetOpens_whenDiaryRowTapped_perCLAUDE_md_s7_1() {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.heroCard,
            message: "Calories tab hero card must be hittable per CLAUDE.md §7.1 before diary-row tap"
        )

        let breakfast = MealSectionScreen(meal: .breakfast)
        assertHittable(
            breakfast.rootElement,
            message: "Breakfast section must be visible — fixture seeds rows there (UITestEnvironment.diaryFixture)"
        )

        logger.step("Tap the first breakfast diary row to open EditEntry sheet") { _ in
            _ = breakfast.row(at: 0).tapWhenHittable()
        }

        let editEntry = EditEntryScreen()
        assertExists(
            editEntry.rootElement,
            timeout: Wait.defaultTimeout,
            message: "CLAUDE.md §7.1 / EditEntryView: tapping a diary row presents the EditEntry sheet " +
                "(.sheet(item: $editingEntry)) — sheet must appear with its root accessibility id."
        )

        XCTAssertTrue(
            editEntry.nameFieldIsHittable,
            "CLAUDE.md EditEntryView: EditEntry.nameField must be hittable inside the sheet. " +
                "Mutant: missing .accessibilityIdentifier on the name TextField → field not found."
        )

        XCTAssertTrue(
            editEntry.gramsFieldIsHittable,
            "CLAUDE.md EditEntryView: EditEntry.gramsField must be hittable inside the sheet. " +
                "Mutant: missing identifier → grams field not reachable from tests."
        )

        XCTAssertTrue(
            editEntry.saveButtonIsHittable,
            "CLAUDE.md EditEntryView: EditEntry.saveButton must be hittable when the entry is valid " +
                "(fixture has non-empty name + grams > 0). " +
                "Mutant: canSave starts false → Save disabled, user cannot commit."
        )
    }
}
