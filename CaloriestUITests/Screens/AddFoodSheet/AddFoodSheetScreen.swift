import CaloriestShared
import XCTest

final class AddFoodSheetScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.AddFoodSheet.sheet
    }

    private lazy var dismissButtonElement = element(AccessibilityID.AddFoodSheet.dismissButton)

    var dismissButtonIsHittable: Bool {
        wait.forHittable(dismissButtonElement)
    }

    @discardableResult
    func tapDismiss() -> CaloriesTabScreen {
        logger.step("Tap AddFoodSheet dismiss button → returns to Calories") { _ in
            _ = dismissButtonElement.tapWhenHittable()
        }
        return CaloriesTabScreen(app)
    }

    func searchScreen() -> SearchScreen {
        SearchScreen(app)
    }
}
