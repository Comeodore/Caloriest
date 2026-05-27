import CaloriestShared
import XCTest

final class OnboardingHeader: BaseScreen {

    override var screenIdentifier: String {
        ""
    }

    private lazy var backButton = button(AccessibilityID.Onboarding.Header.backButton)
    private lazy var progressStrip = element(AccessibilityID.Onboarding.Header.progressStrip)

    var backButtonIsHittable: Bool {
        wait.forHittable(backButton)
    }

    var progressStripIsVisible: Bool {
        wait.forVisible(progressStrip)
    }

    @discardableResult
    func tapBack() -> Self {
        logger.step("Tap onboarding back chevron") { _ in
            _ = backButton.tapWhenHittable()
        }
        return self
    }
}
