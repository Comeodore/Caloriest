@testable import CaloriestStore
import XCTest

final class QueryTests: StoreTestCase {

    func testLaunchGateTellsNotDownloadedFromNoProfile() async throws {
        let before = try await store.read(.launchGate())
        network.goOffline(true)
        _ = try await client.refresh()
        let offline = try await store.read(.launchGate())
        network.goOffline(false)
        try await signIn()
        let empty = try await store.read(.launchGate())
        let target = DayTarget(kcal: 2000, macros: .zero)
        try await store.finishOnboarding(SyntheticData.profile, weightKg: 80, target: target, today: today)
        let done = try await store.read(.launchGate())
        XCTAssertEqual([before, offline, empty, done], [.notDownloadedYet, .notDownloadedYet, .needsOnboarding, .diary])
    }

    func testServerTimesWithMicrosecondsAreReadAsMilliseconds() {
        for text in ["2026-12-23T10:00:00.123456+00:00", "2026-12-23T10:00:00.123Z", "2026-12-23T12:00:00.1234+02:00"] {
            XCTAssertEqual(Instant(wire: text)?.wire, "2026-12-23T10:00:00.123Z", text)
        }
        XCTAssertEqual(Instant(wire: "2026-12-23T10:00:00Z")?.wire, "2026-12-23T10:00:00.000Z")
    }
}
