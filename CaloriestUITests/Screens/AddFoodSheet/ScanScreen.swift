import CaloriestShared
import XCTest

final class ScanScreen: BaseScreen {

    private lazy var unsupportedState = element(AccessibilityID.AddFoodSheet.Scan.unsupportedState)
    private lazy var permissionDeniedState = element(AccessibilityID.AddFoodSheet.Scan.permissionDeniedState)

    var unsupportedStateIsVisible: Bool {
        wait.forExists(unsupportedState)
    }

    var reachable: Bool {
        wait.forExists(unsupportedState) || wait.forExists(permissionDeniedState)
    }
}
