@testable import CaloriestStore
import GRDB
import XCTest

@MainActor
final class ObservationTests: StoreTestCase {

    private var data = SyntheticData()

    override func setUp() async throws {
        try await super.setUp()
        try await signIn(with: data.dataset)
    }

    private func dayWatch() -> Watch<[DiaryLine]> {
        Watch(.day(today), in: store)
    }

    func testTheFirstValueIsThereAtOnceAndACartEmitsOnce() async throws {
        let watch = dayWatch()
        XCTAssertEqual(watch.values.count, 1)
        XCTAssertEqual(watch.values[0].count, 10)
        let id = data.dataset.foods[1].id
        try await store.commitCart(
            (0..<5).map { _ in CartLine(item: .product(id), grams: 10, nutrition: nutrition(10)) }, to: .lunch, on: today
        )
        try await settle()
        XCTAssertEqual(watch.values.map(\.count), [10, 15])
        XCTAssertEqual(watch.fetchCount, 2)
    }

    func testSendingAndAcceptingAChangeDoesNotWakeTheDiary() async throws {
        let watch = dayWatch()
        try await log(data.dataset.foods[1].id)
        try await settle()
        let fetches = watch.fetchCount
        try await client.sendChanges()
        _ = try await client.refresh()
        try await settle()
        XCTAssertEqual(watch.values.count, 2)
        XCTAssertEqual(watch.fetchCount, fetches)
    }

    func testAnUnchangedDownloadAppliedAsADifferenceDoesNotEvenFetch() async throws {
        let day = dayWatch()
        let library = Watch(.library(), in: store)
        let recipes = Watch(.recipes(), in: store)
        _ = try await store.replaceQueue(over: ServerCopy(epoch: account.epoch, revision: 9, lineage: [:], data: data.dataset))
        try await settle()
        XCTAssertEqual([day.values.count, library.values.count, recipes.values.count], [1, 1, 1])
        XCTAssertEqual([day.fetchCount, library.fetchCount, recipes.fetchCount], [1, 1, 1])
    }

    func testAnUnchangedDownloadAppliedAsDeleteAndInsertFetchesButDoesNotEmit() async throws {
        let day = dayWatch()
        let raw = Counter()
        let observation = ValueObservation.tracking(ScreenQuery.day(today).fetch)
            .start(in: store.database, scheduling: .immediate, onError: { _ in }, onChange: { _ in raw.increment() })
        let dataset = data.dataset
        try await store.database.write { db in
            for table in ["diaryEntries", "recipeIngredients", "recipes", "foods", "profiles"] {
                try db.execute(sql: "DELETE FROM \(table)")
            }
            for row in dataset.profiles { try row.insert(in: db) }
            for row in dataset.foods { try row.insert(in: db) }
            for row in dataset.recipes { try row.insert(in: db) }
            for row in dataset.diaryEntries { try row.insert(in: db) }
        }
        try await settle()
        XCTAssertEqual(day.values.count, 1)
        XCTAssertEqual(day.fetchCount, 2)
        XCTAssertEqual(raw.value, 2)
        observation.cancel()
    }

    func testADownloadThatChangesAnotherDayIsFetchedButNotEmitted() async throws {
        let watch = dayWatch()
        let other = try XCTUnwrap(data.dataset.diaryEntries.first { $0.meal != .dinner })
        try await writeOnTheServer(updates: [.diaryEntries: [["id": .text(other.id.wire), "meal": .text("dinner")]]])
        try await client.refresh()
        try await settle()
        XCTAssertEqual(watch.values.count, 1)
        XCTAssertEqual(watch.fetchCount, 2)
        try await assertPhoneEqualsServer()
    }

    func testRenamingAProductUpdatesTheRowsThatShowIt() async throws {
        let watch = dayWatch()
        let line = try XCTUnwrap(watch.values[0].first { $0.entry.foodId != nil })
        try await store.renameProduct(XCTUnwrap(line.entry.foodId), name: "Renamed", brand: nil)
        try await settle()
        XCTAssertEqual(watch.values.count, 2)
        XCTAssertEqual(watch.values.last?.first { $0.id == line.id }?.name, "Renamed")
    }

    func testAWriteToAnotherDayWakesTheFetchButNotTheScreen() async throws {
        let watch = dayWatch()
        try await log(data.dataset.foods[1].id, on: today.adding(days: -1))
        try await settle()
        XCTAssertEqual(watch.values.count, 1)
        XCTAssertEqual(watch.fetchCount, 2)
    }

    func testAChangeOfAColumnTheScreenDoesNotReadDoesNotWakeIt() async throws {
        let watch = dayWatch()
        let barcode = Watch(.launchGate(), in: store)
        let id = data.dataset.foods[1].id
        try await store.database.write { db in
            try db.execute(sql: "UPDATE foods SET lastUsedInRecipeAt = 5, packageG = 7 WHERE id = ?", arguments: [id])
        }
        try await store.saveWeight(80, on: today.adding(days: -1))
        try await settle()
        XCTAssertEqual(watch.fetchCount, 1)
        XCTAssertEqual(barcode.fetchCount, 1)
    }

    func testAnUpdateThatWritesTheSameValuesStillFetches() async throws {
        let watch = dayWatch()
        try await store.database.write { try $0.execute(sql: "UPDATE diaryEntries SET grams = grams") }
        try await settle()
        XCTAssertEqual(watch.values.count, 1)
        XCTAssertEqual(watch.fetchCount, 2)
    }

    func testQuickWritesMayBeJoinedButTheLastStateArrives() async throws {
        let watch = dayWatch()
        let id = data.dataset.foods[1].id
        for _ in 0..<20 {
            try await log(id)
        }
        try await settle()
        XCTAssertEqual(watch.values.last?.count, 30)
        XCTAssertLessThanOrEqual(watch.values.count, 21)
    }

    func testAViewModelIsFedWithoutAPropertyWrapper() async throws {
        let model = DiaryDayModel(store: store)
        model.show(today)
        XCTAssertEqual(model.lines.count, 10)
        let changed = expectation(description: "the observed property changed")
        withObservationTracking { _ = model.lines } onChange: { changed.fulfill() }
        try await log(data.dataset.foods[1].id)
        await fulfillment(of: [changed], timeout: 2)
        try await settle()
        XCTAssertEqual(model.lines.count, 11)
        model.show(today.adding(days: -1))
        XCTAssertEqual(model.lines.count, 10)
    }

    func testASnapshotTakenAtOpenKeepsItsOrder() async throws {
        let atOpen = try store.readNow(.library())
        try await log(XCTUnwrap(atOpen.last).id)
        let live = try store.readNow(.library())
        XCTAssertEqual(live.first?.id, atOpen.last?.id)
        XCTAssertNotEqual(live.map(\.id), atOpen.map(\.id))
    }
}
