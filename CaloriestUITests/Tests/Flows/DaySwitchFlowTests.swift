import CaloriestShared
import XCTest

final class DaySwitchFlowTests: MockSignedInUITest {

    override var mockUid: String {
        "uitest-flow-dayswitch-uid"
    }

    override var mockUsername: String {
        "uitest_dayswitch"
    }

    override var mockDisplayName: String {
        "UITest DaySwitch"
    }

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixtureLarge]
    }

    func test_daySwitchToNonToday_titleChanges_sectionsRemainExpanded_perCaloriesView() {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be hittable before day switch per CLAUDE.md §7.1"
        )

        assertHittable(
            calories.heroCard,
            message: "Hero card must be hittable on today per CLAUDE.md §7.1"
        )

        calories.tapCalendarToggle()

        softAssertTrue(
            calories.calendarIsExpanded,
            message: "Calendar must expand after title tap per CLAUDE.md §7.1"
        )

        let nextWeekButton = app.buttons["Next week"]
        _ = nextWeekButton.tapWhenHittable()

        calories.tapDayCell(column: 1)

        softAssertTrue(
            calories.jumpToTodayIsDisplayed,
            message: "Jump to today pill must appear when a non-today day is selected per CLAUDE.md §7.1 trailing pill rule"
        )

        assertHittable(
            calories.heroCard,
            message: "Hero card must remain hittable after day switch — page content must commit per CaloriesDayViewModel.loadedDay gating"
        )

        let breakfastSection = calories.mealSection(.breakfast)
        softAssertTrue(
            wait.forHittable(breakfastSection, timeout: Wait.defaultTimeout),
            message: "Breakfast section must remain hittable after day switch; sections stay expanded (collapse removed)"
        )

        let lunchSection = calories.mealSection(.lunch)
        softAssertTrue(
            wait.forHittable(lunchSection, timeout: Wait.defaultTimeout),
            message: "Lunch section must remain hittable after day switch per CaloriesView §7.1 fixed order"
        )
    }

    func test_daySwitchWhileCalendarOpen_calendarStaysExpanded_perCaloriesView() {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be hittable before day switch per CLAUDE.md §7.1"
        )

        calories.tapCalendarToggle()

        softAssertTrue(
            calories.calendarIsExpanded,
            message: "Calendar must expand after title tap per CLAUDE.md §7.1"
        )

        let nextWeekButton = app.buttons["Next week"]
        _ = nextWeekButton.tapWhenHittable()

        calories.tapDayCell(column: 1)

        softAssertTrue(
            calories.jumpToTodayIsDisplayed,
            message: "Jump to today pill must appear when a non-today day is selected per CLAUDE.md §7.1"
        )

        softAssertTrue(
            calories.calendarIsExpanded,
            message: "Calendar stays expanded after a day-select; only chevron/same-day tap collapses it per CaloriesView.handleDaySelect"
        )
    }

    func test_daySwitchThenJumpToToday_pillDisappears_andTodayContentRestores_perCaloriesView() {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be hittable at test start per CLAUDE.md §7.1"
        )

        calories.tapCalendarToggle()

        softAssertTrue(
            calories.calendarIsExpanded,
            message: "Calendar must be open before day tap"
        )

        let nextWeekButton = app.buttons["Next week"]
        _ = nextWeekButton.tapWhenHittable()

        calories.tapDayCell(column: 1)

        softAssertTrue(
            calories.jumpToTodayIsDisplayed,
            message: "Jump to today pill must appear after navigating away from today per CLAUDE.md §7.1"
        )

        assertHittable(
            calories.heroCard,
            message: "Hero card must be hittable on non-today day before jump"
        )

        calories.tapJumpToToday()

        let pillHidden = wait.forHidden(
            app.buttons.element(matching: Predicate.labelEquals("Jump to today").nsPredicate),
            timeout: Wait.defaultTimeout
        )
        XCTAssertTrue(
            pillHidden,
            "Jump to today pill must disappear after tapping it — title must read 'Today' per CLAUDE.md §7.1 titleText rule"
        )

        assertHittable(
            calories.heroCard,
            message: "Hero card must still be hittable after returning to today per CLAUDE.md §7.1"
        )

        assertHittable(
            calories.mealSection(.breakfast),
            message: "Breakfast section must be hittable on today after returning per CLAUDE.md §7.1 fixed meal order"
        )
    }
}
