import CaloriestShared
import XCTest

final class RecipeReviewStepScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Recipes.Builder.reviewStep
    }

    private lazy var cookedWeightField = textField(AccessibilityID.Recipes.Builder.cookedWeightField)
    private lazy var previewCard = element(AccessibilityID.Recipes.Builder.previewCard)
    private lazy var saveButtonElement = button(AccessibilityID.Recipes.Builder.saveButton)
    private lazy var backButtonElement = button(AccessibilityID.Recipes.Builder.backButton)

    var isDisplayed: Bool {
        wait.forExists(rootElement)
    }

    var previewCardIsVisible: Bool {
        wait.forExists(previewCard)
    }

    var saveIsEnabled: Bool {
        wait.forEnabled(saveButtonElement, timeout: Wait.shortTimeout)
    }

    func previewOverlineIs(_ overline: String, timeout: TimeInterval = Wait.defaultTimeout) -> Bool {
        let label = previewCard.staticTexts.element(matching: Predicate.labelEquals(overline).nsPredicate)
        return wait.forExists(label, timeout: timeout)
    }

    func previewHeroKcalIs(_ kcal: String, timeout: TimeInterval = Wait.defaultTimeout) -> Bool {
        let label = previewCard.staticTexts.element(matching: Predicate.labelEquals(kcal).nsPredicate)
        return wait.forExists(label, timeout: timeout)
    }

    func deltaChipIsVisible(_ text: String, timeout: TimeInterval = Wait.defaultTimeout) -> Bool {
        let label = rootElement.staticTexts.element(matching: Predicate.labelEquals(text).nsPredicate)
        return wait.forExists(label, timeout: timeout)
    }

    @discardableResult
    func typeCookedWeight(_ grams: String) -> Self {
        logger.step("Type '\(grams)' into the cooked-weight field") { _ in
            _ = self.cookedWeightField.tapWhenHittable()
            self.cookedWeightField.typeText(grams)
        }
        return self
    }

    @discardableResult
    func tapSave() -> RecipesTabScreen {
        logger.step("Tap Save on the Review step") { _ in
            _ = self.saveButtonElement.tapWhenHittable()
        }
        return RecipesTabScreen()
    }

    @discardableResult
    func tapBack() -> RecipeIngredientsStepScreen {
        logger.step("Tap Back on the Review step") { _ in
            _ = self.backButtonElement.tapWhenHittable()
        }
        return RecipeIngredientsStepScreen()
    }
}
