import XCTest

extension BaseUITest {

    func assertExists(
        _ element: XCUIElement,
        timeout: TimeInterval = Wait.defaultTimeout,
        message: @autoclosure () -> String? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let result = wait.forExists(element, timeout: timeout, file: file, line: line)
        XCTAssertTrue(
            result,
            message() ?? "Expected element to exist in accessibility tree: \(element.description)",
            file: file,
            line: line
        )
    }

    func assertHidden(
        _ element: XCUIElement,
        timeout: TimeInterval = Wait.defaultTimeout,
        message: @autoclosure () -> String? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let result = wait.forHidden(element, timeout: timeout, file: file, line: line)
        XCTAssertTrue(
            result,
            message() ?? "Expected element to be hidden: \(element.description)",
            file: file,
            line: line
        )
    }

    func assertHittable(
        _ element: XCUIElement,
        timeout: TimeInterval = Wait.defaultTimeout,
        message: @autoclosure () -> String? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let result = wait.forHittable(element, timeout: timeout, file: file, line: line)
        XCTAssertTrue(
            result,
            message() ?? "Expected element to be hittable: \(element.description)",
            file: file,
            line: line
        )
    }

    func assertEnabled(
        _ element: XCUIElement,
        timeout: TimeInterval = Wait.defaultTimeout,
        message: @autoclosure () -> String? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let result = wait.forEnabled(element, timeout: timeout, file: file, line: line)
        XCTAssertTrue(
            result,
            message() ?? "Expected element to be enabled: \(element.description)",
            file: file,
            line: line
        )
    }

    func assertLabel(
        _ element: XCUIElement,
        equals expected: String,
        timeout: TimeInterval = Wait.defaultTimeout,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let result = wait.forPredicate(.labelEquals(expected), element: element, timeout: timeout, file: file, line: line)
        XCTAssertTrue(
            result,
            "Expected label '\(expected)', got '\(element.labelOrEmpty)'",
            file: file,
            line: line
        )
    }

    func assertLabel(
        _ element: XCUIElement,
        contains substring: String,
        timeout: TimeInterval = Wait.defaultTimeout,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let result = wait.forPredicate(.labelContains(substring), element: element, timeout: timeout, file: file, line: line)
        XCTAssertTrue(
            result,
            "Expected label to contain '\(substring)', got '\(element.labelOrEmpty)'",
            file: file,
            line: line
        )
    }

    func softAssertExists(
        _ element: XCUIElement,
        timeout: TimeInterval = Wait.defaultTimeout,
        message: @autoclosure () -> String? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let previous = continueAfterFailure
        continueAfterFailure = true
        defer { continueAfterFailure = previous }
        assertExists(element, timeout: timeout, message: message(), file: file, line: line)
    }

    func softAssertHidden(
        _ element: XCUIElement,
        timeout: TimeInterval = Wait.defaultTimeout,
        message: @autoclosure () -> String? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let previous = continueAfterFailure
        continueAfterFailure = true
        defer { continueAfterFailure = previous }
        assertHidden(element, timeout: timeout, message: message(), file: file, line: line)
    }

    func softAssertEquals<T: Equatable>(
        _ actual: T?,
        _ expected: T?,
        message: @autoclosure () -> String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let previous = continueAfterFailure
        continueAfterFailure = true
        defer { continueAfterFailure = previous }
        XCTAssertEqual(actual, expected, message(), file: file, line: line)
    }

    func softAssertTrue(
        _ condition: @autoclosure () -> Bool,
        message: @autoclosure () -> String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let previous = continueAfterFailure
        continueAfterFailure = true
        defer { continueAfterFailure = previous }
        XCTAssertTrue(condition(), message(), file: file, line: line)
    }

    func softAssertFalse(
        _ condition: @autoclosure () -> Bool,
        message: @autoclosure () -> String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let previous = continueAfterFailure
        continueAfterFailure = true
        defer { continueAfterFailure = previous }
        XCTAssertFalse(condition(), message(), file: file, line: line)
    }
}
