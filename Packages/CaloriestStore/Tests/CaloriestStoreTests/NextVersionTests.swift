@testable import CaloriestStore
import GRDB
import XCTest

final class NextVersionTests: StoreTestCase {

    private struct Handover: Codable {
        let account: String
        let waiting: Int
        let sent: UUID
        let loved: UUID
        let unsent: UUID
        let entry: UUID
    }

    private var folder: URL!

    override func setUp() async throws {
        guard let path = ProcessInfo.processInfo.environment["CALORIEST_HANDOVER"] else { throw XCTSkip("run by next_version.py") }
        folder = URL(fileURLWithPath: path)
        guard name.contains("Leave") else { return }
        try await super.setUp()
    }

    override func makeServer() throws -> any TestServer {
        try RealServer.fromEnvironment("CALORIEST_NEWER_SERVER")
    }

    func testLeaveAFileWithAWaitingQueue() async throws {
        try await signIn()
        let sent = try await addProduct("Sent")
        let loved = try await addProduct("Loved")
        try await store.saveRecipe(RecipeDraft(name: "Soup", emoji: "🍲", ingredients: [.init(item: .product(sent), grams: 50)]))
        try await client.sendChanges()
        let favorite = ["inserts": ["favorites": [["id": UUID().wire, "foodId": loved.wire, "note": "tasty"]]]]
        let real = try XCTUnwrap(server as? RealServer)
        let answer = try await real.call("POST", "test/newer-phone", body: JSONEncoder().encode(favorite))
        XCTAssertEqual(answer.status, 200)

        let profile = Profile(
            displayName: "Test", sex: .male, dateOfBirth: CalendarDay(year: 1990, month: 2, day: 28), heightCm: 180,
            activity: .light, goal: .lose, targetWeightKg: 75, pacePercent: 15
        )
        try await store.finishOnboarding(profile, weightKg: 80, target: DayTarget(kcal: 2000, macros: .zero), today: today)
        try await store.renameProduct(sent, name: "Renamed", brand: nil)
        let edit = ProductEdit(name: "Corrected", brand: nil, isLiquid: false, per100: nutrition(200), servingG: nil)
        try await store.correctProduct(sent, to: edit, updatesPastEntries: false)
        let unsent = try await addProduct("Unsent")
        let entry = try await log(unsent)
        try await store.saveRecipe(RecipeDraft(name: "Stew", emoji: "🥘", ingredients: [.init(item: .product(unsent), grams: 50)]))
        let handover = try await Handover(account: account.token, waiting: self.unsent(), sent: sent, loved: loved, unsent: unsent, entry: entry)
        try close()
        try FileManager.default.copyItem(at: directory, to: folder.appendingPathComponent("file"))
        try JSONEncoder().encode(handover).write(to: folder.appendingPathComponent("handover.json"))
    }

    func testOpenTheFileOfTheVersionBefore() async throws {
        let handover = try JSONDecoder().decode(Handover.self, from: Data(contentsOf: folder.appendingPathComponent("handover.json")))
        let directory = Scratch.newFolder()
        defer { XCTAssertNoThrow(try Scratch.remove(directory)) }
        try FileManager.default.copyItem(at: folder.appendingPathComponent("file"), to: directory)
        XCTAssertEqual(Contract.current, 3)

        for start in 1...2 {
            let store = try Store(directory: directory)
            let (state, waiting, fiber, water) = try await store.database.read { db in
                try (
                    SyncState.current(in: db),
                    PendingChange.count(in: db),
                    Row.fetchAll(db, sql: "SELECT fiberPer100 FROM foods WHERE fiberPer100 IS NULL").count,
                    Int.fetchOne(db, sql: "SELECT waterGoalMl FROM profiles")
                )
            }
            XCTAssertEqual(state?.isOutdated, true, "start \(start)")
            XCTAssertEqual(waiting, handover.waiting)
            XCTAssertEqual(fiber, 3)
            XCTAssertEqual(water, 2000)
            try store.close()
        }

        let store = try Store(directory: directory)
        let real = try RealServer.fromEnvironment("CALORIEST_NEWER_SERVER")
        let network = FaultyTransport(real)
        let client = SyncClient(store: store, transport: network, token: handover.account)
        let report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: [], expectsEmoji: true))
        XCTAssertEqual(network.refusals, [])
        guard case .download(_, nil)? = network.requests.first else { return XCTFail("no full download") }
        XCTAssertEqual(network.requests.count, handover.waiting + 1, "one download, and each change once")

        let phone = try await store.database.read { try Dataset(from: $0) }.wire().sortedByKey()
        let copy = try await real.copy(token: handover.account)
        XCTAssertEqual(phone, copy.data)
        let day = try await store.read(.day(today))
        XCTAssertEqual(day.map(\.id), [handover.entry])
        XCTAssertEqual(copy.data[.foods]?.first { $0["id"] == .text(handover.sent.wire) }?["name"], .text("Corrected"))
        XCTAssertEqual(copy.data[.foods]?.first?["fiberPer100"], .null)
        XCTAssertEqual(copy.data[.profiles]?.first?["waterGoalMl"], .number(2000))
        XCTAssertEqual(copy.data[.recipes]?.count, 2)
        XCTAssertNil(copy.data[.recipes]?.first?["emoji"])
        let favorites = try await store.database.read { try UUID.fetchAll($0, sql: "SELECT foodId FROM favorites") }
        XCTAssertEqual(favorites, [handover.loved], "the table that this version brought")
        XCTAssertEqual(copy.data.count, 7)

        let state = try await store.database.read(SyncState.current)
        XCTAssertEqual(state?.isOutdated, false)
        _ = try await client.refresh()
        guard case .download(_, .some)? = network.requests.last else { return XCTFail("everything was downloaded twice") }

        try await store.removeProduct(handover.loved)
        let removed = try await client.sendChanges()
        XCTAssertEqual(removed, SyncReport(stop: .finished, undone: []))
        let product = try await store.read(.product(handover.loved))
        XCTAssertEqual(product?.inLibrary, false, "a favorite still needs it")
    }
}
