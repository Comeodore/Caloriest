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
    private lazy var weightField = element(AccessibilityID.AddFoodSheet.QuickAdd.weightField)
    private lazy var weightHint = element(AccessibilityID.AddFoodSheet.QuickAdd.weightHint)
    private lazy var proteinField = element(AccessibilityID.AddFoodSheet.QuickAdd.proteinField)
    private lazy var fatField = element(AccessibilityID.AddFoodSheet.QuickAdd.fatField)
    private lazy var carbsField = element(AccessibilityID.AddFoodSheet.QuickAdd.carbsField)
    private lazy var saveButton = element(AccessibilityID.AddFoodSheet.QuickAdd.saveButton)
    private lazy var macrosDisclosure = element(AccessibilityID.AddFoodSheet.QuickAdd.macrosDisclosure)

    var kcalFieldIsVisible: Bool {
        wait.forHittable(kcalField)
    }

    var weightFieldIsVisible: Bool {
        wait.forHittable(weightField)
    }

    var weightFieldDraftValue: String {
        weightField.value as? String ?? ""
    }

    var weightHintIsVisible: Bool {
        wait.forExists(weightHint)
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

    var proteinFieldIsVisible: Bool {
        wait.forHittable(proteinField, timeout: Wait.defaultTimeout)
    }

    var proteinFieldIsAbsent: Bool {
        !proteinField.waitForExistence(timeout: Wait.shortTimeout)
    }

    var kcalValue: String {
        kcalField.value as? String ?? ""
    }

    var proteinValue: String {
        proteinField.value as? String ?? ""
    }

    var nameValue: String {
        nameField.value as? String ?? ""
    }

    @discardableResult
    func expandMacros() -> Self {
        logger.step("Expand the collapsible Macros section") { _ in
            _ = macrosDisclosure.tapWhenHittable()
        }
        return self
    }

    var keyboardIsVisible: Bool {
        app.keyboards.element.waitForExistence(timeout: Wait.defaultTimeout)
    }

    var keyboardIsHidden: Bool {
        wait.forHidden(app.keyboards.element, timeout: Wait.defaultTimeout)
    }

    @discardableResult
    func setWeight(_ value: Int) -> Self {
        logger.step("Set Quick Add weight to \(value) g") { _ in
            _ = self.weightField.tapWhenHittable()
            self.weightField.typeText("\(value)")
        }
        return self
    }

    @discardableResult
    func typeWeight(_ digits: String) -> Self {
        logger.step("Type '\(digits)' into weight field replacing existing content") { _ in
            _ = self.weightField.tapWhenHittable()
            self.weightField.clearTextByTriplePress()
            self.weightField.typeText(digits)
        }
        return self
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
    func typeProteinDecimal(_ value: String) -> Self {
        logger.step("Type Quick Add protein decimal '\(value)'") { _ in
            _ = proteinField.tapWhenHittable()
            proteinField.typeText(value)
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
    func tapSave() -> CaloriesTabScreen {
        logger.step("Tap Quick Add header Save → commits and dismisses sheet") { _ in
            _ = saveButton.tapWhenHittable()
        }
        return CaloriesTabScreen()
    }
}
