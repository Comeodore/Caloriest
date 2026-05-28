import XCTest

struct Wait {

    static let defaultTimeout: TimeInterval = 5
    static let shortTimeout: TimeInterval = 2
    static let longTimeout: TimeInterval = 15
    static let veryLongTimeout: TimeInterval = 8

    let app: XCUIApplication
    var timeout: TimeInterval = Wait.defaultTimeout

    init(_ app: XCUIApplication, timeout: TimeInterval = Wait.defaultTimeout) {
        self.app = app
        self.timeout = timeout
    }

    @discardableResult
    func forVisible(
        _ element: XCUIElement,
        timeout override: TimeInterval? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> Bool {
        forPredicate(.exists(true), element: element, timeout: override, file: file, line: line)
    }

    @discardableResult
    func forHidden(
        _ element: XCUIElement,
        timeout override: TimeInterval? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> Bool {
        forPredicate(.exists(false), element: element, timeout: override, file: file, line: line)
    }

    @discardableResult
    func forHittable(
        _ element: XCUIElement,
        timeout override: TimeInterval? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> Bool {
        forPredicate(.hittable(true), element: element, timeout: override, file: file, line: line)
    }

    @discardableResult
    func forEnabled(
        _ element: XCUIElement,
        timeout override: TimeInterval? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> Bool {
        forPredicate(.enabled(true), element: element, timeout: override, file: file, line: line)
    }

    @discardableResult
    func forKeyboardFocus(
        _ element: XCUIElement,
        timeout override: TimeInterval? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> Bool {
        forPredicate(.keyboardFocused(true), element: element, timeout: override, file: file, line: line)
    }

    @discardableResult
    func forPredicate(
        _ predicate: Predicate,
        element: XCUIElement,
        timeout override: TimeInterval? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> Bool {
        let effective = override ?? timeout
        let expectation = XCTNSPredicateExpectation(predicate: predicate.nsPredicate, object: element)
        let result = XCTWaiter.wait(for: [expectation], timeout: effective)
        return result == .completed
    }

    @discardableResult
    func until(
        timeout override: TimeInterval? = nil,
        pollInterval: TimeInterval = 0.2,
        condition: @escaping () -> Bool
    ) -> Bool {
        let effective = override ?? timeout
        let deadline = Date().addingTimeInterval(effective)
        while Date() < deadline {
            if condition() { return true }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: pollInterval))
        }
        return condition()
    }

    @discardableResult
    func forActivityIndicatorsToFinish(
        timeout override: TimeInterval? = nil
    ) -> Bool {
        let indicators = app.activityIndicators
        return until(timeout: override) {
            indicators.allElementsBoundByIndex.allSatisfy { !$0.exists }
        }
    }
}
