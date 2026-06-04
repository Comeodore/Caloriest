import CaloriestShared
import XCTest

final class LaunchScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.Launch.view
    }

    private lazy var wordmark = staticText(AccessibilityID.Launch.wordmark)

    var isDisplayed: Bool {
        wait.forExists(rootElement)
    }

    var wordmarkIsDisplayed: Bool {
        wait.forExists(wordmark)
    }

    var isDismissed: Bool {
        wait.forHidden(rootElement, timeout: Wait.longTimeout)
    }
}
