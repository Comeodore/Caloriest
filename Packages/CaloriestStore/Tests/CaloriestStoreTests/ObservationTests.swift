@testable import CaloriestStore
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

    func testRenamingAProductUpdatesTheRowsThatShowIt() async throws {
        let watch = dayWatch()
        let line = try XCTUnwrap(watch.values[0].first { $0.entry.foodId != nil })
        try await store.editEntry(
            line.id, meal: line.entry.meal, grams: line.entry.grams, nutrition: line.entry.nutrition,
            newName: ItemName(name: "Renamed", brand: nil)
        )
        try await settle()
        XCTAssertEqual(watch.values.count, 2)
        XCTAssertEqual(watch.values.last?.first { $0.id == line.id }?.name, "Renamed")
    }
}
