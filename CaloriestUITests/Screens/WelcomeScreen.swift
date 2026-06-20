import CaloriestShared
import XCTest

final class WelcomeScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Welcome.view
    }

    private lazy var continueButton = button(AccessibilityID.Welcome.continueButton)

    @discardableResult
    func tapContinue() -> AboutScreen {
        logger.step("Tap Welcome 'Continue with Google' → About") { _ in
            _ = continueButton.tapWhenHittable()
        }
        return AboutScreen()
    }

    var continueButtonIsHittable: Bool {
        wait.forHittable(continueButton)
    }
}
