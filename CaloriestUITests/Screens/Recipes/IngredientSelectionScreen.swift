import CaloriestShared
import XCTest

final class IngredientSelectionScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Recipes.Selection.view
    }

    private lazy var findNewButton = button(AccessibilityID.Recipes.Selection.findNewRow)
    private lazy var filterField = textField(AccessibilityID.Recipes.Selection.filterField)
    private lazy var addButtonElement = button(AccessibilityID.Recipes.Selection.addButton)
    private lazy var emptyStateView = element(AccessibilityID.Recipes.Selection.emptyState)

    var isDisplayed: Bool {
        wait.forExists(rootElement)
    }

    var findNewRowIsHittable: Bool {
        wait.forHittable(findNewButton)
    }

    var addIsEnabled: Bool {
        wait.forEnabled(addButtonElement, timeout: Wait.shortTimeout)
    }

    var emptyStateIsVisible: Bool {
        wait.forExists(emptyStateView)
    }

    func ingredientIsListed(_ name: String, timeout: TimeInterval = Wait.defaultTimeout) -> Bool {
        wait.forExists(ingredientRow(named: name), timeout: timeout)
    }

    func ingredientIsAbsent(_ name: String, timeout: TimeInterval = Wait.shortTimeout) -> Bool {
        wait.forHidden(ingredientRow(named: name), timeout: timeout)
    }

    @discardableResult
    func toggleIngredient(named name: String) -> Self {
        logger.step("Toggle ingredient '\(name)' in the selection list") { _ in
            _ = self.ingredientRow(named: name).tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func typeFilter(_ text: String) -> Self {
        logger.step("Type '\(text)' into the history filter") { _ in
            _ = self.filterField.tapWhenHittable()
            self.filterField.typeText(text)
        }
        return self
    }

    @discardableResult
    func tapAdd() -> RecipeIngredientsStepScreen {
        logger.step("Tap header 'Add' to append the selection") { _ in
            _ = self.addButtonElement.tapWhenHittable()
        }
        return RecipeIngredientsStepScreen()
    }

    @discardableResult
    func tapFindNew() -> IngredientSearchScreen {
        logger.step("Tap pinned 'Find new ingredient' row") { _ in
            _ = self.findNewButton.tapWhenHittable()
        }
        return IngredientSearchScreen()
    }

    private func ingredientRow(named name: String) -> XCUIElement {
        rootElement.buttons.matching(Predicate.labelContains(name).nsPredicate).firstMatch
    }
}
