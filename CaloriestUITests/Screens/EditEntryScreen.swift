import CaloriestShared
import XCTest

final class EditEntryScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Calories.EditEntry.sheet
    }

    private lazy var nameField = element(AccessibilityID.Calories.EditEntry.nameField)
    private lazy var gramsField = element(AccessibilityID.Calories.EditEntry.gramsField)
    private lazy var saveButton = element(AccessibilityID.Calories.EditEntry.saveButton)
    private lazy var stepperMinus = element(AccessibilityID.Calories.EditEntry.stepperMinus)
    private lazy var stepperPlus = element(AccessibilityID.Calories.EditEntry.stepperPlus)
    private lazy var livePreview = element(AccessibilityID.Calories.EditEntry.livePreview)

    var sheetIsDisplayed: Bool {
        wait.forExists(rootElement, timeout: Wait.defaultTimeout)
    }

    var nameFieldIsHittable: Bool {
        wait.forHittable(nameField)
    }

    var gramsFieldIsHittable: Bool {
        wait.forHittable(gramsField)
    }

    var saveButtonIsHittable: Bool {
        wait.forHittable(saveButton)
    }

    var saveButtonIsEnabled: Bool {
        guard wait.forExists(saveButton) else { return false }
        return saveButton.isEnabled
    }

    var livePreviewIsVisible: Bool {
        wait.forExists(livePreview)
    }

    @discardableResult
    func typeName(_ name: String) -> Self {
        logger.step("Type name '\(name)' in EditEntry name field") { _ in
            _ = self.nameField.tapWhenHittable()
            self.nameField.clearAndType(name)
        }
        return self
    }

    @discardableResult
    func typeGrams(_ grams: String) -> Self {
        logger.step("Type grams '\(grams)' in EditEntry grams field") { _ in
            _ = self.gramsField.tapWhenHittable()
            self.gramsField.clearTextByTriplePress()
            self.gramsField.typeText(grams)
        }
        return self
    }

    @discardableResult
    func tapStepperPlus() -> Self {
        logger.step("Tap stepper + in EditEntry") { _ in
            _ = self.stepperPlus.tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func tapStepperMinus() -> Self {
        logger.step("Tap stepper - in EditEntry") { _ in
            _ = self.stepperMinus.tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func tapSave() -> CaloriesTabScreen {
        logger.step("Tap Save in EditEntry → dismiss sheet, return to Calories tab") { _ in
            _ = self.saveButton.tapWhenHittable()
        }
        return CaloriesTabScreen()
    }

    @discardableResult
    func assertSheetIsDisplayed() -> Self {
        logger.step("Assert EditEntry sheet is displayed") { _ in
            _ = self.wait.forExists(self.rootElement, timeout: Wait.defaultTimeout)
        }
        return self
    }
}
