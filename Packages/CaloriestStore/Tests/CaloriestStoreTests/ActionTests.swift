@testable import CaloriestStore
import GRDB
import XCTest

final class ActionTests: StoreTestCase {

    private let target = DayTarget(kcal: 2000, macros: Macros(protein: 150, fat: 66.667, carbs: 200))

    override func setUp() async throws {
        try await super.setUp()
        try await signIn()
    }

    func testOnboardingIsOneChangeWithProfileWeightAndTarget() async throws {
        try await store.finishOnboarding(SyntheticData.profile, weightKg: 81.26, target: target, today: today)
        let queue = try await queue()
        XCTAssertEqual(queue.count, 1)
        XCTAssertEqual(queue[0].change.inserts.mapValues(\.count), [.profiles: 1, .weights: 1, .dailyTargets: 1])
        XCTAssertEqual(queue[0].change.inserts[.profiles]?[0]["manualKcal"], .null)
        XCTAssertEqual(queue[0].change.inserts[.weights]?[0]["kg"], .number(81.3))
        XCTAssertEqual(queue[0].change.inserts[.dailyTargets]?[0]["firstDay"], .text("2026-12-22"))
        try await syncAndCompare()
    }

    func testCartWithNewProductsAndServingIsOneChange() async throws {
        let own = try await addProduct("Own", barcode: "4820000000001")
        let lines = [
            CartLine(item: .product(own), grams: 50, nutrition: nutrition(50)),
            CartLine(item: .newProduct(product("Twin A", barcode: "4820000000002")), grams: 100, nutrition: nutrition(100)),
            CartLine(item: .newProduct(product("Twin B", barcode: "04820000000002")), grams: 100, nutrition: nutrition(100)),
            CartLine(item: .newProduct(product("Own again", barcode: "4820000000001")), grams: 100, nutrition: nutrition(100))
        ]
        let entries = try await store.commitCart(lines, to: .dinner, on: today, servings: [own: 25])
        let queue = try await queue()
        XCTAssertEqual(queue.count, 2)
        XCTAssertEqual(queue[1].change.inserts.mapValues(\.count), [.foods: 1, .diaryEntries: 4])
        XCTAssertEqual(queue[1].change.updates[.foods], [["id": .text(own.wire), "servingG": .number(25)]])
        let day = try await store.read(.day(today))
        XCTAssertEqual(day.map(\.id), entries)
        XCTAssertEqual(day.map(\.name), ["Own", "Twin A", "Twin A", "Own"])
        try await syncAndCompare()
    }

    func testEditingAnEntryRenamesItsProductInTheSameChange() async throws {
        let id = try await addProduct("Milk")
        let entry = try await log(id)
        try await store.editEntry(
            entry, meal: .snacks, grams: 200, nutrition: nutrition(200), productName: ProductName(name: "Oat milk", brand: " ")
        )
        let last = try await queue().last?.change
        XCTAssertEqual(last?.updates[.foods], [["id": .text(id.wire), "name": .text("Oat milk")]])
        XCTAssertEqual(last?.updates[.diaryEntries], [[
            "id": .text(entry.wire), "meal": .text("snacks"), "grams": .number(200),
            "kcal": .number(200), "proteinG": .number(20), "fatG": .number(10), "carbsG": .number(5)
        ]])
        try await syncAndCompare()
    }

    func testGramsAlwaysTravelWithTheWholeNutrition() async throws {
        let entry = try await log(addProduct("Water"))
        try await store.editEntry(entry, meal: .lunch, grams: 150, nutrition: nutrition(100))
        let last = try await queue().last?.change
        XCTAssertEqual(last?.updates[.diaryEntries]?.first?.keys.sorted(), ["carbsG", "fatG", "grams", "id", "kcal", "proteinG"])
    }

    func testAnEditThatChangesNothingSendsNothing() async throws {
        let id = try await addProduct("Milk")
        let entry = try await log(id)
        let before = try await unsent()
        try await store.editEntry(entry, meal: .lunch, grams: 100, nutrition: nutrition(100), productName: ProductName(name: "Milk", brand: nil))
        try await store.renameProduct(id, name: "Milk", brand: nil)
        let after = try await unsent()
        XCTAssertEqual(before, after)
    }

    func testCorrectingAProductTouchesPastEntriesOnlyWhenAsked() async throws {
        let id = try await addProduct("Bread", kcal: 100)
        try await log(id, grams: 50, kcal: 50)
        let edit = ProductEdit(name: "Bread", brand: nil, isLiquid: false, per100: Nutrition(kcal: 200, macros: nil), servingG: 30)
        try await store.correctProduct(id, to: edit, updatesPastEntries: false)
        var day = try await store.read(.day(today))
        XCTAssertEqual(day[0].entry.nutrition, nutrition(50))

        var second = edit
        second.per100.kcal = 300
        try await store.correctProduct(id, to: second, updatesPastEntries: true)
        day = try await store.read(.day(today))
        XCTAssertEqual(day[0].entry.nutrition, Nutrition(kcal: 150, macros: nil))
        let last = try await queue().last?.change
        XCTAssertEqual(last?.updates.mapValues(\.count), [.foods: 1, .diaryEntries: 1])
        XCTAssertEqual(last?.updates[.diaryEntries]?[0]["proteinG"], .null)
        try await syncAndCompare()
    }

    func testSavingAndEditingARecipe() async throws {
        let bread = try await addProduct("Bread", kcal: 200)
        let ham = product("Ham", kcal: 300)
        let id = try await store.saveRecipe(RecipeDraft(name: "Toast", cookedWeightG: 90, ingredients: [
            .init(item: .product(bread), grams: 50), .init(item: .newProduct(ham), grams: 50)
        ]))
        let created = try await queue().last?.change
        XCTAssertEqual(created?.inserts.mapValues(\.count), [.recipes: 1, .foods: 1])
        XCTAssertEqual(created?.updates[.foods]?.count, 1)

        let saved = try await store.read(.recipe(id))
        let card = try XCTUnwrap(saved)
        XCTAssertEqual(card.totals.kcal, 250)
        XCTAssertEqual(card.rawWeightG, 100)
        XCTAssertEqual(card.per100.kcal, 250 * 100 / 90, accuracy: 0.0001)

        try await store.saveRecipe(RecipeDraft(id: id, name: "Toast", ingredients: [
            .init(id: card.lines[1].id, item: .product(card.lines[1].food.id), grams: 60),
            .init(id: card.lines[0].id, item: .product(bread), grams: 50),
            .init(item: .newProduct(ham), grams: 10)
        ]))
        let edited = try await store.read(.recipe(id))
        XCTAssertEqual(edited?.lines.map(\.food.name), ["Ham", "Bread", "Ham"])
        XCTAssertEqual(Set(edited?.lines.map(\.food.id) ?? []).count, 2)
        let library = try await store.read(.library())
        XCTAssertEqual(library.map(\.food.name), ["Bread"])
        try await syncAndCompare()
    }

    func testDeletingAProductHidesItOnlyWhenSomethingUsesIt() async throws {
        let unused = try await addProduct("Unused")
        let eaten = try await addProduct("Eaten", barcode: "4820000000003", slug: "zakaz:1")
        try await log(eaten)
        try await store.removeProduct(unused)
        try await store.removeProduct(eaten)
        let removals = try await queue().suffix(2).map(\.change)
        XCTAssertEqual(removals[0].deletes, [.foods: [unused.wire]])
        XCTAssertEqual(removals[1].updates, [.foods: [["id": .text(eaten.wire), "inLibrary": .bool(false)]]])
        XCTAssertEqual(removals[1].deletes, [:])
        let library = try await store.read(.library())
        let found = try await store.read(.search("eaten"))
        let byBarcode = try await store.read(.libraryProduct(barcode: "4820000000003"))
        let bySlug = try await store.read(.libraryProduct(slug: "zakaz:1"))
        let recents = try await store.read(.recentProducts(in: .lunch))
        let day = try await store.read(.day(today))
        XCTAssertEqual(library, [])
        XCTAssertEqual(found, [])
        XCTAssertNil(byBarcode)
        XCTAssertNil(bySlug)
        XCTAssertEqual(recents, [])
        XCTAssertEqual(day.map(\.name), ["Eaten"])

        let again = try await addProduct("Eaten again", barcode: "4820000000003")
        XCTAssertNotEqual(again, eaten)
        try await syncAndCompare()
    }

    func testDeletingARecipeWithAndWithoutHistory() async throws {
        let bread = try await addProduct("Bread")
        let unused = try await store.saveRecipe(RecipeDraft(name: "A", ingredients: [.init(item: .product(bread), grams: 50)]))
        let eaten = try await store.saveRecipe(RecipeDraft(name: "B", ingredients: [.init(item: .product(bread), grams: 50)]))
        try await store.commitCart([CartLine(item: .recipe(eaten), grams: 50, nutrition: nutrition(50))], to: .lunch, on: today)
        try await store.removeRecipe(unused)
        try await store.removeRecipe(eaten)
        let recipes = try await store.read(.recipes())
        let recents = try await store.read(.recentRecipes(in: .lunch))
        let day = try await store.read(.day(today))
        XCTAssertEqual(recipes, [])
        XCTAssertEqual(recents, [])
        XCTAssertEqual(day.map(\.name), ["B"])
        try await syncAndCompare()
    }

    func testDeletingAnEntryWeightTargetsAndPlan() async throws {
        try await store.finishOnboarding(SyntheticData.profile, weightKg: 80, target: target, today: today.adding(days: -10))
        let entry = try await log(addProduct("Milk"))
        try await store.deleteEntry(entry)
        try await store.deleteEntry(entry)
        try await store.saveWeight(79.5, on: today)
        try await store.saveWeight(79.4, on: today)

        let manual = DayTarget(kcal: 1800, macros: Macros(protein: 120, fat: 60, carbs: 195))
        try await store.setManualTarget(manual, today: today)
        let set = try await queue().last?.change
        XCTAssertEqual(set?.updates[.profiles]?[0].keys.sorted(), ["manualCarbsG", "manualFatG", "manualKcal", "manualProteinG"])
        XCTAssertEqual(set?.inserts[.dailyTargets]?.count, 1)
        try await store.clearManualTarget(calculated: target, today: today)
        let cleared = try await store.read(.profile())
        XCTAssertNil(cleared?.manualTarget)
        XCTAssertNotNil(cleared)

        var plan = try XCTUnwrap(cleared)
        plan.goal = .maintain
        plan.targetWeightKg = nil
        plan.pacePercent = nil
        try await store.updatePlan(plan, clearsManualTarget: false, target: DayTarget(kcal: 2300, macros: target.macros), today: today)

        let old = try await store.read(.target(on: today.adding(days: -5)))
        let new = try await store.read(.target(on: today))
        let latest = try await store.read(.latestWeight())
        XCTAssertEqual(old?.kcal, 2000)
        XCTAssertEqual(new?.kcal, 2300)
        XCTAssertEqual(latest, Weight(day: today, kg: 79.4))
        try await syncAndCompare()
    }

    func testAnActionOnSomethingThatIsNotThereChangesNothing() async throws {
        let before = try await local()
        do {
            try await store.commitCart([
                CartLine(item: .newProduct(product("New")), grams: 1, nutrition: nutrition(1)),
                CartLine(item: .product(UUID()), grams: 1, nutrition: nutrition(1))
            ], to: .lunch, on: today)
            XCTFail("the reference must be refused")
        } catch {
            XCTAssertEqual(error as? StoreError, .brokenReference)
        }
        let after = try await local()
        let unsent = try await unsent()
        XCTAssertEqual(before, after)
        XCTAssertEqual(unsent, 0)
    }

    func testAFailedActionLeavesNeitherRowsNorAQueueItem() async throws {
        let before = try await local()
        do {
            try await store.perform(.product) { change in
                try change.save(NewProduct(name: "A", barcode: "1", per100: .zero).food(id: change.newID(), inLibrary: true, createdAt: change.now))
                try change.db.execute(sql: "INSERT INTO foods (id) VALUES (1)")
            }
            XCTFail("the row must be refused")
        } catch {}
        let after = try await local()
        let unsent = try await unsent()
        XCTAssertEqual(before, after)
        XCTAssertEqual(unsent, 0)
    }
}
