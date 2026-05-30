import CaloriestShared
import XCTest

final class QuickAddScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.AddFoodSheet.QuickAdd.kcalField
    }

    private lazy var nameField = element(AccessibilityID.AddFoodSheet.QuickAdd.nameField)
    private lazy var kcalField = element(AccessibilityID.AddFoodSheet.QuickAdd.kcalField)
    private lazy var kcalDecrement = element(AccessibilityID.AddFoodSheet.QuickAdd.kcalDecrement)
    private lazy var kcalIncrement = element(AccessibilityID.AddFoodSheet.QuickAdd.kcalIncrement)
    private lazy var proteinField = element(AccessibilityID.AddFoodSheet.QuickAdd.proteinField)
    private lazy var fatField = element(AccessibilityID.AddFoodSheet.QuickAdd.fatField)
    private lazy var carbsField = element(AccessibilityID.AddFoodSheet.QuickAdd.carbsField)
    private lazy var saveButton = element(AccessibilityID.AddFoodSheet.QuickAdd.saveButton)
    private lazy var addToMealButton = element(AccessibilityID.AddFoodSheet.QuickAdd.addToMealButton)
    private lazy var keyboardDoneButton = element(AccessibilityID.AddFoodSheet.QuickAdd.keyboardDoneButton)

    var kcalFieldIsVisible: Bool {
        wait.forHittable(kcalField)
    }

    var nameFieldIsVisible: Bool {
        wait.forHittable(nameField)
    }

    var saveButtonIsEnabled: Bool {
        wait.forEnabled(saveButton, timeout: Wait.shortTimeout)
    }

    var saveButtonIsDisabled: Bool {
        guard saveButton.waitForExistence(timeout: Wait.defaultTimeout) else { return false }
        return !saveButton.isEnabled
    }

    var addToMealButtonIsDisabled: Bool {
        guard addToMealButton.waitForExistence(timeout: Wait.defaultTimeout) else { return false }
        return !addToMealButton.isEnabled
    }

    var addToMealButtonIsEnabled: Bool {
        wait.forEnabled(addToMealButton, timeout: Wait.defaultTimeout)
    }

    var addToMealButtonIsHittable: Bool {
        wait.forHittable(addToMealButton, timeout: Wait.defaultTimeout)
    }

    var keyboardIsVisible: Bool {
        app.keyboards.element.waitForExistence(timeout: Wait.defaultTimeout)
    }

    var keyboardIsHidden: Bool {
        wait.forHidden(app.keyboards.element, timeout: Wait.defaultTimeout)
    }

    @discardableResult
    func typeName(_ name: String) -> Self {
        logger.step("Type Quick Add name '\(name)'") { _ in
            _ = nameField.tapWhenHittable()
            nameField.typeText(name)
        }
        return self
    }

    @discardableResult
    func setKcal(_ value: Int) -> Self {
        logger.step("Set Quick Add kcal to \(value)") { _ in
            _ = kcalField.tapWhenHittable()
            kcalField.typeText("\(value)")
        }
        return self
    }

    @discardableResult
    func setProtein(_ value: Int) -> Self {
        logger.step("Set Quick Add protein to \(value)") { _ in
            _ = proteinField.tapWhenHittable()
            proteinField.typeText("\(value)")
        }
        return self
    }

    @discardableResult
    func tapIncrement() -> Self {
        logger.step("Tap Quick Add kcal increment") { _ in
            _ = kcalIncrement.tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func tapDecrement() -> Self {
        logger.step("Tap Quick Add kcal decrement") { _ in
            _ = kcalDecrement.tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func dismissKeyboard() -> Self {
        logger.step("Dismiss the keyboard via the accessory Done button") { _ in
            if keyboardDoneButton.waitForExistence(timeout: Wait.shortTimeout) {
                _ = keyboardDoneButton.tapWhenHittable(timeout: Wait.shortTimeout)
            }
        }
        return self
    }

    @discardableResult
    func tapSave() -> CaloriesTabScreen {
        logger.step("Tap Quick Add header Save → commits and dismisses sheet") { _ in
            _ = saveButton.tapWhenHittable()
        }
        return CaloriesTabScreen(app)
    }

    @discardableResult
    func tapAddToMeal() -> CaloriesTabScreen {
        logger.step("Tap 'Add to {Meal}' footer → commits and dismisses sheet") { _ in
            _ = addToMealButton.tapWhenHittable()
        }
        return CaloriesTabScreen(app)
    }
}
