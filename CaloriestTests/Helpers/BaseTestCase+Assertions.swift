import XCTest

extension BaseTestCase {

    func assertKcalEqual(
        _ actual: Double,
        _ expected: Double,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(actual, expected, accuracy: 0.5, file: file, line: line)
    }

    func assertFractionEqual(
        _ actual: Double,
        _ expected: Double,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(actual, expected, accuracy: 0.0001, file: file, line: line)
    }
}
