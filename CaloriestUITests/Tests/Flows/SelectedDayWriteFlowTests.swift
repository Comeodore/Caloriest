import CaloriestShared
import XCTest

final class SelectedDayWriteFlowTests: MockSignedInUITest {

    override var mockUid: String {
        "uitest-flow-selday-uid"
    }

    override var mockUsername: String {
        "uitest_selday"
    }

    override var mockDisplayName: String {
        "UITest SelectedDay"
    }

    func test_quickAdd_onNonTodayDay_rowAppearsOnSelectedDay_andAbsentOnToday() {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be hittable before day selection per CLAUDE.md §7.1"
        )

        selectNextWeekMonday(on: calories)

        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(
            sheet.rootElement,
            timeout: Wait.defaultTimeout,
            message: "AddFoodSheet must be visible when tapping '+' on non-today day per CLAUDE.md §7.2"
        )

        let quickAdd = sheet.searchScreen().tapQuickChip()
        assertHittable(
            quickAdd.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Quick Add must be reachable per CLAUDE.md §7.2.3"
        )

        quickAdd.typeName("Away Day Snack").setKcal(200)

        let caloriesAfter = quickAdd.tapSave()

        assertHittable(
            caloriesAfter.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Sheet must dismiss back to Calories after commit per caloriest-add-food-sheet §5"
        )

        let foodRow = app.staticTexts.element(
            matching: Predicate.labelContains("Away Day Snack").nsPredicate
        )
        assertExists(
            foodRow,
            timeout: Wait.longTimeout,
            message: "Entry must appear on the selected non-today day per CLAUDE.md §7.2 Feature 2 fix"
        )

        assertRowAbsentOnToday(caloriesAfter: caloriesAfter, foodName: "Away Day Snack")
    }

    private func selectNextWeekMonday(on calories: CaloriesTabScreen) {
        calories.tapCalendarToggle()
        softAssertTrue(
            calories.calendarIsExpanded,
            message: "Calendar must expand after title tap per CLAUDE.md §7.1"
        )
        _ = app.buttons["Next week"].tapWhenHittable()
        calories.tapDayCell(column: 1)
        softAssertTrue(
            calories.jumpToTodayIsDisplayed,
            message: "Jump to today pill must appear when non-today day selected per CLAUDE.md §7.1"
        )
        assertHittable(
            calories.heroCard,
            message: "Hero card must be hittable on non-today selected day per CLAUDE.md §7.1"
        )
    }

    private func assertRowAbsentOnToday(caloriesAfter: CaloriesTabScreen, foodName: String) {
        caloriesAfter.tapJumpToToday()
        let pillHidden = wait.forHidden(
            app.buttons.element(matching: Predicate.labelEquals("Jump to today").nsPredicate),
            timeout: Wait.defaultTimeout
        )
        XCTAssertTrue(
            pillHidden,
            "Jump to today pill must disappear after tapping — confirms return to today per CLAUDE.md §7.1"
        )
        let rowOnToday = app.staticTexts.element(
            matching: Predicate.labelContains(foodName).nsPredicate
        )
        softAssertHidden(
            rowOnToday,
            timeout: Wait.defaultTimeout,
            message: "Entry saved on non-today day must NOT appear on today per CLAUDE.md §7.2 Feature 2 fix"
        )
    }
}
