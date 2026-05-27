import CaloriestShared
import XCTest

final class WelcomeScreen: BaseScreen {

    override var screenIdentifier: String { AccessibilityID.Welcome.view }

    private lazy var continueButton = button(AccessibilityID.Welcome.continueButton)

    @discardableResult
    func tapContinue() -> Self {
        logger.step("Tap Welcome 'Continue with Google'") { _ in
            _ = continueButton.tapWhenHittable()
        }
        return self
    }

    var continueButtonIsHittable: Bool {
        wait.forHittable(continueButton)
    }
}
