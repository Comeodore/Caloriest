import XCTest

class UIJourneyTestCase: XCTestCase {

    static let patience: TimeInterval = 20
    private static let lastSeededRecipe = "Деруни"
    private static let accountId = "DE300000-0000-7000-8000-000000000001"

    let app = XCUIApplication()

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    override func tearDown() {
        app.terminate()
        super.tearDown()
    }

    func openFresh(_ scenario: String, api: String? = nil) {
        app.launchArguments = [
            "-demo", scenario,
            "-demoSeeded.\(scenario)", "NO",
            "-onboardingProgress.\(Self.accountId)", "none",
            "-demoAPI", api ?? ProcessInfo.processInfo.environment["DEMO_API"] ?? "http://127.0.0.1:8099"
        ]
        app.launch()
    }

    func openWithData(api: String? = nil) {
        openFresh("full", api: api)
        tap(app.tabBars.buttons["Recipes"])
        see(text(Self.lastSeededRecipe))
        tap(app.tabBars.buttons["Calories"])
        see(button(startingWith: "Lunch, "))
    }

    func text(_ label: String) -> XCUIElement {
        app.staticTexts[label]
    }

    func text(startingWith label: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
    }

    func button(startingWith label: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
    }

    func button(showing label: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", label)).firstMatch
    }

    var focusedField: XCUIElement {
        app.textFields.matching(NSPredicate(format: "hasKeyboardFocus == true")).firstMatch
    }

    func type(_ characters: String, into field: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        see(field, file: file, line: line)
        field.typeText(characters)
    }

    func see(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(
            element.exists || element.waitForExistence(timeout: Self.patience),
            "Not on the screen: \(element)",
            file: file,
            line: line
        )
    }

    func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        see(element, file: file, line: line)
        element.tap()
    }

    func seeGone(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(
            !element.exists || element.waitForNonExistence(timeout: Self.patience),
            "Still on the screen: \(element)",
            file: file,
            line: line
        )
    }

    func waitUntil(_ what: String, file: StaticString = #filePath, line: UInt = #line, _ isTrue: @escaping () -> Bool) {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in isTrue() }, object: nil)
        let result = XCTWaiter().wait(for: [expectation], timeout: Self.patience)
        XCTAssertEqual(result, .completed, "Never happened: \(what)", file: file, line: line)
    }

    func isInLunch(_ label: String) -> Bool {
        let row = text(label)
        let lunch = button(startingWith: "Lunch, ")
        let dinner = button(startingWith: "Dinner, ")
        guard row.exists, lunch.exists, dinner.exists else { return false }
        return row.frame.minY > lunch.frame.maxY && row.frame.maxY < dinner.frame.minY
    }
}
