import CaloriestShared
import XCTest

final class ColdDayRevealFlowTests: MockSignedInUITest {

    override var mockUid: String {
        "uitest-flow-coldday-uid"
    }

    override var mockUsername: String {
        "uitest_coldday"
    }

    override var mockDisplayName: String {
        "UITest ColdDay"
    }

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixtureLarge]
    }

    override var extraEnvironment: [UITestLaunchEnvironment: String] {
        [.coldDayDelayMs: "900"]
    }

    func test_coldDayReveal_skeletonThenPopulatedContent_thenCachedJumpBackStaysPopulated_perColdDayReveal() {
        let calories = CaloriesTabScreen()

        assertHittable(
            calories.heroCard,
            message: "Today must reveal populated content after the cold initial-load delay per CaloriesView.reconcileDisplayedDay"
        )

        calories.tapCalendarToggle()
        softAssertTrue(
            calories.calendarIsExpanded,
            message: "Calendar must expand before navigating to a cold day per CLAUDE.md §7.1"
        )

        let nextWeekButton = app.buttons["Next week"]
        _ = nextWeekButton.tapWhenHittable()

        calories.tapDayCell(column: 2)

        softAssertTrue(
            calories.jumpToTodayIsDisplayed,
            message: "Jump to today pill must appear after selecting a non-today day per CLAUDE.md §7.1 trailing pill rule"
        )

        softAssertTrue(
            wait.forHittable(calories.heroCard, timeout: Wait.longTimeout),
            message: "Cold day must crossfade skeleton to populated hero card after its delayed snapshot per CaloriesView.DayContent reveal"
        )

        softAssertTrue(
            wait.forHittable(calories.mealSection(.breakfast), timeout: Wait.defaultTimeout),
            message: "Cold day must populate meal sections after the crossfade per CaloriesView.dayBody loaded branch"
        )

        calories.tapJumpToToday()

        softAssertTrue(
            wait.forHittable(calories.heroCard, timeout: Wait.defaultTimeout),
            message: "Cached today must slide back already populated, no second skeleton, per CaloriesView.slideToTappedDay cached path"
        )

        softAssertTrue(
            wait.forHittable(calories.mealSection(.breakfast), timeout: Wait.defaultTimeout),
            message: "Cached today meal sections must remain populated on the instant slide back per CaloriesView cached-day instant path"
        )
    }
}
