@testable import CaloriestStore
import GRDB
import XCTest

final class SpeedTests: StoreTestCase {

    func testSpeedOnTheRealSizeAndTenTimes() async throws {
        for factor in [1, 10] {
            try await measure(factor)
        }
    }

    func testSpeedOverHTTP() async throws {
        let real = try RealServer.fromEnvironment()
        let data = SyntheticData(products: 500, recipes: 50, days: 200)
        let clock = ContinuousClock()
        try await startOver(server: real)
        let empty = try await real.copy(token: account.token)
        var content = Change()
        content.inserts = try data.dataset.wire()
        let isWritten = try await real.write(content)
        XCTAssertTrue(isWritten)

        var start = clock.now
        try await signIn()
        var report = "SPEED HTTP: \(data.dataset.diaryEntries.count) entries, \(data.dataset.foods.count) products, \(data.dataset.recipes.count) recipes\n"
        report += "  first download, asked, decoded and applied: \(text(clock.now - start))\n"

        var changes: [Duration] = []
        for _ in 0..<100 {
            try await log(data.dataset.foods[1].id)
            start = clock.now
            try await client.sendChanges()
            changes.append(clock.now - start)
        }
        report += "  one change, from the queue to accepted: \(text(changes.sorted()[50])) (worst \(text(changes.max() ?? .zero)))\n"
        start = clock.now
        try await client.refresh()
        report += "  a refresh with nothing new: \(text(clock.now - start))\n"

        try await real.restore(empty)
        let before = try await local()
        start = clock.now
        let given = try await client.refresh()
        report += "  the whole copy given back: \(text(clock.now - start))"
        XCTAssertEqual(given, SyncReport(stop: .finished, undone: []))
        let body = network.requests.compactMap { if case let .giveBack(body) = $0 { body } else { nil } }.first
        report += ", \(try XCTUnwrap(body).count) bytes\n"
        print(report)
        let after = try await local()
        XCTAssertEqual(before, after)
        try await assertPhoneEqualsServer()
    }

    private func measure(_ factor: Int) async throws {
        let data = SyntheticData(times: factor)
        let folder = directory.appendingPathComponent("speed-\(factor)")
        let store = try Store(directory: folder)
        let encoded = try JSONEncoder().encode(data.dataset)
        var report = "SPEED x\(factor): \(data.dataset.diaryEntries.count) entries, \(data.dataset.foods.count) products, JSON \(encoded.count / 1024) KB\n"

        report += try line("decode the download", times: 5) { _ = try JSONDecoder().decode(Dataset.self, from: encoded) }
        let first = ServerCopy(epoch: "e", revision: 1, lineage: [:], data: data.dataset)
        let clock = ContinuousClock()
        var start = clock.now
        _ = try await store.replaceQueue(over: first)
        report += "  first download: \(text(clock.now - start))\n"
        start = clock.now
        _ = try await store.replaceQueue(over: first)
        report += "  unchanged download: \(text(clock.now - start))\n"
        var changed = data.dataset
        for index in stride(from: 0, to: changed.diaryEntries.count, by: 10) { changed.diaryEntries[index].grams += 1 }
        start = clock.now
        _ = try await store.replaceQueue(over: ServerCopy(epoch: "e", revision: 2, lineage: [:], data: changed))
        report += "  download with a tenth of the entries changed: \(text(clock.now - start))\n"

        let food = data.dataset.foods[1]
        let recipe = data.dataset.recipes[0].id
        report += try line("day") { _ = try store.readNow(.day(data.lastDay)) }
        report += try line("day totals") { _ = try store.readNow(.totals(of: data.lastDay)) }
        report += try line("logged days of a month") { _ = try store.readNow(.loggedDays(in: data.lastDay.adding(days: -30)...data.lastDay)) }
        report += try line("recent products of a meal") { _ = try store.readNow(.recentProducts(in: .lunch)) }
        report += try line("last grams") { _ = try store.readNow(.lastLoggedGrams(ofProduct: food.id)) }
        report += try line("library") { _ = try store.readNow(.library()) }
        report += try line("search") { _ = try store.readNow(.search("milk 1")) }
        report += try line("by barcode") { _ = try store.readNow(.libraryProduct(barcode: food.barcode ?? "")) }
        report += try line("recipes with totals") { _ = try store.readNow(.recipes()) }
        report += try line("one recipe") { _ = try store.readNow(.recipe(recipe)) }
        report += try line("recent ingredients") { _ = try store.readNow(.recentIngredients()) }
        report += try line("weights") { _ = try store.readNow(.weights()) }
        report += try line("target") { _ = try store.readNow(.target(on: data.lastDay)) }

        let lines = (0..<5).map { _ in CartLine(item: .product(food.id), grams: 10, nutrition: nutrition(10)) }
        var saves: [Duration] = []
        for _ in 0..<30 {
            start = clock.now
            try await store.commitCart(lines, to: .lunch, on: data.lastDay)
            saves.append(clock.now - start)
        }
        report += "  save a cart of 5: \(text(saves.sorted()[15]))\n"
        report += try await "  from the save to the screen: \(text(delayToScreen(store, lines, data.lastDay)))\n"
        try await store.database.writeWithoutTransaction { _ = try $0.checkpoint(.truncate) }
        let size = try FileManager.default.attributesOfItem(atPath: Store.file(in: folder).path)[.size] as? Int ?? 0
        report += "  file: \(size / 1024) KB\n"
        print(report)
    }

    private func line(_ name: String, times: Int = 50, _ work: () throws -> Void) throws -> String {
        let clock = ContinuousClock()
        let runs = try (0..<times).map { _ in try clock.measure(work) }.sorted()
        return "  \(name): \(text(runs[times / 2])) (worst \(text(runs[times - 1])))\n"
    }

    private func text(_ duration: Duration) -> String {
        String(format: "%.2f ms", Double(duration.components.attoseconds) / 1e15 + Double(duration.components.seconds) * 1000)
    }
}

@MainActor
private func delayToScreen(_ store: Store, _ lines: [CartLine], _ day: CalendarDay) async throws -> Duration {
    let clock = ContinuousClock()
    let watch = Watch(.day(day), in: store)
    var delays: [Duration] = []
    for round in 1...30 {
        let start = clock.now
        try await store.commitCart(lines, to: .lunch, on: day)
        while watch.values.count <= round {
            await Task.yield()
        }
        delays.append(clock.now - start)
    }
    return delays.sorted()[15]
}
