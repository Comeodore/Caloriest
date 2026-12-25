@testable import CaloriestStore
import GRDB
import XCTest

final class CrashTests: StoreTestCase {

    private static let linesOfACart = 20

    func testAProcessKilledWhileWritingLeavesRowsAndQueueTogether() async throws {
        var committed = 0
        for round in 0..<8 {
            let folder = directory.appendingPathComponent("crash-\(round)")
            let reported = try await runAndKill([folder.path], after: 250 + round * 37)
            let survived = try Store(directory: folder)
            let (rows, queue) = try await survived.database.read { try (Dataset(from: $0), PendingChange.all(in: $0)) }
            XCTAssertEqual(rows.diaryEntries.count, queue.count * Self.linesOfACart)
            XCTAssertEqual(rows.foods.count, queue.count * Self.linesOfACart)
            XCTAssertTrue((reported...reported + 1).contains(queue.count), "\(reported) reported, \(queue.count) queued")
            let queuedIDs = Set(queue.flatMap { $0.change.inserts[.diaryEntries] ?? [] }.compactMap { $0["id"]?.text })
            XCTAssertEqual(queuedIDs, Set(rows.diaryEntries.map(\.id.wire)))
            try await checkIntegrity(of: survived)
            committed += queue.count
        }
        print("CRASH committed \(committed) carts over 8 kills")
        XCTAssertGreaterThan(committed, 8)
    }

    func testAProcessKilledWhileSyncingWithTheRealServerLosesNothingAndRepeatsNothing() async throws {
        let real = try RealServer.fromEnvironment()
        try await startOver(server: real)
        try await signIn()
        var saved = 0
        var possiblySaved = 0
        var killsWithAQueue = 0
        for round in 0..<30 {
            try close()
            let arguments = try [directory.path, XCTUnwrap(RealServer.url).absoluteString, account.token]
            let reported = try await runAndKill(arguments, after: 90 + (round * 53) % 260)
            saved += reported
            possiblySaved += reported + 1
            try open()
            killsWithAQueue += try await unsent() > 0 ? 1 : 0
        }
        try await checkIntegrity(of: store)
        let waiting = try await unsent()
        let report = try await client.refresh()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: [], expectsEmoji: waiting > 0))
        let copy = try await assertPhoneEqualsServer()
        XCTAssertEqual(copy.data[.diaryEntries]?.count, copy.revision * Self.linesOfACart, "one revision for one cart")
        XCTAssertTrue((saved...possiblySaved).contains(copy.revision), "\(saved) reported, \(copy.revision) on the server")
        XCTAssertGreaterThan(killsWithAQueue, 3)
        print("CRASH sync: \(copy.revision) carts, 30 kills, \(killsWithAQueue) with a queue, \(waiting) sent after the last")
    }

    private func runAndKill(_ arguments: [String], after milliseconds: Int) async throws -> Int {
        let writer = Process()
        let output = Pipe()
        writer.executableURL = Bundle(for: Self.self).bundleURL.deletingLastPathComponent().appendingPathComponent("CrashWriter")
        writer.arguments = arguments
        writer.standardOutput = output
        let ended = expectation(description: "the writer is gone")
        writer.terminationHandler = { _ in ended.fulfill() }
        try writer.run()
        try await Task.sleep(for: .milliseconds(milliseconds))
        XCTAssertTrue(writer.isRunning, "the writer stopped by itself")
        kill(writer.processIdentifier, SIGKILL)
        await fulfillment(of: [ended], timeout: 10)
        return String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self).split(separator: "\n").count
    }

    private func checkIntegrity(of store: Store) async throws {
        let integrity = try await store.database.read { try String.fetchOne($0, sql: "PRAGMA integrity_check") }
        XCTAssertEqual(integrity, "ok")
    }
}
