import XCTest

extension XCUIApplication {

    func dismissKeyboard() {
        if keyboards.buttons["Return"].exists {
            keyboards.buttons["Return"].tap()
            return
        }
        if keyboards.buttons["Done"].exists {
            keyboards.buttons["Done"].tap()
            return
        }
        if keyboards.firstMatch.exists {
            keyboards.firstMatch.tap()
        }
    }

    @discardableResult
    func tapReturnIfExists() -> Bool {
        let button = keyboards.firstMatch.buttons["Return"]
        guard button.exists else { return false }
        button.tap()
        return true
    }

    func swipeUpUntil(
        _ element: XCUIElement,
        maxSwipes: Int = 10,
        timeout: TimeInterval = 1
    ) -> Bool {
        for _ in 0..<maxSwipes {
            if element.waitForExistence(timeout: timeout), element.isHittable {
                return true
            }
            swipeUp()
        }
        return element.exists && element.isHittable
    }

    func swipeDownUntil(
        _ element: XCUIElement,
        maxSwipes: Int = 10,
        timeout: TimeInterval = 1
    ) -> Bool {
        for _ in 0..<maxSwipes {
            if element.waitForExistence(timeout: timeout), element.isHittable {
                return true
            }
            swipeDown()
        }
        return element.exists && element.isHittable
    }
}
