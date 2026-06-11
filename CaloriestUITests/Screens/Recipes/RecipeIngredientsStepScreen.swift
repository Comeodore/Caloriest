import CaloriestShared
import XCTest

final class RecipeIngredientsStepScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Recipes.Builder.ingredientsStep
    }

    private lazy var addIngredientButton = button(AccessibilityID.Recipes.Builder.addIngredientRow)
    private lazy var nextButtonElement = button(AccessibilityID.Recipes.Builder.ingredientsNextButton)
    private lazy var runningTotal = element(AccessibilityID.Recipes.Builder.runningTotal)
    private lazy var rowUndoToast = element(AccessibilityID.Recipes.Builder.rowUndoToast)
    private lazy var rowUndoButtonElement = button(AccessibilityID.Recipes.Builder.rowUndoButton)

    var isDisplayed: Bool {
        wait.forExists(rootElement)
    }

    var addIngredientIsHittable: Bool {
        wait.forHittable(addIngredientButton)
    }

    var nextIsEnabled: Bool {
        wait.forEnabled(nextButtonElement, timeout: Wait.shortTimeout)
    }

    var rowUndoToastIsDisplayed: Bool {
        wait.forExists(rowUndoToast)
    }

    func row(at index: Int) -> XCUIElement {
        element(AccessibilityID.Recipes.Builder.ingredientRowID(at: index))
    }

    func rowIsVisible(at index: Int, timeout: TimeInterval = Wait.defaultTimeout) -> Bool {
        wait.forExists(row(at: index), timeout: timeout)
    }

    func rowNamedIsVisible(_ name: String, timeout: TimeInterval = Wait.defaultTimeout) -> Bool {
        let label = rootElement.staticTexts.element(matching: Predicate.labelEquals(name).nsPredicate)
        return wait.forExists(label, timeout: timeout)
    }

    func runningTotalContains(_ fragment: String, timeout: TimeInterval = Wait.defaultTimeout) -> Bool {
        wait.forPredicate(.labelContains(fragment), element: runningTotal, timeout: timeout)
    }

    @discardableResult
    func typeGrams(_ grams: String, atRow index: Int) -> Self {
        logger.step("Type '\(grams)' into the grams chip of row \(index)") { _ in
            let field = self.gramsField(atRow: index)
            _ = field.tapWhenHittable()
            field.typeText(grams)
        }
        return self
    }

    @discardableResult
    func focusGramsField(atRow index: Int) -> Self {
        logger.step("Focus the grams chip of row \(index)") { _ in
            _ = self.gramsField(atRow: index).tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func dismissPadByTappingOutside() -> Self {
        logger.step("Tap outside the grams chips to dismiss the numberPad") { _ in
            self.rootElement.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()
        }
        return self
    }

    @discardableResult
    func tapAddIngredient() -> IngredientSelectionScreen {
        logger.step("Tap dashed '+ Add ingredient' row") { _ in
            _ = self.addIngredientButton.tapWhenHittable()
        }
        return IngredientSelectionScreen()
    }

    @discardableResult
    func tapNext() -> RecipeReviewStepScreen {
        logger.step("Tap Next on the Ingredients step") { _ in
            _ = self.nextButtonElement.tapWhenHittable()
        }
        return RecipeReviewStepScreen()
    }

    @discardableResult
    func swipeRowAndTapDelete(at index: Int) -> Self {
        logger.step("Swipe ingredient row \(index) and tap Delete") { _ in
            let target = self.row(at: index)
            _ = target.waitForExistence(timeout: Wait.defaultTimeout)
            target.swipeLeft()
            let deleteButton = self.rootElement.buttons
                .matching(Predicate.labelContainsCaseInsensitive("Delete").nsPredicate)
                .firstMatch
            _ = deleteButton.tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func tapRowUndo() -> Self {
        logger.step("Tap Undo on the ingredient-row deletion toast") { _ in
            _ = self.rowUndoButtonElement.tapWhenHittable()
        }
        return self
    }

    private func gramsField(atRow index: Int) -> XCUIElement {
        row(at: index).textFields.firstMatch
    }
}
