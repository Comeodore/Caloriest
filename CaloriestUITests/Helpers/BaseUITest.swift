import CaloriestShared
import XCTest

class BaseUITest: XCTestCase {

    var app: XCUIApplication!
    var logger: TestLogger { TestLogger.shared }
    lazy var wait = Wait(app)

    var launchArguments: [UITestLaunchArgument] {
        [.uiTesting, .resetState, .disableAnimations, .bypassFirebase]
    }

    var launchEnvironment: [UITestLaunchEnvironment: String] {
        [:]
    }

    var locale: String { "en_US" }
    var continueAfterFailureDefault: Bool { false }
    var captureFailureScreenshot: Bool { true }
    var captureFailureHierarchy: Bool { true }
    var terminateOnTearDown: Bool { true }

    override func setUp() {
        super.setUp()
        continueAfterFailure = continueAfterFailureDefault
        app = XCUIApplication()
        configureLaunch()
        launchApp()
    }

    override func tearDown() {
        if let app, testRun?.failureCount ?? 0 > 0 {
            captureFailureArtifacts(on: app)
        }
        if terminateOnTearDown {
            app?.terminate()
        }
        app = nil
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
            extraArguments.forEach { app.launchArguments.append($0.rawValue) }
            app.launch()
        }
    }

    private func configureLaunch() {
        var args: [String] = launchArguments.map(\.rawValue)
        args.append(contentsOf: ["-AppleLanguages", "(\(locale.prefix(2)))", "-AppleLocale", locale])
        app.launchArguments.append(contentsOf: args)

        launchEnvironment.forEach { key, value in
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
