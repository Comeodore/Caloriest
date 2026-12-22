@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class SlowNetworkReadTests: OfflineFirestoreTestCase {

    private let day = CalendarDay(year: 2026, month: 5, day: 27)
    private var server: SilentServer?

    override func makeFirestore() async throws -> Firestore {
        let server = try SilentServer()
        self.server = server
        return try await Self.makeOfflineFirestore(host: server.start())
    }

    override func tearDown() async throws {
        try await super.tearDown()
        server?.stop()
        server = nil
    }

    func test_emptyDay_isShown_whenTheServerDoesNotAnswer() async {
        let repository = DiaryRepository(db: db)
        await assertFinishesOffline("empty day") {
            for await snapshot in repository.observeEntries(uid: self.uid, day: self.day) {
                XCTAssertTrue(snapshot.entries.isEmpty)
                return
            }
        }
    }

    func test_launch_isReady_whenTheServerDoesNotAnswer() async {
        let db = db
        await assertFinishesOffline("launch") {
            await LaunchPrefetcher(db: db).prefetch(uid: self.uid, day: self.day)
        }
    }
}
