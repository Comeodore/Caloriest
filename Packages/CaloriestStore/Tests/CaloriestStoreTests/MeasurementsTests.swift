@testable import CaloriestStore
import GRDB
import XCTest

final class MeasurementsTests: StoreTestCase {

    private var yesterday: CalendarDay {
        today.adding(days: -1)
    }

    func testARecordTravelsWithTheValuesThatWereTakenAndNullForTheRest() async throws {
        try await signIn()

        try await store.saveMeasurements(Measurements(day: today, values: [.waistCm: 90.24, .bicepsLeftCm: 35.5]))

        let stored = try await store.read(.measurements())
        XCTAssertEqual(stored, [Measurements(day: today, values: [.waistCm: 90.2, .bicepsLeftCm: 35.5])])
        let queue = try await queue()
        var expected = Change()
        expected.inserts = [.measurements: [[
            "day": .text("2026-12-23"), "neckCm": .null, "shouldersCm": .null, "chestCm": .null, "waistCm": .number(90.2),
            "hipsCm": .null, "bicepsLeftCm": .number(35.5), "bicepsRightCm": .null, "forearmLeftCm": .null,
            "forearmRightCm": .null, "wristLeftCm": .null, "wristRightCm": .null, "thighLeftCm": .null,
            "thighRightCm": .null, "calfLeftCm": .null, "calfRightCm": .null
        ]]]
        XCTAssertEqual(queue.map(\.change), [expected])
        try await syncAndCompare()
    }

    func testAFileOfContract3KeepsEverythingAndDownloadsTheMeasurementsOnce() async throws {
        let milk = product("Milk").food(id: UUID(), inLibrary: true, createdAt: Instant(clock.next()))
        let sent = Weight(day: yesterday, kg: 80)
        let waiting = Weight(day: today, kg: 79.5)
        let measured = Measurements(day: yesterday, values: [.waistCm: 91])
        try await writeOnTheServer(inserts: [
            .foods: [milk.wire()], .profiles: [SyntheticData.profile.wire()], .weights: [sent.wire()], .measurements: [measured.wire()]
        ])
        var weighIn = Change()
        weighIn.inserts = try [.weights: [waiting.wire()]]
        let queued = PendingChange(id: UUID(), subject: .weight, change: weighIn, before: [
            RowBefore(table: .weights, key: today.wire, row: nil)
        ])
        try writeFile(ofContract: 3, queue: [queued], knownRevision: 1) { db in
            try milk.insert(in: db)
            try SyntheticData.insertProfileOfContract3(in: db)
            try sent.insert(in: db)
            try waiting.insert(in: db)
        }

        try open()
        let kept = try await local()
        XCTAssertEqual(kept.foods, [milk])
        XCTAssertEqual(kept.profiles, [SyntheticData.profile])
        XCTAssertEqual(kept.weights, [sent, waiting])
        XCTAssertEqual(kept.measurements, [])
        let left = try await queue()
        XCTAssertEqual(left, [queued])

        let report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished))
        guard case .download(_, nil)? = network.requests.first else { return XCTFail("no full download") }
        XCTAssertEqual(network.requests.count, 2, "one download, and the change once")
        let downloaded = try await store.read(.measurements())
        XCTAssertEqual(downloaded, [measured])
        let weights = try await store.read(.weights())
        XCTAssertEqual(weights, [sent, waiting])
        try await assertPhoneEqualsServer()
    }
}
