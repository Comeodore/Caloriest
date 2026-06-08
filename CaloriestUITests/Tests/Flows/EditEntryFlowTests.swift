import CaloriestShared
import XCTest

final class EditEntryFlowTests: MockSignedInUITest {

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixture]
    }

    func test_editEntry_changeName_diaryRowReflectsNewName_perCLAUDE_md_s7_1() {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.heroCard,
            message: "Calories tab hero must be visible before edit-entry flow per CLAUDE.md §7.1"
        )

        let breakfast = MealSectionScreen(meal: .breakfast)
        assertHittable(
            breakfast.rootElement,
            message: "Breakfast section must be visible — fixture seeds 'Mock Oats' at row 0"
        )

        logger.step("Tap diary row 0 (Mock Oats) to open EditEntry sheet") { _ in
            _ = breakfast.row(at: 0).tapWhenHittable()
        }

        let editEntry = EditEntryScreen()
        assertExists(
            editEntry.rootElement,
            timeout: Wait.defaultTimeout,
            message: "EditEntry sheet must appear per CLAUDE.md §7.1 / CaloriesView.sheet(item: $editingEntry)"
        )

        editEntry.typeName("Updated Oats")

        XCTAssertTrue(
            editEntry.saveButtonIsEnabled,
            "CLAUDE.md EditEntryViewModel.canSave: after typing a non-empty name with unchanged (valid) grams, Save must be enabled. " +
                "Mutant: canSave not reacting to name changes → Save stays disabled."
        )

        editEntry.tapSave()

        XCTAssertTrue(
            breakfast.diaryRowIsVisible(named: "Updated Oats"),
            "CLAUDE.md §7.1 / EditEntryViewModel.commit: after save, the diary row must reflect the new name 'Updated Oats'. " +
                "UITestDiaryStore.update is called by UITestDiaryRepository.updateEntry on commit, re-publishing the updated entry. " +
                "Mutant: UITestDiaryRepository.updateEntry not writing back to UITestDiaryStore → row still shows old name."
        )
    }

    func test_editEntry_changeGrams_diaryRowSubtitleReflectsNewGrams_perCLAUDE_md_s7_1() {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.heroCard,
            message: "Calories tab must be hittable per CLAUDE.md §7.1"
        )

        let breakfast = MealSectionScreen(meal: .breakfast)
        assertHittable(
            breakfast.rootElement,
            message: "Breakfast section must be visible before grams-edit flow"
        )

        logger.step("Tap diary row 0 (Mock Oats, grams=80) to open EditEntry sheet") { _ in
            _ = breakfast.row(at: 0).tapWhenHittable()
        }

        let editEntry = EditEntryScreen()
        assertExists(
            editEntry.rootElement,
            timeout: Wait.defaultTimeout,
            message: "EditEntry sheet must appear after row tap"
        )

        editEntry.typeGrams("200")

        editEntry.tapSave()

        XCTAssertTrue(
            breakfast.diaryRowSubtitleIsVisible("MockBrand · 200 g"),
            "CLAUDE.md §7.1 'brand · {grams} g' subtitle — after changing grams from 80 to 200, " +
                "the row subtitle must show 'MockBrand · 200 g'. " +
                "Fixture fixture-b1 has brand='MockBrand' and new grams=200; MealRow.infoSubtitle formats as '<brand> · <grams> g'. " +
                "Spec: MealRow.infoSubtitle = '<brand> · <grams> g' (CLAUDE.md §7.1); fixture brand from UITestEnvironment.diaryFixture. " +
                "Mutant: UITestDiaryRepository.updateEntry silently drops the new grams → subtitle still shows 'MockBrand · 80 g'."
        )
    }
}
