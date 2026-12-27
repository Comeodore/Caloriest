@testable import CaloriestStore
import GRDB
import XCTest

final class ReceivedRecipeTests: StoreTestCase {

    private let barcode = "4820000000017"

    private var flour: NewProduct {
        product("Flour", kcal: 350, barcode: barcode)
    }

    func testAFileOfContract2KeepsItsQueueAndDownloadsEverythingOnce() async throws {
        let flour = flour.food(id: UUID(), inLibrary: false, createdAt: Instant(clock.next()))
        let soup = recipe("Soup", of: flour)
        let pancakes = recipe("Pancakes", of: flour)
        let toast = recipe("Toast", of: flour)
        var received = pancakes
        received.isReceived = true
        received.authorName = "Anna"
        try await writeOnTheServer(inserts: [.foods: [flour.wire()], .recipes: [soup.wire(), received.wire()]])

        var rename = Change()
        rename.updates = [.recipes: [["id": .text(soup.id.wire), "name": .text("Better soup")]]]
        var creation = Change()
        creation.inserts = try [.recipes: [wireOfContract2(toast)]]
        let waiting = try [
            PendingChange(id: UUID(), subject: .recipe, change: rename, before: [
                RowBefore(table: .recipes, key: soup.id.wire, row: wireOfContract2(soup))
            ]),
            PendingChange(id: UUID(), subject: .recipe, change: creation, before: [
                RowBefore(table: .recipes, key: toast.id.wire, row: nil)
            ])
        ]
        var renamed = soup
        renamed.name = "Better soup"
        try writeFileOfContract2(foods: [flour], recipes: [renamed, pancakes, toast], queue: waiting, knownRevision: 1)

        try open()
        let kept = try await queue()
        XCTAssertEqual(kept.map(\.id), waiting.map(\.id))

        let report = try await client.sendChanges()
        XCTAssertEqual(report.stop, .finished)
        XCTAssertEqual(report.undone, [])
        XCTAssertEqual(network.refusals, [])
        guard case .download(_, nil)? = network.requests.first else { return XCTFail("no full download") }
        XCTAssertEqual(network.requests.count, 3, "one download, and each change once")
        let recipes = try await store.read(.recipes()).map(\.recipe)
        XCTAssertEqual(recipes.map(\.name), ["Better soup", "Pancakes", "Toast"])
        XCTAssertEqual(recipes.map(\.isReceived), [false, true, false])
        XCTAssertEqual(recipes.map(\.authorName), [nil, "Anna", nil])
        try await assertPhoneEqualsServer()

        try await client.refresh()
        guard case .download(_, .some)? = network.requests.last else { return XCTFail("everything was downloaded twice") }
    }

    func testProductsOfAReceivedRecipeStayOutOfTheScannerAndOfOwnRecipes() async throws {
        let pancakes = try await savePancakes()
        let theirs = try await store.read(.recipe(pancakes))?.lines.first?.food.id
        let scannedBefore = try await store.read(.anyProduct(barcode: barcode))
        XCTAssertEqual(scannedBefore?.id, theirs, "The fixture: an ingredient of an own recipe is found.")

        try await store.receiveWithoutServer(pancakes, from: "Anna")

        let scanned = try await store.read(.anyProduct(barcode: barcode))
        XCTAssertNil(scanned)
        let bread = try await store.saveRecipe(RecipeDraft(name: "Bread", ingredients: [.init(item: .newProduct(flour), grams: 500)]))
        let mine = try await store.read(.recipe(bread))?.lines.first?.food.id
        XCTAssertNotNil(mine)
        XCTAssertNotEqual(mine, theirs)
        let scannedAfter = try await store.read(.anyProduct(barcode: barcode))
        XCTAssertEqual(scannedAfter?.id, mine)
    }

    func testAReceivedRecipeCanBeLoggedAndRemovedButNotChanged() async throws {
        try await signIn()
        let pancakes = try await savePancakes()
        let ownOnly = try await store.read(.hasReceivedRecipes())
        try await store.receiveWithoutServer(pancakes, from: "Anna")
        let withReceived = try await store.read(.hasReceivedRecipes())
        XCTAssertFalse(ownOnly)
        XCTAssertTrue(withReceived)

        do {
            try await store.saveRecipe(RecipeDraft(id: pancakes, name: "Mine", ingredients: [.init(item: .newProduct(flour), grams: 1)]))
            XCTFail("only the author changes the recipe")
        } catch {
            XCTAssertEqual(error as? StoreError, .receivedRecipe)
        }
        let unchanged = try await store.read(.recipe(pancakes))
        XCTAssertEqual(unchanged?.recipe.name, "Pancakes")

        try await store.commitCart([CartLine(item: .recipe(pancakes), grams: 100, nutrition: nutrition(350))], to: .lunch, on: today)
        try await store.removeRecipe(pancakes)

        let removal = try await queue().last?.change
        XCTAssertEqual(removal?.updates, [.recipes: [["id": .text(pancakes.wire), "inLibrary": .bool(false)]]])
        let recipes = try await store.read(.recipes())
        XCTAssertEqual(recipes, [])
        let afterRemoval = try await store.read(.hasReceivedRecipes())
        XCTAssertFalse(afterRemoval)
        let day = try await store.read(.day(today))
        XCTAssertEqual(day.map(\.name), ["Pancakes"])
        XCTAssertEqual(day.map(\.entry.nutrition.kcal), [350])
    }

    private func savePancakes() async throws -> UUID {
        try await store.saveRecipe(RecipeDraft(name: "Pancakes", ingredients: [.init(item: .newProduct(flour), grams: 200)]))
    }

    private func recipe(_ name: String, of food: Food) -> Recipe {
        Recipe(
            id: UUID(), inLibrary: true, name: name, description: nil, photoId: nil, isLiquid: false, cookedWeightG: nil,
            createdAt: Instant(clock.next()), ingredients: [Recipe.Ingredient(id: UUID(), foodId: food.id, grams: 200)]
        )
    }

    private func wireOfContract2(_ recipe: Recipe) throws -> WireObject {
        try recipe.wire().filter { !["isReceived", "authorName"].contains($0.key) }
    }

    private func writeFileOfContract2(foods: [Food], recipes: [Recipe], queue: [PendingChange], knownRevision: Int) throws {
        try close()
        try Scratch.remove(directory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = try DatabasePool(path: Store.file(in: directory).path)
        try Migrations.all.migrate(file, upTo: "0001_store")
        try file.write { db in
            for food in foods {
                try food.insert(in: db)
            }
            for recipe in recipes {
                try db.execute(
                    sql: "INSERT INTO recipes (id, inLibrary, name, isLiquid, createdAt) VALUES (?, 1, ?, 0, ?)",
                    arguments: [recipe.id, recipe.name, recipe.createdAt]
                )
                for (position, ingredient) in recipe.ingredients.enumerated() {
                    try db.execute(
                        sql: "INSERT INTO recipeIngredients (id, recipeId, position, foodId, grams) VALUES (?, ?, ?, ?, ?)",
                        arguments: [ingredient.id, recipe.id, position, ingredient.foodId, ingredient.grams]
                    )
                }
            }
            try SyncState.start(userId: account.userId, appleSub: "test", in: db)
            try db.execute(sql: "UPDATE syncState SET epoch = ?, knownRevision = ?", arguments: [account.epoch, knownRevision])
            for pending in queue {
                try pending.append(in: db)
            }
        }
        try file.close()
    }
}
