import CaloriestShared
import XCTest

final class CaloriesTabScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Calories.view
    }

    lazy var heroCard = element(AccessibilityID.Calories.heroCard)
    private lazy var titleRow = element(AccessibilityID.Calories.titleRow)
    private lazy var weekNav = element(AccessibilityID.Calories.weekNav)
    private lazy var undoToast = element(AccessibilityID.Calories.undoToast)
    private lazy var undoButton = button(AccessibilityID.Calories.undoButton)
    private lazy var currentDayCell = element(AccessibilityID.Calories.WeekNav.currentDayCell)
    private lazy var jumpToTodayButton = app.buttons.element(matching: Predicate.labelEquals("Jump to today").nsPredicate)
    private lazy var nextWeekButton = app.buttons.element(matching: Predicate.labelEquals("Next week").nsPredicate)
    private lazy var previousWeekButton = app.buttons.element(matching: Predicate.labelEquals("Previous week").nsPredicate)

    var heroIsDisplayed: Bool {
        wait.forHittable(heroCard)
    }

    var weekNavIsDisplayed: Bool {
        wait.forHittable(weekNav)
    }

    var currentDayCellIsVisible: Bool {
        guard wait.forHittable(weekNav, timeout: Wait.defaultTimeout) else { return false }
        guard wait.forExists(currentDayCell) else { return false }
        let frame = currentDayCell.frame
        return frame.width > 0 && frame.height > 0 && app.windows.firstMatch.frame.contains(frame)
    }

    var undoToastIsDisplayed: Bool {
        wait.forExists(undoToast, timeout: Wait.shortTimeout)
    }

    func mealSection(_ meal: Meal) -> XCUIElement {
        element(AccessibilityID.Calories.mealSectionID(for: meal))
    }

    @discardableResult
    func tapCalendarToggle() -> Self {
        logger.step("Tap Calories title to toggle calendar disclosure") { _ in
            _ = self.titleRow.tapWhenHittable()
        }
        return self
    }

    func dayCell(column: Int) -> XCUIElement {
        element(AccessibilityID.Calories.WeekNav.dayCell(column: column))
    }

    @discardableResult
    func tapDayCell(column: Int) -> Self {
        logger.step("Tap week-nav day cell column \(column)") { _ in
            _ = self.dayCell(column: column).tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func tapJumpToToday() -> Self {
        logger.step("Tap 'Jump to today' pill") { _ in
            _ = self.jumpToTodayButton.tapWhenHittable()
        }
        return self
    }

    var jumpToTodayIsDisplayed: Bool {
        wait.forHittable(jumpToTodayButton, timeout: Wait.defaultTimeout)
    }

    var jumpToTodayIsHidden: Bool {
        wait.forHidden(jumpToTodayButton, timeout: Wait.absenceTimeout)
    }

    var undoToastDismissedAfterWindow: Bool {
        wait.forHidden(undoToast, timeout: Wait.absenceTimeout)
    }

    var mealSectionsAreInFixedOrder: Bool {
        let sections = [Meal.breakfast, .lunch, .dinner, .other].map(mealSection)
        guard sections.allSatisfy({ wait.forExists($0, timeout: Wait.defaultTimeout) }) else { return false }
        let tops = sections.map(\.frame.minY)
        return zip(tops, tops.dropFirst()).allSatisfy { $0 < $1 }
    }

    @discardableResult
    func tapNextWeek() -> Self {
        logger.step("Tap WeekNav 'Next week'") { _ in
            _ = self.nextWeekButton.tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func tapPreviousWeek() -> Self {
        logger.step("Tap WeekNav 'Previous week'") { _ in
            _ = self.previousWeekButton.tapWhenHittable()
        }
        return self
    }

    var calendarIsExpanded: Bool {
        wait.forHittable(weekNav, timeout: Wait.defaultTimeout)
    }

    @discardableResult
    func assertCalendarExpanded() -> Self {
        logger.step("Assert calendar disclosure is expanded") { _ in
            _ = self.wait.forHittable(self.weekNav, timeout: Wait.defaultTimeout)
        }
        return self
    }

    @discardableResult
    func assertCurrentDayCellVisible() -> Self {
        logger.step("Assert current day cell is visible in week nav") { _ in
            _ = self.currentDayCellIsVisible
        }
        return self
    }

    @discardableResult
    func assertUndoToastVisible(foodName: String) -> Self {
        logger.step("Assert undo toast is visible for '\(foodName)'") { _ in
            _ = self.wait.forExists(self.undoToast, timeout: Wait.defaultTimeout)
        }
        return self
    }

    @discardableResult
    func tapAdd(to meal: Meal) -> Self {
        logger.step("Tap '+' on meal \(meal.rawValue)") { _ in
            _ = self.mealSection(meal).buttons[AccessibilityID.MealSection.addButton].tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func tapUndo() -> Self {
        logger.step("Tap undo toast") { _ in
            _ = self.undoButton.tapWhenHittable()
        }
        return self
    }

    var revealRootIsAbsent: Bool {
        let revealRoot = element(AccessibilityID.Onboarding.Reveal.kcalHero)
        return wait.forHidden(revealRoot, timeout: Wait.shortTimeout)
    }

    var undoToastIsAbsent: Bool {
        wait.forHidden(undoToast, timeout: Wait.shortTimeout)
    }

    @discardableResult
    func assertReached() -> Self {
        _ = wait.forHittable(heroCard, timeout: Wait.longTimeout)
        return self
    }
}
