import CaloriestShared
import XCTest

final class ProfileScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Profile.view
    }

    private lazy var identityCard = element(AccessibilityID.Profile.identityCard)
    private lazy var appearanceSegmented = element(AccessibilityID.Profile.appearanceSegmented)
    private lazy var appearanceLightButton = button(AccessibilityID.Profile.appearanceLight)
    private lazy var appearanceDarkButton = button(AccessibilityID.Profile.appearanceDark)
    private lazy var signOutButton = button(AccessibilityID.Profile.signOutButton)
    private lazy var profileTab = app.tabBars.buttons[MainTab.profile.label]
    private lazy var caloriestTab = app.tabBars.buttons[MainTab.calories.label]

    var identityCardIsDisplayed: Bool {
        wait.forHittable(identityCard)
    }

    var appearanceLightIsHittable: Bool {
        wait.forHittable(appearanceLightButton)
    }

    var appearanceDarkIsHittable: Bool {
        wait.forHittable(appearanceDarkButton)
    }

    var signOutButtonIsHittable: Bool {
        wait.forHittable(signOutButton)
    }

    func displayNameVisible(containing substring: String) -> Bool {
        let nameElement = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS[c] %@", substring)
        ).firstMatch
        return wait.forHittable(nameElement, timeout: Wait.defaultTimeout)
    }

    @discardableResult
    func tapProfileTab() -> Self {
        logger.step("Tap Profile tab") { _ in
            _ = self.profileTab.tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func tapCaloriesTab() -> CaloriesTabScreen {
        logger.step("Tap Calories tab") { _ in
            _ = self.caloriestTab.tapWhenHittable()
        }
        return CaloriesTabScreen(app)
    }

    @discardableResult
    func tapSignOut() -> Self {
        logger.step("Tap Sign out button") { _ in
            _ = self.signOutButton.tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func confirmSignOut() -> WelcomeScreen {
        logger.step("Confirm sign out in alert") { _ in
            let signOutAlert = self.app.alerts.firstMatch
            _ = signOutAlert.waitForExistence(timeout: Wait.defaultTimeout)
            signOutAlert.buttons["Sign out"].tap()
        }
        return WelcomeScreen(app)
    }

    @discardableResult
    func cancelSignOut() -> Self {
        logger.step("Cancel sign out in alert") { _ in
            let signOutAlert = self.app.alerts.firstMatch
            _ = signOutAlert.waitForExistence(timeout: Wait.defaultTimeout)
            signOutAlert.buttons["Cancel"].tap()
        }
        return self
    }

    var signOutAlertIsPresented: Bool {
        app.alerts.firstMatch.waitForExistence(timeout: Wait.defaultTimeout)
    }

    var signOutAlertIsAbsent: Bool {
        wait.forHidden(app.alerts.firstMatch, timeout: Wait.defaultTimeout)
    }
}
