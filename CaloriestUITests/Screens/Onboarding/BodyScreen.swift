import CaloriestShared
import XCTest

final class BodyScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Onboarding.Body.heightField
    }

    lazy var header = OnboardingHeader(app)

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
            let field = app.textFields.allElementsBoundByIndex.first { $0.isHittable }
            let target = field ?? heightField
            target.tapWhenHittable()
            target.clearAndType(String(cm))
            app.dismissKeyboard()
        }
        return self
    }

    @discardableResult
    func enterWeight(_ kg: Double) -> Self {
        logger.step("Enter weight \(kg) kg") { _ in
            let fields = app.textFields.allElementsBoundByIndex
            let target = fields.count > 1 ? fields[1] : weightField
            target.tapWhenHittable()
            target.clearAndType(String(format: "%.1f", kg))
            app.dismissKeyboard()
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
