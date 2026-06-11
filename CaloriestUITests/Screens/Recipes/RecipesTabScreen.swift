import CaloriestShared
import XCTest

final class RecipesTabScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Recipes.view
    }

    private lazy var newRecipeCTAButton = button(AccessibilityID.Recipes.newRecipeCTA)
    private lazy var emptyStateView = element(AccessibilityID.Recipes.emptyState)
    private lazy var emptyNewRecipeCTA = button(AccessibilityID.Recipes.emptyNewRecipeButton)
    private lazy var listCard = element(AccessibilityID.Recipes.listCard)
    private lazy var undoToast = element(AccessibilityID.Recipes.undoToast)
    private lazy var undoButtonElement = button(AccessibilityID.Recipes.undoButton)

    var isDisplayed: Bool {
        wait.forHittable(rootElement)
    }

    var titleIsVisible: Bool {
        wait.forExists(app.staticTexts.element(matching: Predicate.labelEquals("Recipes").nsPredicate))
    }

    var newRecipeCTAIsHittable: Bool {
        wait.forHittable(newRecipeCTAButton)
    }

    var emptyStateIsVisible: Bool {
        wait.forExists(emptyStateView)
    }

    var emptyNewRecipeCTAIsHittable: Bool {
        wait.forHittable(emptyNewRecipeCTA)
    }

    var listCardIsVisible: Bool {
        wait.forExists(listCard)
    }

    var undoToastIsDisplayed: Bool {
        wait.forExists(undoToast)
    }

    var undoToastIsAbsent: Bool {
        wait.forHidden(undoToast, timeout: Wait.absenceTimeout)
    }

    func row(at index: Int) -> XCUIElement {
        element(AccessibilityID.Recipes.rowID(at: index))
    }

    func recipeNameIsVisible(_ name: String, timeout: TimeInterval = Wait.defaultTimeout) -> Bool {
        wait.forExists(scopedStaticText(labelContaining: name), timeout: timeout)
    }

    func recipeNameIsAbsent(_ name: String, timeout: TimeInterval = Wait.absenceTimeout) -> Bool {
        wait.forHidden(scopedStaticText(labelContaining: name), timeout: timeout)
    }

    func recipeSublineIsVisible(_ subline: String, timeout: TimeInterval = Wait.defaultTimeout) -> Bool {
        let label = rootElement.staticTexts.element(matching: Predicate.labelEquals(subline).nsPredicate)
        return wait.forExists(label, timeout: timeout)
    }

    @discardableResult
    func open() -> Self {
        logger.step("Open Recipes tab via the native tab bar") { _ in
            _ = self.tabButton(.recipes).tapWhenHittable()
            _ = self.waitUntilDisplayed()
        }
        return self
    }

    @discardableResult
    func tapNewRecipe() -> RecipeNameStepScreen {
        logger.step("Tap pinned 'New recipe' CTA") { _ in
            _ = self.newRecipeCTAButton.tapWhenHittable()
        }
        return RecipeNameStepScreen()
    }

    @discardableResult
    func tapEmptyStateNewRecipe() -> RecipeNameStepScreen {
        logger.step("Tap empty-state 'New recipe' CTA") { _ in
            _ = self.emptyNewRecipeCTA.tapWhenHittable()
        }
        return RecipeNameStepScreen()
    }

    @discardableResult
    func openRecipe(at index: Int) -> RecipeNameStepScreen {
        logger.step("Tap recipe row \(index) to open the editor") { _ in
            _ = self.row(at: index).tapWhenHittable()
        }
        return RecipeNameStepScreen()
    }

    @discardableResult
    func swipeRowAndTapDelete(at index: Int) -> Self {
        logger.step("Swipe recipe row \(index) and tap Delete") { _ in
            let target = self.row(at: index)
            _ = target.waitForExistence(timeout: Wait.defaultTimeout)
            let startCoord = target.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.5))
            let endCoord = target.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5))
            startCoord.press(forDuration: 0.05, thenDragTo: endCoord)
            let deleteButton = target.buttons
                .matching(Predicate.labelContainsCaseInsensitive("Delete").nsPredicate)
                .firstMatch
            _ = deleteButton.tapWhenHittable()
        }
        return self
    }

    var deleteAlertIsVisible: Bool {
        wait.forExists(alert)
    }

    var deleteAlertKeepsHistoryMessageIsVisible: Bool {
        let message = alert.staticTexts.element(
            matching: Predicate.labelEquals("Past diary entries are kept.").nsPredicate
        )
        return wait.forExists(message)
    }

    @discardableResult
    func confirmDeleteAlert() -> Self {
        logger.step("Confirm 'Delete recipe?' alert") { _ in
            _ = self.alert.buttons["Delete"].tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func tapUndo() -> Self {
        logger.step("Tap Undo on the recipe deletion toast") { _ in
            _ = self.undoButtonElement.tapWhenHittable()
        }
        return self
    }

    private func scopedStaticText(labelContaining substring: String) -> XCUIElement {
        rootElement.staticTexts.element(matching: Predicate.labelContains(substring).nsPredicate)
    }
}
