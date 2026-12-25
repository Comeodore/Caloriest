import Observation
import os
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

    func momentOfNextChange(of read: () -> some Any) -> OSAllocatedUnfairLock<ContinuousClock.Instant?> {
        let moment = OSAllocatedUnfairLock<ContinuousClock.Instant?>(initialState: nil)
        withObservationTracking {
            _ = read()
        } onChange: {
            moment.withLock { $0 = .now }
        }
        return moment
    }
}
