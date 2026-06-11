import CaloriestShared
import XCTest

final class IngredientSearchScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Recipes.Search.view
    }

    private lazy var searchField = textField(AccessibilityID.Recipes.Search.field)
    private lazy var scanChip = button(AccessibilityID.Recipes.Search.scanChip)
    private lazy var idleState = element(AccessibilityID.Recipes.Search.idleState)
    private lazy var missState = element(AccessibilityID.Recipes.Search.missState)
    private lazy var dbSection = element(AccessibilityID.Recipes.Search.dbSection)
    private lazy var geminiRow = element(AccessibilityID.Recipes.Search.geminiRow)

    var isDisplayed: Bool {
        wait.forExists(rootElement)
    }

    var fieldIsVisible: Bool {
        wait.forExists(searchField)
    }

    var scanChipIsHittable: Bool {
        wait.forHittable(scanChip)
    }

    var idleStateIsVisible: Bool {
        wait.forExists(idleState)
    }

    var missStateIsVisible: Bool {
        wait.forExists(missState)
    }

    var dbSectionIsVisible: Bool {
        wait.forExists(dbSection)
    }

    @discardableResult
    func search(_ query: String) -> Self {
        logger.step("Search ingredients for '\(query)' (submit from keyboard)") { _ in
            _ = self.searchField.tapWhenHittable()
            self.searchField.typeText(query)
            self.searchField.typeText("\n")
        }
        return self
    }

    func dbResultIsListed(_ name: String, timeout: TimeInterval = Wait.defaultTimeout) -> Bool {
        wait.forExists(dbResultRow(named: name), timeout: timeout)
    }

    @discardableResult
    func tapDBResult(named name: String) -> RecipeIngredientsStepScreen {
        logger.step("Tap database result '\(name)' (selects + unwinds to step 2)") { _ in
            _ = self.dbResultRow(named: name).tapWhenHittable()
        }
        return RecipeIngredientsStepScreen()
    }

    @discardableResult
    func tapScanChip() -> IngredientScanScreen {
        logger.step("Tap 'Scan barcode' chip") { _ in
            _ = self.scanChip.tapWhenHittable()
        }
        return IngredientScanScreen()
    }

    private func dbResultRow(named name: String) -> XCUIElement {
        dbSection.buttons.matching(Predicate.labelContains(name).nsPredicate).firstMatch
    }
}

final class IngredientScanScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Recipes.Scan.view
    }

    private lazy var unsupportedState = element(AccessibilityID.Recipes.Scan.unsupportedState)
    private lazy var searchInsteadButton = button(AccessibilityID.Recipes.Scan.searchInsteadButton)

    var isDisplayed: Bool {
        wait.forExists(rootElement)
    }

    var unsupportedStateIsVisible: Bool {
        wait.forExists(unsupportedState)
    }

    var searchInsteadIsHittable: Bool {
        wait.forHittable(searchInsteadButton)
    }
}
