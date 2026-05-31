import CaloriestShared
import XCTest

final class RevealScreen: BaseOnboardingScreen {

    override var screenIdentifier: String {
        AccessibilityID.Onboarding.Reveal.kcalHero
    }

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
            _ = self.startButton.tapWhenHittable()
        }
        return CaloriesTabScreen(app)
    }

    @discardableResult
    func tapBackToGoal() -> GoalScreen {
        logger.step("Tap Reveal back chevron → Goal (maintain path)") { _ in
            self.header.tapBack()
        }
        return GoalScreen(app)
    }

    @discardableResult
    func tapBackToPace() -> PaceScreen {
        logger.step("Tap Reveal back chevron → Pace (lose/gain path)") { _ in
            self.header.tapBack()
        }
        return PaceScreen(app)
    }
}
