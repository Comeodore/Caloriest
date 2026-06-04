import CaloriestShared
import XCTest

final class LaunchHoldSmokeTests: BaseUITest {

    override var launchArguments: [UITestLaunchArgument] {
        [.uiTesting, .resetState, .bypassFirebase, .mockSignedOut, .holdLaunch]
    }

    func test_launchOverlay_isDisplayed_whenHeld() {
        let launch = LaunchScreen()
        assertExists(launch.rootElement, message: "Launch overlay should be visible while held")
        softAssertTrue(launch.wordmarkIsDisplayed, message: "Caloriest wordmark should be visible on the launch overlay")
    }
}

final class LaunchDismissSmokeTests: BaseUITest {

    override var launchArguments: [UITestLaunchArgument] {
        [.uiTesting, .resetState, .bypassFirebase, .mockSignedOut]
    }

    func test_launchOverlay_dismissesToWelcome_onCleanLaunch() {
        let welcome = WelcomeScreen()
        assertExists(welcome.rootElement, message: "Launch overlay should dismiss to Welcome on a clean signed-out launch")
        let launch = LaunchScreen()
        softAssertHidden(launch.rootElement, message: "Launch overlay should no longer be present once the destination is ready")
    }
}
