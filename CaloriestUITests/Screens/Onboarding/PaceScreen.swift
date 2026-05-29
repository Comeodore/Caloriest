import CaloriestShared
import XCTest

final class PaceScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Onboarding.Pace.targetWeightField
    }

    lazy var header = OnboardingHeader(app)

    private lazy var targetWeightField = element(AccessibilityID.Onboarding.Pace.targetWeightField)
    private lazy var continueButton = element(AccessibilityID.Onboarding.Pace.continueButton)

    var targetWeightFieldIsVisible: Bool {
        wait.forHittable(targetWeightField)
    }

    var continueIsVisible: Bool {
        wait.forHittable(continueButton)
    }

    @discardableResult
    func enterTargetWeight(_ kg: Double) -> Self {
        logger.step("Enter target weight \(kg) kg") { _ in
            let field = app.textFields.allElementsBoundByIndex.first { $0.isHittable }
            let target = field ?? targetWeightField
            target.tapWhenHittable()
            target.clearAndType(String(format: "%.1f", kg))
            app.dismissKeyboard()
        }
        return self
    }

    @discardableResult
    func tapContinue() -> RevealScreen {
        logger.step("Tap Pace continue → Reveal") { _ in
            _ = continueButton.tapWhenHittable()
        }
        return RevealScreen(app)
    }

    var rootIsAbsent: Bool {
        wait.forHidden(rootElement, timeout: Wait.shortTimeout)
    }
}
