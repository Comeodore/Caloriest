import CaloriestShared
import XCTest

final class CaloriesTabScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Calories.view
    }

    private lazy var heroCard = element(AccessibilityID.Calories.heroCard)
    private lazy var titleRow = element(AccessibilityID.Calories.titleRow)
    private lazy var weekNav = element(AccessibilityID.Calories.weekNav)
    private lazy var undoToast = element(AccessibilityID.Calories.undoToast)
    private lazy var undoButton = button(AccessibilityID.Calories.undoButton)
    private lazy var currentDayCell = element(AccessibilityID.Calories.WeekNav.currentDayCell)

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

    func mealRow(at index: Int, in meal: Meal) -> XCUIElement {
        element(AccessibilityID.Calories.mealRowID(in: meal, at: index))
    }

    @discardableResult
    func tapCalendarToggle() -> Self {
        logger.step("Tap Calories title to toggle calendar disclosure") { _ in
            _ = titleRow.tapWhenHittable()
        }
        return self
    }

    var calendarIsExpanded: Bool {
        wait.forHittable(weekNav, timeout: Wait.defaultTimeout)
    }

    @discardableResult
    func assertCalendarExpanded() -> Self {
        logger.step("Assert calendar disclosure is expanded") { _ in
            _ = wait.forHittable(weekNav, timeout: Wait.defaultTimeout)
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
    func swipeRowToDelete(at index: Int, in meal: Meal) -> Self {
        logger.step("Swipe-to-delete row \(index) in \(meal.rawValue)") { _ in
            let row = self.mealRow(at: index, in: meal)
            _ = row.waitForExistence(timeout: Wait.defaultTimeout)
            row.swipeLeft()
            let deleteButton = self.app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Delete'")).firstMatch
            _ = deleteButton.tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func assertUndoToastVisible(foodName: String) -> Self {
        logger.step("Assert undo toast is visible for '\(foodName)'") { _ in
            _ = wait.forExists(self.undoToast, timeout: Wait.defaultTimeout)
        }
        return self
    }

    @discardableResult
    func assertRowVisible(_ index: Int, in meal: Meal) -> Self {
        logger.step("Assert row \(index) in \(meal.rawValue) is visible") { _ in
            _ = wait.forHittable(self.mealRow(at: index, in: meal), timeout: Wait.defaultTimeout)
        }
        return self
    }

    @discardableResult
    func assertRowAbsent(_ index: Int, in meal: Meal) -> Self {
        logger.step("Assert row \(index) in \(meal.rawValue) is absent") { _ in
            _ = wait.forHidden(self.mealRow(at: index, in: meal), timeout: Wait.absenceTimeout)
        }
        return self
    }

    @discardableResult
    func tapAdd(to meal: Meal) -> Self {
        logger.step("Tap '+' on meal \(meal.rawValue)") { _ in
            _ = mealSection(meal).buttons[AccessibilityID.MealSection.addButton].tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func tapUndo() -> Self {
        logger.step("Tap undo toast") { _ in
            _ = undoButton.tapWhenHittable()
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
