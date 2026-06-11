import CaloriestShared
import XCTest

final class RecipeNameStepScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Recipes.Builder.nameStep
    }

    private lazy var nameField = textField(AccessibilityID.Recipes.Builder.nameField)
    private lazy var liquidToggle = switcher(AccessibilityID.Recipes.Builder.liquidToggle)
    private lazy var nextButtonElement = button(AccessibilityID.Recipes.Builder.nameNextButton)
    private lazy var cancelButtonElement = button(AccessibilityID.Recipes.Builder.cancelButton)

    var isDisplayed: Bool {
        wait.forExists(rootElement)
    }

    var nameFieldIsVisible: Bool {
        wait.forExists(nameField)
    }

    var liquidToggleIsVisible: Bool {
        wait.forExists(liquidToggle)
    }

    var nextIsEnabled: Bool {
        wait.forEnabled(nextButtonElement, timeout: Wait.shortTimeout)
    }

    var nextIsDisabled: Bool {
        nextButtonElement.existsAndDisabled
    }

    @discardableResult
    func typeName(_ name: String) -> Self {
        logger.step("Type recipe name '\(name)'") { _ in
            _ = self.nameField.tapWhenHittable()
            self.nameField.typeText(name)
        }
        return self
    }

    @discardableResult
    func setLiquidOn() -> Self {
        logger.step("Toggle 'Liquid' switcher on") { _ in
            _ = self.liquidToggle.tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func tapNext() -> RecipeIngredientsStepScreen {
        logger.step("Tap Next on the Name step") { _ in
            _ = self.nextButtonElement.tapWhenHittable()
        }
        return RecipeIngredientsStepScreen()
    }

    @discardableResult
    func tapCancel() -> RecipesTabScreen {
        logger.step("Tap Cancel on the Name step") { _ in
            _ = self.cancelButtonElement.tapWhenHittable()
        }
        return RecipesTabScreen()
    }
}
