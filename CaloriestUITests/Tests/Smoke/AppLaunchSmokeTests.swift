import CaloriestShared
import XCTest

final class AppLaunchSmokeTests: BaseUITest {

    override var launchArguments: [UITestLaunchArgument] {
        [.uiTesting, .resetState, .disableAnimations, .bypassFirebase, .mockSignedOut]
    }

    func test_welcome_isDisplayed_onCleanLaunch() {
        let welcome = WelcomeScreen(app)
        assertHittable(welcome.rootElement)
        softAssertTrue(welcome.continueButtonIsHittable, message: "Continue button should be hittable on a clean launch")
    }
}

final class CaloriesTabSmokeTests: BaseUITest {

    override var launchArguments: [UITestLaunchArgument] {
        [.uiTesting, .resetState, .disableAnimations, .bypassFirebase, .mockSignedIn, .skipOnboarding]
    }

    override var launchEnvironment: [UITestLaunchEnvironment: String] {
        [
            .mockUid: "uitest-uid-1",
            .mockUsername: "uitest_user",
            .mockDisplayName: "UITest User",
            .mockProfileCompleteRaw: "true"
        ]
    }

    func test_caloriesTab_isDisplayed_whenMockSignedIn() {
        let calories = CaloriesTabScreen(app)
        assertHittable(calories.rootElement)
        softAssertTrue(calories.heroIsDisplayed, message: "Hero card should be visible on Calories tab")
    }
}
