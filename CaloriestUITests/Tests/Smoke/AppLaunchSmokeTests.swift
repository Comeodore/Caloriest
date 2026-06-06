import CaloriestShared
import XCTest

final class AppLaunchSmokeTests: BaseUITest {

    override var launchArguments: [UITestLaunchArgument] {
        [.uiTesting, .resetState, .bypassFirebase, .mockSignedOut]
    }

    func test_welcome_isDisplayed_onCleanLaunch() {
        let welcome = WelcomeScreen()
        assertHittable(welcome.rootElement)
        softAssertTrue(welcome.continueButtonIsHittable, message: "Continue button should be hittable on a clean launch")
    }
}

final class CaloriesTabSmokeTests: MockSignedInUITest {

    func test_caloriesTab_isDisplayed_whenMockSignedIn() {
        let calories = CaloriesTabScreen()
        assertHittable(calories.rootElement)
        softAssertTrue(calories.heroIsDisplayed, message: "Hero card should be visible on Calories tab")
    }
}
