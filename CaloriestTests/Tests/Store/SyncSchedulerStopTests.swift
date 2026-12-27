import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class SyncSchedulerStopTests: JourneyTestCase {

    func test_savedWeight_afterStop_isNotSentAndAsksNothing() async throws {
        let phone = try await signedInPhone()
        await phone.sync.refresh()
        try await WeightRepository(data: phone.data).upsert(uid: uid, day: today, kg: 80)
        let asked = URLProtocolStub.captured().count
        phone.sync.stop()

        let sent = await phone.sync.send()
        let refreshed = await phone.sync.refresh()
        phone.sync.changed(.weight)
        phone.sync.networkChanged(isOnline: false)
        phone.sync.networkChanged(isOnline: true)
        try await Task.sleep(for: .milliseconds(300))

        XCTAssertNil(sent, "After sign-out the sync runs no more.")
        XCTAssertNil(refreshed)
        XCTAssertEqual(URLProtocolStub.captured().count, asked, "After sign-out no request leaves the phone.")
        let waiting = await phone.data.value(.unsentChanges)
        XCTAssertEqual(waiting, 1, "The fixture: there was a change to send.")
    }
}
