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

    var heroIsDisplayed: Bool {
        wait.forVisible(heroCard)
    }

    var undoToastIsDisplayed: Bool {
        wait.forVisible(undoToast, timeout: Wait.shortTimeout)
    }

    func mealSection(_ meal: Meal) -> XCUIElement {
        element(AccessibilityID.Calories.mealSectionID(for: meal))
    }

    @discardableResult
    func tapTitle() -> Self {
        logger.step("Tap Calories title row (toggle calendar)") { _ in
            _ = titleRow.tapWhenHittable()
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
        _ = wait.forVisible(heroCard, timeout: Wait.longTimeout)
        return self
    }
}
