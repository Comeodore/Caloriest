@testable import CaloriestStore
import GRDB
import XCTest

final class RemovedEmojiTests: StoreTestCase {

    func testAFileOfContract4LosesItsEmojiAndSendsWhatWaited() async throws {
        let milk = product("Milk").food(id: UUID(), inLibrary: true, createdAt: Instant(clock.next()))
        let bread = product("Bread").food(id: UUID(), inLibrary: true, createdAt: Instant(clock.next()))
        let soup = recipe("Soup", of: milk)
        let toast = recipe("Toast", of: bread)
        var renamed = soup
        renamed.name = "Better soup"
        try await writeOnTheServer(inserts: [.foods: [milk.wire()], .recipes: [soup.wire()]])

        var creation = Change()
        creation.inserts = try [.foods: [wireOfContract4(bread)], .recipes: [wireOfContract4(toast)]]
        var rename = Change()
        rename.updates = [.recipes: [["id": .text(soup.id.wire), "name": .text("Better soup")]]]
        let waiting = try [
            PendingChange(id: UUID(), subject: .recipe, change: creation, before: [
                RowBefore(table: .foods, key: bread.id.wire, row: nil),
                RowBefore(table: .recipes, key: toast.id.wire, row: nil)
            ]),
            PendingChange(id: UUID(), subject: .recipe, change: rename, before: [
                RowBefore(table: .recipes, key: soup.id.wire, row: wireOfContract4(soup))
            ])
        ]
        try writeFile(ofContract: 4, queue: waiting, knownRevision: 1) { db in
            for food in [milk, bread] {
                try food.insert(in: db)
            }
            for recipe in [renamed, toast] {
                try recipe.insert(in: db)
            }
            try db.execute(sql: "UPDATE foods SET emoji = '🥛'; UPDATE recipes SET emoji = '🍲'")
        }

        try open()
        let (columns, queue) = try await store.database.read { db in
            try (db.columns(in: "foods") + db.columns(in: "recipes"), String.fetchAll(db, sql: "SELECT change || before FROM pendingChanges"))
        }
        XCTAssertFalse(columns.map(\.name).contains("emoji"))
        XCTAssertEqual(queue.count, 2)
        XCTAssertFalse(queue.joined().contains("emoji"))

        let report = try await client.sendChanges()

        XCTAssertEqual(report, SyncReport(stop: .finished))
        XCTAssertEqual(network.refusals, [])
        let library = try await store.read(.libraryFoods())
        let recipes = try await store.read(.recipes())
        XCTAssertEqual(Set(library.map(\.name)), ["Milk", "Bread"])
        XCTAssertEqual(Set(recipes.map(\.recipe.name)), ["Better soup", "Toast"])
        try await assertPhoneEqualsServer()
    }

    func testAnUpdateOfOnlyTheEmojiLeavesTheQueueAndTheRowBesideItStays() async throws {
        let milk = product("Milk").food(id: UUID(), inLibrary: true, createdAt: Instant(clock.next()))
        let bread = product("Bread").food(id: UUID(), inLibrary: true, createdAt: Instant(clock.next()))
        var renamed = bread
        renamed.name = "Rye bread"
        try await writeOnTheServer(inserts: [.foods: [milk.wire(), bread.wire()]])

        let onlyEmoji: WireObject = ["id": .text(milk.id.wire), "emoji": .text("🥛")]
        let rename: WireObject = ["id": .text(bread.id.wire), "name": .text("Rye bread")]
        var both = Change()
        both.updates = [.foods: [onlyEmoji, rename]]
        var nothingElse = Change()
        nothingElse.updates = [.foods: [onlyEmoji]]
        let waiting = try [
            PendingChange(id: UUID(), subject: .product, change: both, before: [
                RowBefore(table: .foods, key: milk.id.wire, row: wireOfContract4(milk)),
                RowBefore(table: .foods, key: bread.id.wire, row: wireOfContract4(bread))
            ]),
            PendingChange(id: UUID(), subject: .product, change: nothingElse, before: [
                RowBefore(table: .foods, key: milk.id.wire, row: wireOfContract4(milk))
            ])
        ]
        try writeFile(ofContract: 4, queue: waiting, knownRevision: 1) { db in
            for food in [milk, renamed] {
                try food.insert(in: db)
            }
        }

        try open()
        let queue = try await queue()
        XCTAssertEqual(queue.map(\.id), [waiting[0].id], "A change without rows is not kept.")
        XCTAssertEqual(queue.first?.change.updates, [.foods: [rename]])

        let report = try await client.sendChanges()

        XCTAssertEqual(report, SyncReport(stop: .finished))
        XCTAssertEqual(network.refusals, [])
        let library = try await store.read(.libraryFoods())
        XCTAssertEqual(Set(library.map(\.name)), ["Milk", "Rye bread"])
        try await assertPhoneEqualsServer()
    }

    private func recipe(_ name: String, of food: Food) -> Recipe {
        Recipe(
            id: UUID(), inLibrary: true, name: name, description: nil, photoId: nil, isLiquid: false, cookedWeightG: nil,
            createdAt: Instant(clock.next()), ingredients: [Recipe.Ingredient(id: UUID(), foodId: food.id, grams: 200)]
        )
    }

    private func wireOfContract4(_ row: some SyncedRow) throws -> WireObject {
        try row.wire().merging(["emoji": .text("🍲")]) { $1 }
    }
}
