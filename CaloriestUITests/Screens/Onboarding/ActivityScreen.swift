import CaloriestShared
import XCTest

final class ActivityScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Onboarding.Activity.rowSedentary
    }

    lazy var header = OnboardingHeader(app)

    private lazy var continueButton = element(AccessibilityID.Onboarding.Activity.continueButton)

    func activityRow(for level: ActivityLevel) -> XCUIElement {
        element(AccessibilityID.Onboarding.Activity.rowID(for: level))
    }

    var allRowsVisible: Bool {
        ActivityLevel.allCases.allSatisfy { wait.forHittable(activityRow(for: $0), timeout: Wait.shortTimeout) }
    }

    var continueIsHittable: Bool {
        wait.forPredicate(.enabled(true), element: continueButton, timeout: Wait.shortTimeout)
    }

    @discardableResult
    func selectActivity(_ level: ActivityLevel) -> Self {
        logger.step("Select activity \(level.rawValue)") { _ in
            _ = activityRow(for: level).tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func tapContinue() -> GoalScreen {
        logger.step("Tap Activity continue → Goal") { _ in
            _ = continueButton.tapWhenHittable()
        }
        return GoalScreen(app)
    }
}
