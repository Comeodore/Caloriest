import CaloriestShared
import XCTest

final class RevealScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Onboarding.Reveal.kcalHero
    }

    lazy var header = OnboardingHeader(app)

    private lazy var kcalHero = element(AccessibilityID.Onboarding.Reveal.kcalHero)
    private lazy var formulaChip = element(AccessibilityID.Onboarding.Reveal.formulaChip)
    private lazy var paceSlider = element(AccessibilityID.Onboarding.Pace.slider)
    private lazy var macroRow = element(AccessibilityID.Onboarding.Reveal.macroRow)
    private lazy var startButton = element(AccessibilityID.Onboarding.Reveal.startButton)

    var kcalHeroIsVisible: Bool {
        wait.forHittable(kcalHero)
    }

    var formulaChipIsVisible: Bool {
        wait.forHittable(formulaChip)
    }

    var paceSliderIsVisible: Bool {
        wait.forHittable(paceSlider)
    }

    var macroRowIsVisible: Bool {
        wait.forHittable(macroRow)
    }

    var startButtonIsHittable: Bool {
        wait.forHittable(startButton)
    }

    @discardableResult
    func tapStartTracking() -> CaloriesTabScreen {
        logger.step("Tap Reveal 'Start tracking' → Calories tab") { _ in
            _ = startButton.tapWhenHittable()
        }
        return CaloriesTabScreen(app)
    }

    @discardableResult
    func tapBackToGoal() -> GoalScreen {
        logger.step("Tap Reveal back chevron → Goal (maintain path)") { _ in
            let backButton = element(AccessibilityID.Onboarding.Header.backButton)
            _ = backButton.tapWhenHittable()
        }
        return GoalScreen(app)
    }

    @discardableResult
    func tapBackToPace() -> PaceScreen {
        logger.step("Tap Reveal back chevron → Pace (lose/gain path)") { _ in
            let backButton = element(AccessibilityID.Onboarding.Header.backButton)
            _ = backButton.tapWhenHittable()
        }
        return PaceScreen(app)
    }

    var rootIsHidden: Bool {
        wait.forHidden(rootElement, timeout: Wait.shortTimeout)
    }
}
