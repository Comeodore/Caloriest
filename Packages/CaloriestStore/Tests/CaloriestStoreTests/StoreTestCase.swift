@testable import CaloriestStore
import GRDB
import os
import XCTest

final class Counter: Sendable {

    private let count = OSAllocatedUnfairLock(initialState: 0)

    var value: Int {
        count.withLock { $0 }
    }

    func increment() {
        count.withLock { $0 += 1 }
    }
}

final class TestClock: Sendable {

    private let milliseconds = OSAllocatedUnfairLock(initialState: Int64(1_790_000_000_000))

    func next() -> Date {
        Date(timeIntervalSince1970: Double(milliseconds.withLock { $0 += 1000
            return $0
        }) / 1000)
    }
}

class StoreTestCase: XCTestCase {

    let today = CalendarDay(year: 2026, month: 12, day: 23)
    let clock = TestClock()
    private(set) var directory = Scratch.newFolder()
    private(set) var account: TestAccount!
    private(set) var store: Store!
    private(set) var server: (any TestServer)!
    private(set) var network: FaultyTransport!
    private(set) var client: SyncClient!

    func makeServer() throws -> any TestServer {
        FakeTransport()
    }

    override func setUp() async throws {
        try await startOver(server: makeServer())
    }

    override func tearDown() async throws {
        client = nil
        store = nil
        try removeFiles()
    }

    private func removeFiles() throws {
        try Scratch.remove(directory)
        try Scratch.remove(oldFile)
    }

    private var oldFile: URL {
        directory.appendingPathExtension("old")
    }

    func startOver(server: any TestServer) async throws {
        try removeFiles()
        directory = Scratch.newFolder()
        self.server = server
        network = FaultyTransport(server)
        account = try await server.reset()
        try open()
        _ = try await store.use(account.session, appleSub: "test")
    }

    func open() throws {
        store = try Store(directory: directory, now: { [clock] in clock.next() })
        client = SyncClient(store: store, transport: network, token: account.token)
    }

    func close() throws {
        client = nil
        try store.close()
        store = nil
    }

    func killAndReopen() throws {
        try close()
        try open()
    }

    func writeFile(
        ofContract contract: Int,
        queue: [PendingChange],
        knownRevision: Int,
        rows: (Database) throws -> Void
    ) throws {
        try close()
        try Scratch.remove(directory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = try DatabasePool(path: Store.file(in: directory).path)
        try Migrations.all.migrate(file, upTo: contract == Contract.first ? "0001_store" : "contract_\(contract)")
        try file.write { db in
            try rows(db)
            try SyncState.start(userId: account.userId, appleSub: "test", in: db)
            try db.execute(sql: "UPDATE syncState SET epoch = ?, knownRevision = ?, isOutdated = 0", arguments: [account.epoch, knownRevision])
            for pending in queue {
                try pending.append(in: db)
            }
        }
        try file.close()
    }

    func copyOfTheFile() throws -> URL {
        let copy = oldFile
        try Scratch.remove(copy)
        try close()
        try FileManager.default.copyItem(at: directory, to: copy)
        try open()
        return copy
    }

    func putBack(_ copy: URL) throws {
        try close()
        try Scratch.remove(directory)
        try FileManager.default.moveItem(at: copy, to: directory)
        try open()
    }

    func makeBackup() async throws -> @Sendable () async throws -> Void {
        func restoring<Server: TestServer>(_ server: Server) async throws -> @Sendable () async throws -> Void {
            let backup = try await server.backup(token: account.token)
            return { try await server.restore(backup) }
        }
        let current: any TestServer = server
        return try await restoring(current)
    }

    func signIn() async throws {
        let report = try await client.refresh()
        XCTAssertEqual(report.stop, .finished)
    }

    func signIn(with data: Dataset) async throws {
        var content = Change()
        content.inserts = try data.wire()
        let isWritten = try await server.write(content)
        XCTAssertTrue(isWritten)
        try await signIn()
    }

    func writeOnTheServer(
        inserts: [SyncedTable: [WireObject]] = [:],
        updates: [SyncedTable: [WireObject]] = [:],
        deletes: [SyncedTable: [String]] = [:]
    ) async throws {
        var change = Change()
        change.inserts = inserts
        change.updates = updates
        change.deletes = deletes
        let isWritten = try await server.write(change)
        XCTAssertTrue(isWritten)
    }

    func setWeightOnTheServer(_ kg: Double) async throws {
        try await writeOnTheServer(inserts: [.weights: [["day": .text(today.iso), "kg": .number(kg)]]])
    }

    func local() async throws -> Dataset {
        try await store.database.read { try Dataset(from: $0) }.sortedByKey()
    }

    func storedTarget(on day: CalendarDay) async throws -> DayTarget? {
        let targets = try await local().dailyTargets
        return (targets.last { $0.firstDay <= day } ?? targets.first)?.target
    }

    func queue() async throws -> [PendingChange] {
        try await store.database.read(PendingChange.all)
    }

    func state() async throws -> SyncState? {
        try await store.database.read(SyncState.current)
    }

    func unsent() async throws -> Int {
        try await store.read(.unsentChanges())
    }

    @discardableResult
    func assertPhoneEqualsServer(_ note: String = "", file: StaticString = #filePath, line: UInt = #line) async throws -> RawCopy {
        let phone = try await local().wire().sortedByKey()
        let remote = try await server.copy(token: account.token)
        XCTAssertEqual(phone, remote.data, note, file: file, line: line)
        let state = try await state()
        XCTAssertEqual(state?.knownRevision, remote.revision, note, file: file, line: line)
        XCTAssertEqual(state?.epoch, remote.epoch, note, file: file, line: line)
        return remote
    }

    func syncAndCompare(file: StaticString = #filePath, line: UInt = #line) async throws {
        let before = try await local()
        let report = try await client.refresh()
        XCTAssertEqual(report.stop, .finished, file: file, line: line)
        XCTAssertEqual(report.undone, [], file: file, line: line)
        let after = try await local()
        XCTAssertEqual(before, after, file: file, line: line)
        try await assertPhoneEqualsServer(file: file, line: line)
    }

    func addProduct(_ name: String, kcal: Double = 100, barcode: String? = nil, slug: String? = nil) async throws -> UUID {
        try await store.saveProduct(product(name, kcal: kcal, barcode: barcode, slug: slug))
    }

    func product(_ name: String, kcal: Double = 100, barcode: String? = nil, slug: String? = nil) -> NewProduct {
        NewProduct(name: name, catalogSlug: slug, barcode: barcode, per100: nutrition(kcal))
    }

    func nutrition(_ kcal: Double) -> Nutrition {
        Nutrition(kcal: kcal, macros: Macros(protein: kcal / 10, fat: kcal / 20, carbs: kcal / 40))
    }

    @discardableResult
    func log(_ id: UUID, grams: Double = 100, kcal: Double = 100, to meal: Meal = .lunch, on day: CalendarDay? = nil) async throws -> UUID {
        try await store.commitCart(
            [CartLine(item: .product(id), grams: grams, nutrition: nutrition(kcal))],
            to: meal,
            on: day ?? today
        )[0]
    }

    func settle() async throws {
        try await Task.sleep(for: .milliseconds(60))
    }
}

@MainActor
final class Watch<Value: Equatable & Sendable> {

    private(set) var values: [Value] = []
    private let fetches = Counter()
    private var cancellable: AnyDatabaseCancellable?

    init(_ query: ScreenQuery<Value>, in store: Store) {
        let fetches = fetches
        let counted = ScreenQuery { db in
            fetches.increment()
            return try query.fetch(db)
        }
        cancellable = store.observe(counted) { error in
            XCTFail("\(error)")
        } onChange: { [weak self] value in
            self?.values.append(value)
        }
    }

    var fetchCount: Int {
        fetches.value
    }
}
