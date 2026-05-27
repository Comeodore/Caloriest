import XCTest

extension BaseTestCase {

    func pollUntil(
        timeout: TimeInterval = 1.0,
        pollInterval: TimeInterval = 0.02,
        file: StaticString = #filePath,
        line: UInt = #line,
        condition: @MainActor () -> Bool
    ) async {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if await MainActor.run(body: condition) { return }
            try? await Task.sleep(for: .seconds(pollInterval))
        }
        XCTFail("pollUntil timed out after \(timeout)s", file: file, line: line)
    }
}
