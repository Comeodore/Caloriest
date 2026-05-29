import CaloriestShared
import XCTest

final class AboutScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Onboarding.About.sexSegmented
    }

    lazy var header = OnboardingHeader(app)

    private lazy var sexSegmented = element(AccessibilityID.Onboarding.About.sexSegmented)
    private lazy var yearWheelCard = element(AccessibilityID.Onboarding.About.yearWheel)
    private lazy var yearWheelDoneButton = element(AccessibilityID.Onboarding.About.yearWheelDoneButton)
    private lazy var continueButton = element(AccessibilityID.Onboarding.About.continueButton)

    var sexSegmentedIsVisible: Bool {
        wait.forHittable(sexSegmented)
    }

    var yearWheelIsVisible: Bool {
        wait.forHittable(yearWheelCard)
    }

    var continueIsVisible: Bool {
        wait.forHittable(continueButton)
    }

    func sexButton(for sex: Sex) -> XCUIElement {
        element(AccessibilityID.Onboarding.About.sexButtonID(for: sex))
    }

    @discardableResult
    func selectSex(_ sex: Sex) -> Self {
        logger.step("Select sex \(sex.rawValue)") { _ in
            _ = sexButton(for: sex).tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func openYearWheel() -> Self {
        logger.step("Tap year wheel card to open") { _ in
            _ = yearWheelCard.tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func tapYearWheelDone() -> Self {
        logger.step("Tap Done on year wheel") { _ in
            _ = yearWheelDoneButton.tapWhenHittable(timeout: Wait.longTimeout)
        }
        return self
    }

    @discardableResult
    func tapContinue() -> BodyScreen {
        logger.step("Tap About continue → Body") { _ in
            _ = continueButton.tapWhenHittable()
        }
        return BodyScreen(app)
    }
}
