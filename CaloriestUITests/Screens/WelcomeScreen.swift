import CaloriestShared
import XCTest

final class WelcomeScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Welcome.view
    }

    private lazy var continueButton = button(AccessibilityID.Welcome.continueButton)

    @discardableResult
    func tapContinue() -> UsernameScreen {
        logger.step("Tap Welcome 'Continue with Google' → Username") { _ in
            _ = continueButton.tapWhenHittable()
        }
        return UsernameScreen(app)
    }

    var continueButtonIsHittable: Bool {
        wait.forHittable(continueButton)
    }
}
