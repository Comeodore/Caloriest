import CaloriestShared
import XCTest

final class UsernameScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Onboarding.Username.textField
    }

    lazy var header = OnboardingHeader(app)

    private lazy var usernameField = textField(AccessibilityID.Onboarding.Username.textField)
    private lazy var continueButton = element(AccessibilityID.Onboarding.Username.continueButton)

    var usernameFieldIsVisible: Bool {
        wait.forVisible(usernameField)
    }

    var continueIsHittable: Bool {
        wait.forHittable(continueButton)
    }

    func pillElement(for state: UsernamePillState) -> XCUIElement? {
        guard let id = AccessibilityID.Onboarding.Username.pillID(for: state) else { return nil }
        return element(id)
    }

    var pillAvailableIsVisible: Bool {
        guard let el = pillElement(for: .available) else { return false }
        return wait.forVisible(el)
    }

    @discardableResult
    func enterUsername(_ username: String) -> Self {
        logger.step("Enter username '\(username)'") { _ in
            _ = usernameField.tapWhenHittable()
            usernameField.clearAndType(username)
        }
        return self
    }

    @discardableResult
    func waitForPillAvailable() -> Self {
        logger.step("Wait for username pill to show Available") { _ in
            guard let el = pillElement(for: .available) else { return }
            _ = wait.forVisible(el, timeout: Wait.longTimeout)
        }
        return self
    }

    @discardableResult
    func tapContinue() -> AboutScreen {
        logger.step("Tap Username continue → About") { _ in
            _ = continueButton.tapWhenHittable()
        }
        return AboutScreen(app)
    }
}
