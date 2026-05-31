import XCTest

class BaseOnboardingScreen: BaseScreen {

    lazy var header = OnboardingHeader(app)

    func enterNumericField(_ field: XCUIElement, value: String) {
        field.tapWhenHittable()
        field.clearAndType(value)
        app.dismissKeyboard()
    }
}
