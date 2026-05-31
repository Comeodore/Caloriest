import XCTest

extension XCUIElement {

    var existsAndHittable: Bool {
        exists && isHittable
    }

    var existsAndEnabled: Bool {
        exists && isEnabled
    }

    var existsAndDisabled: Bool {
        exists && !isEnabled
    }

    var labelOrEmpty: String {
        guard exists else { return "" }
        return label
    }

    var stringValue: String {
        guard exists, let value = value as? String else { return "" }
        return value
    }

    var intValueOrNil: Int? {
        Int(stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    var doubleValueOrNil: Double? {
        Double(stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    var hasKeyboardFocus: Bool {
        (value(forKey: "hasKeyboardFocus") as? Bool) ?? false
    }

    var safeIsHittable: Bool {
        guard exists else { return false }
        let f = frame
        guard f.width > 0, f.height > 0,
              f.origin.x.isFinite, f.origin.y.isFinite else
        {
            return false
        }
        return isHittable
    }

    @discardableResult
    func tapWhenHittable(timeout: TimeInterval = Wait.defaultTimeout) -> Bool {
        guard waitForExistence(timeout: timeout) else { return false }
        let predicate = NSPredicate(format: "isHittable == true")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: self)
        guard XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed else {
            return false
        }
        tap()
        return true
    }

    func tapAndType(_ text: String) {
        tap()
        if !hasKeyboardFocus {
            tap()
        }
        typeText(text)
    }

    func clearAndType(_ text: String) {
        clearText()
        typeText(text)
    }

    func clearText() {
        if !hasKeyboardFocus {
            tap()
        }
        guard let current = value as? String, !current.isEmpty else { return }
        let deleteString = String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count)
        typeText(deleteString)
    }

    func clearTextByTriplePress() {
        tap(withNumberOfTaps: 3, numberOfTouches: 1)
        typeText(XCUIKeyboardKey.delete.rawValue)
    }

    func descendantStaticText(_ id: String) -> XCUIElement {
        staticTexts[id]
    }

    func descendantButton(_ id: String) -> XCUIElement {
        buttons[id]
    }

    func isAbove(_ other: XCUIElement) -> Bool {
        frame.origin.y < other.frame.origin.y
    }
}
