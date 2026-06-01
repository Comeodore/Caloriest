import CaloriestShared
import XCTest

class BaseUITest: XCTestCase {

    var app: XCUIApplication {
        TestApp.shared
    }

    var logger: TestLogger {
        TestLogger.shared
    }

    lazy var wait = Wait()

    var launchArguments: [UITestLaunchArgument] {
        [.uiTesting, .resetState, .disableAnimations, .bypassFirebase]
    }

    var launchEnvironment: [UITestLaunchEnvironment: String] {
        [:]
    }

    var locale: String {
        "en_US"
    }

    var continueAfterFailureDefault: Bool {
        false
    }

    var captureFailureScreenshot: Bool {
        true
    }

    var captureFailureHierarchy: Bool {
        true
    }

    var terminateOnTearDown: Bool {
        true
    }

    override func setUp() {
        super.setUp()
        continueAfterFailure = continueAfterFailureDefault
        configureLaunch()
        launchApp()
    }

    override func tearDown() {
        if testRun?.failureCount ?? 0 > 0 {
            captureFailureArtifacts(on: app)
        }
        if terminateOnTearDown {
            app.terminate()
        }
        super.tearDown()
    }

    func launchApp() {
        logger.step("Launch app") { _ in
            app.launch()
        }
    }

    func relaunchApp(extraArguments: [UITestLaunchArgument] = []) {
        logger.step("Relaunch app") { _ in
            app.terminate()
            var args: [String] = launchArguments.map(\.rawValue)
            args.append(contentsOf: extraArguments.map(\.rawValue))
            args.append(contentsOf: ["-AppleLanguages", "(\(locale.prefix(2)))", "-AppleLocale", locale])
            app.launchArguments = args
            app.launch()
        }
    }

    private func configureLaunch() {
        var args: [String] = launchArguments.map(\.rawValue)
        args.append(contentsOf: ["-AppleLanguages", "(\(locale.prefix(2)))", "-AppleLocale", locale])
        app.launchArguments = args

        app.launchEnvironment = [:]
        for (key, value) in launchEnvironment {
            app.launchEnvironment[key.rawValue] = value
        }
    }

    private func captureFailureArtifacts(on app: XCUIApplication) {
        if captureFailureScreenshot {
            logger.attach(screenshot: app.screenshot(), name: "failure_\(name)")
        }
        if captureFailureHierarchy {
            logger.attach(text: app.debugDescription, name: "hierarchy_\(name)")
        }
    }
}

class MockSignedInUITest: BaseUITest {

    var mockUid: String {
        "uitest-mock-uid"
    }

    var mockUsername: String {
        "uitest_user"
    }

    var mockDisplayName: String {
        "UITest User"
    }

    var extraArguments: [UITestLaunchArgument] {
        []
    }

    var extraEnvironment: [UITestLaunchEnvironment: String] {
        [:]
    }

    override var launchArguments: [UITestLaunchArgument] {
        [.uiTesting, .resetState, .disableAnimations, .bypassFirebase, .mockSignedIn, .skipOnboarding]
            + extraArguments
    }

    override var launchEnvironment: [UITestLaunchEnvironment: String] {
        var env: [UITestLaunchEnvironment: String] = [
            .mockUid: mockUid,
            .mockUsername: mockUsername,
            .mockDisplayName: mockDisplayName,
            .mockProfileCompleteRaw: "true"
        ]
        extraEnvironment.forEach { env[$0] = $1 }
        return env
    }
}

class OnboardingUITest: BaseUITest {

    var mockUid: String {
        "uitest-onboarding-uid"
    }

    var mockDisplayName: String {
        "UITest User"
    }

    var extraArguments: [UITestLaunchArgument] {
        []
    }

    var extraEnvironment: [UITestLaunchEnvironment: String] {
        [:]
    }

    override var launchArguments: [UITestLaunchArgument] {
        [.uiTesting, .resetState, .disableAnimations, .bypassFirebase, .mockSignedIn, .mockUsernameAvailable]
            + extraArguments
    }

    override var launchEnvironment: [UITestLaunchEnvironment: String] {
        var env: [UITestLaunchEnvironment: String] = [
            .mockUid: mockUid,
            .mockDisplayName: mockDisplayName,
            .mockProfileCompleteRaw: "false"
        ]
        extraEnvironment.forEach { env[$0] = $1 }
        return env
    }
}
