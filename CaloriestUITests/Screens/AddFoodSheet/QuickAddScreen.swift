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
    private lazy var addButton = element(AccessibilityID.AddFoodSheet.QuickAdd.saveButton)
    private lazy var keyboardDoneButton = element(AccessibilityID.AddFoodSheet.QuickAdd.keyboardDoneButton)
    private lazy var keyboardPreviousButton = element(AccessibilityID.AddFoodSheet.QuickAdd.keyboardPreviousButton)
    private lazy var keyboardNextButton = element(AccessibilityID.AddFoodSheet.QuickAdd.keyboardNextButton)

    var kcalFieldIsVisible: Bool {
        wait.forHittable(kcalField)
    }

    var nameFieldIsVisible: Bool {
        wait.forHittable(nameField)
    }

    var addButtonIsEnabled: Bool {
        wait.forEnabled(addButton, timeout: Wait.shortTimeout)
    }

    var addButtonIsDisabled: Bool {
        guard addButton.waitForExistence(timeout: Wait.defaultTimeout) else { return false }
        return !addButton.isEnabled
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
    func tapKeyboardDone() -> Self {
        logger.step("Tap toolbar Done checkmark to dismiss keyboard") { _ in
            if keyboardDoneButton.waitForExistence(timeout: Wait.shortTimeout) {
                _ = keyboardDoneButton.tapWhenHittable(timeout: Wait.shortTimeout)
            }
        }
        return self
    }

    @discardableResult
    func dismissKeyboard() -> Self {
        tapKeyboardDone()
    }

    @discardableResult
    func tapKeyboardPrevious() -> Self {
        logger.step("Tap toolbar Previous to focus previous field") { _ in
            _ = keyboardPreviousButton.tapWhenHittable(timeout: Wait.shortTimeout)
        }
        return self
    }

    @discardableResult
    func tapKeyboardNext() -> Self {
        logger.step("Tap toolbar Next to focus next field") { _ in
            _ = keyboardNextButton.tapWhenHittable(timeout: Wait.shortTimeout)
        }
        return self
    }

    @discardableResult
    func tapAdd() -> CaloriesTabScreen {
        logger.step("Tap header 'Add' → commits and dismisses sheet") { _ in
            _ = addButton.tapWhenHittable()
        }
        return CaloriesTabScreen(app)
    }
}
