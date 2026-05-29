import CaloriestShared
import XCTest

final class GoalScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Onboarding.Goal.cardLose
    }

    lazy var header = OnboardingHeader(app)

    private lazy var continueButton = element(AccessibilityID.Onboarding.Goal.continueButton)

    func goalCard(for goal: Goal) -> XCUIElement {
        element(AccessibilityID.Onboarding.Goal.cardID(for: goal))
    }

    var allCardsVisible: Bool {
        Goal.allCases.allSatisfy { wait.forHittable(goalCard(for: $0), timeout: Wait.shortTimeout) }
    }

    @discardableResult
    func selectGoal(_ goal: Goal) -> Self {
        logger.step("Select goal \(goal.rawValue)") { _ in
            _ = goalCard(for: goal).tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func tapContinue() -> PaceScreen {
        logger.step("Tap Goal continue → Pace") { _ in
            _ = continueButton.tapWhenHittable()
        }
        return PaceScreen(app)
    }

    @discardableResult
    func tapContinueToReveal() -> RevealScreen {
        logger.step("Tap Goal continue (maintain) → Reveal") { _ in
            _ = continueButton.tapWhenHittable()
        }
        return RevealScreen(app)
    }
}
