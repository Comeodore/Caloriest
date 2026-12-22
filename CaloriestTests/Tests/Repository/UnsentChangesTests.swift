import XCTest
@testable import Caloriest

@MainActor
final class UnsentChangesTests: OfflineFirestoreTestCase {

    func test_everythingSent_doesNotHoldUpSigningOut() async {
        let remain = await UnsentChanges.remain(in: db, after: .seconds(30))

        XCTAssertFalse(remain)
    }

    func test_changeMadeOffline_isReported_afterAShortWait() async {
        seedFood(id: "f1")

        let remain = await UnsentChanges.remain(in: db, after: .milliseconds(100))

        XCTAssertTrue(remain)
    }
}
