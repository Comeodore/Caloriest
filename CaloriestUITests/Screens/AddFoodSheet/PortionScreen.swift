import CaloriestShared
import XCTest

final class PortionScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.AddFoodSheet.Portion.gramsField
    }

    private lazy var gramsField = element(AccessibilityID.AddFoodSheet.Portion.gramsField)
    private lazy var unitLabelElement = element(AccessibilityID.AddFoodSheet.Portion.unitLabel)
    private lazy var stepperMinus = element(AccessibilityID.AddFoodSheet.Portion.stepperMinus)
    private lazy var stepperPlus = element(AccessibilityID.AddFoodSheet.Portion.stepperPlus)
    private lazy var livePreview = element(AccessibilityID.AddFoodSheet.Portion.livePreview)
    private lazy var addButton = element(AccessibilityID.AddFoodSheet.Portion.addButton)

    var gramsFieldIsVisible: Bool {
        wait.forHittable(gramsField)
    }

    var unitLabelIsVisible: Bool {
        wait.forExists(unitLabelElement)
    }

    var unitLabelText: String {
        XCTContext.runActivity(named: "Read portion unit label text") { _ in
            _ = wait.forExists(unitLabelElement)
            return unitLabelElement.label
        }
    }

    var livePreviewIsVisible: Bool {
        wait.forExists(livePreview)
    }

    var addButtonIsHittable: Bool {
        wait.forHittable(addButton)
    }

    var gramsValue: String {
        gramsField.value as? String ?? ""
    }

    @discardableResult
    func tapPlus() -> Self {
        logger.step("Tap portion stepper '+' (increase grams by 10)") { _ in
            _ = self.stepperPlus.tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func tapMinus() -> Self {
        logger.step("Tap portion stepper '-' (decrease grams by 10)") { _ in
            _ = self.stepperMinus.tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func tapAdd() -> CaloriesTabScreen {
        logger.step("Tap 'Add to …' CTA on portion picker → commits and dismisses sheet") { _ in
            _ = self.addButton.tapWhenHittable()
        }
        return CaloriesTabScreen()
    }
}
