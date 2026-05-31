import CaloriestShared
import XCTest

final class BodyScreen: BaseOnboardingScreen {

    override var screenIdentifier: String {
        AccessibilityID.Onboarding.Body.heightField
    }

    private lazy var heightField = element(AccessibilityID.Onboarding.Body.heightField)
    private lazy var weightField = element(AccessibilityID.Onboarding.Body.weightField)
    private lazy var continueButton = element(AccessibilityID.Onboarding.Body.continueButton)

    var heightFieldIsVisible: Bool {
        wait.forHittable(heightField)
    }

    var weightFieldIsVisible: Bool {
        wait.forHittable(weightField)
    }

    var continueIsVisible: Bool {
        wait.forHittable(continueButton)
    }

    @discardableResult
    func enterHeight(_ cm: Int) -> Self {
        logger.step("Enter height \(cm) cm") { _ in
            let field = self.app.textFields.allElementsBoundByIndex.first { $0.isHittable }
            self.enterNumericField(field ?? self.heightField, value: String(cm))
        }
        return self
    }

    @discardableResult
    func enterWeight(_ kg: Double) -> Self {
        logger.step("Enter weight \(kg) kg") { _ in
            let fields = self.app.textFields.allElementsBoundByIndex
            self.enterNumericField(fields.count > 1 ? fields[1] : self.weightField, value: String(format: "%.1f", kg))
        }
        return self
    }

    @discardableResult
    func tapContinue() -> ActivityScreen {
        logger.step("Tap Body continue → Activity") { _ in
            _ = continueButton.tapWhenHittable()
        }
        return ActivityScreen(app)
    }
}
