import CaloriestShared
import XCTest

class BaseScreen {

    let app: XCUIApplication = TestApp.shared
    var logger: TestLogger {
        TestLogger.shared
    }

    lazy var wait = Wait()

    var screenIdentifier: String {
        ""
    }

    init() {}

    var rootElement: XCUIElement {
        guard !screenIdentifier.isEmpty else { return app }
        return app.descendants(matching: .any)
            .matching(identifier: screenIdentifier)
            .firstMatch
    }

    @discardableResult
    func waitUntilDisplayed(timeout: TimeInterval = Wait.defaultTimeout) -> Bool {
        guard !screenIdentifier.isEmpty else { return true }
        return rootElement.waitForExistence(timeout: timeout)
    }

    func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(identifier: id)
            .firstMatch
    }

    func button(_ id: String) -> XCUIElement {
        app.buttons[id]
    }

    func buttons(containing id: String) -> XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "identifier CONTAINS %@", id))
    }

    func staticText(_ id: String) -> XCUIElement {
        app.staticTexts[id]
    }

    func staticText(labelContaining substring: String) -> XCUIElement {
        app.staticTexts.element(matching: Predicate.labelContains(substring).nsPredicate)
    }

    func textField(_ id: String) -> XCUIElement {
        app.textFields[id]
    }

    func secureTextField(_ id: String) -> XCUIElement {
        app.secureTextFields[id]
    }

    func textView(_ id: String) -> XCUIElement {
        app.textViews[id]
    }

    func other(_ id: String) -> XCUIElement {
        app.otherElements[id]
    }

    func others(containing id: String) -> XCUIElementQuery {
        app.otherElements.matching(NSPredicate(format: "identifier CONTAINS %@", id))
    }

    func image(_ id: String) -> XCUIElement {
        app.images[id]
    }

    func cell(_ id: String) -> XCUIElement {
        app.cells[id]
    }

    func cells(containing id: String) -> XCUIElementQuery {
        app.cells.matching(NSPredicate(format: "identifier CONTAINS %@", id))
    }

    func scrollView(_ id: String) -> XCUIElement {
        app.scrollViews[id]
    }

    func slider(_ id: String) -> XCUIElement {
        app.sliders[id]
    }

    func switcher(_ id: String) -> XCUIElement {
        app.switches[id]
    }

    func segmentedControl(_ id: String) -> XCUIElement {
        app.segmentedControls[id]
    }

    func pickerWheel(_ id: String) -> XCUIElement {
        app.pickers[id].pickerWheels.firstMatch
    }

    var rootIsAbsent: Bool {
        wait.forHidden(rootElement, timeout: Wait.shortTimeout)
    }

    func tabButton(_ tab: MainTab) -> XCUIElement {
        app.tabBars.buttons[tab.label]
    }

    var alert: XCUIElement {
        app.alerts.firstMatch
    }

    var keyboardIsPresented: Bool {
        wait.forExists(app.keyboards.firstMatch)
    }

    var keyboardIsAbsent: Bool {
        wait.forHidden(app.keyboards.firstMatch, timeout: Wait.shortTimeout)
    }

    var keyboardIsNumberPadOnly: Bool {
        guard keyboardIsPresented else { return false }
        guard wait.forExists(app.keyboards.keys["1"], timeout: Wait.shortTimeout) else { return false }
        return !app.keyboards.keys["q"].exists && !app.keyboards.keys["Q"].exists
    }

    var keyboardHasLetterKeys: Bool {
        guard keyboardIsPresented else { return false }
        let lowercase = app.keyboards.keys["q"]
        let uppercase = app.keyboards.keys["Q"]
        return wait.until(timeout: Wait.shortTimeout) {
            lowercase.exists || uppercase.exists
        }
    }

    var navigationBar: XCUIElement {
        app.navigationBars.firstMatch
    }

    var tabBar: XCUIElement {
        app.tabBars.firstMatch
    }
}
