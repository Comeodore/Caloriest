@testable import CaloriestStore
import GRDB
import XCTest

actor Latch {

    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        if isOpen { return }
        await withCheckedContinuation { waiters.append($0) }
    }

    func open() {
        isOpen = true
        let waiting = waiters
        waiters = []
        for waiter in waiting {
            waiter.resume()
        }
    }
}

final class ForgetDuringDownloadTests: StoreTestCase {

    private enum LateAnswer {
        case copy
        case sessionEnded
        case accountDeleted
    }

    private struct Phone: Equatable {
        let rows: Dataset
        let queue: [PendingChange]
        let state: SyncState?
    }

    private static let bookkeeping = "grdb_migrations"

    private let data = SyntheticData(products: 8, recipes: 1, days: 12).dataset

    private func rowCounts() async throws -> [String: Int] {
        try await store.database.read { db in
            let tables = try String.fetchAll(
                db,
                sql: "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' AND name <> ?",
                arguments: [Self.bookkeeping]
            )
            var counts: [String: Int] = [:]
            for table in tables {
                counts[table] = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM \"\(table)\"") ?? 0
            }
            return counts
        }
    }

    private func phone() async throws -> Phone {
        try await Phone(rows: local(), queue: queue(), state: state())
    }

    private func prepareThePhone() async throws {
        try await signIn(with: data)
        let before = try await rowCounts()
        XCTAssertGreaterThanOrEqual(before.count, 9, "The fixture of this test: the store has its nine tables.")
        XCTAssertEqual(before.filter { $0.key != "pendingChanges" && $0.value == 0 }, [:],
                       "The fixture of this test: a downloaded copy with rows in every table.")
    }

    private func forget(
        erasingCopy: Bool,
        whileADownloadIsAnsweredWith late: LateAnswer
    ) async throws -> (forgotten: Phone, report: SyncReport) {
        let arrived = Latch()
        let released = Latch()
        let server = try XCTUnwrap(server)
        let client = try XCTUnwrap(client)
        let store = try XCTUnwrap(store)
        let token = account.token
        try await setWeightOnTheServer(70)
        network.beforeNextAnswer {
            await arrived.open()
            await released.wait()
        }
        let sent = network.requests.count
        let run = Task { try await client.refresh() }
        await arrived.wait()
        guard case .download = network.requests.dropFirst(sent).first else {
            await released.open()
            _ = await run.result
            XCTFail("The fixture of this test: the request that is on its way is a download.")
            throw CancellationError()
        }
        _ = try await store.saveProduct(NewProduct(name: "Saved while the download was on its way", per100: .zero))
        switch late {
        case .copy: break
        case .sessionEnded: try await server.signOut(token: token)
        case .accountDeleted: try await server.deleteAccount(token: token)
        }

        try await client.forget(erasingCopy: erasingCopy)
        let forgotten = try await phone()
        await released.open()
        let report = try await run.value

        XCTAssertEqual(network.requests.count - sent, 1, "The fixture of this test: one request, answered after the forget.")
        return (forgotten, report)
    }

    private func assertTheCopyStaysErased(
        after late: LateAnswer,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        try await prepareThePhone()

        let (forgotten, report) = try await forget(erasingCopy: true, whileADownloadIsAnsweredWith: late)

        XCTAssertEqual(forgotten, Phone(rows: Dataset(), queue: [], state: nil),
                       "The fixture of this test: the copy was erased before the answer came.", file: file, line: line)
        let counts = try await rowCounts()
        XCTAssertEqual(counts.filter { $0.value > 0 }, [:],
                       "An erased copy stays erased: the answer that comes after the sign-out writes nothing, " +
                           "so every table of the store is empty.", file: file, line: line)
        let after = try await phone()
        XCTAssertEqual(after, forgotten, "The late answer leaves no row, no queue and no account.", file: file, line: line)
        assertNoEndedSession(report, file: file, line: line)
    }

    private func assertTheKeptCopyIsNotChanged(
        after late: LateAnswer,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        try await prepareThePhone()
        let before = try await local()

        let (forgotten, report) = try await forget(erasingCopy: false, whileADownloadIsAnsweredWith: late)

        XCTAssertEqual(forgotten.rows.foods.count, before.foods.count + 1,
                       "With erasingCopy false the rows stay, also what was saved meanwhile.", file: file, line: line)
        XCTAssertEqual(forgotten.rows.weights, before.weights, "With erasingCopy false the rows stay.", file: file, line: line)
        XCTAssertEqual(forgotten.rows.diaryEntries, before.diaryEntries, "With erasingCopy false the rows stay.", file: file, line: line)
        XCTAssertEqual(forgotten.queue.count, 1, "What was not sent is kept for the next sign-in.", file: file, line: line)
        XCTAssertNotNil(forgotten.state, "The phone still knows whose copy it holds.", file: file, line: line)
        let after = try await phone()
        XCTAssertEqual(after, forgotten,
                       "The answer that comes after the session was forgotten changes nothing: the same rows, " +
                           "the same queue and the same known revision.", file: file, line: line)
        XCTAssertFalse(after.rows.weights.contains { $0.day == today && $0.kg == 70 },
                       "The weight of the late answer is not written.", file: file, line: line)
        assertNoEndedSession(report, file: file, line: line)
    }

    private func assertNoEndedSession(_ report: SyncReport, file: StaticString, line: UInt) {
        XCTAssertNotEqual(report.stop, .signInNeeded,
                          "The person left by themselves: the run reports no ended session.", file: file, line: line)
        XCTAssertNotEqual(report.stop, .accountDeleted,
                          "The person left by themselves: the run reports no deleted account.", file: file, line: line)
        XCTAssertEqual(report.undone, [], "Nothing was undone for a person who is not signed in.", file: file, line: line)
    }

    func testAnErasedCopyStaysErasedWhenTheDownloadedCopyComesAfterTheSignOut() async throws {
        try await assertTheCopyStaysErased(after: .copy)
    }

    func testAnErasedCopyStaysErasedWhenTheEndedSessionIsAnsweredAfterTheSignOut() async throws {
        try await assertTheCopyStaysErased(after: .sessionEnded)
    }

    func testAnErasedCopyStaysErasedWhenTheDeletedAccountIsAnsweredAfterTheSignOut() async throws {
        try await assertTheCopyStaysErased(after: .accountDeleted)
    }

    func testAKeptCopyIsNotChangedByACopyThatComesAfterTheSessionWasForgotten() async throws {
        try await assertTheKeptCopyIsNotChanged(after: .copy)
    }

    func testAKeptCopyIsNotChangedByAnEndedSessionAnsweredAfterItWasForgotten() async throws {
        try await assertTheKeptCopyIsNotChanged(after: .sessionEnded)
    }

    func testAKeptCopyIsNotErasedByADeletedAccountAnsweredAfterTheSessionWasForgotten() async throws {
        try await assertTheKeptCopyIsNotChanged(after: .accountDeleted)
    }
}
