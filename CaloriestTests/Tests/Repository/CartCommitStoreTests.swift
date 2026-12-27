import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class CartCommitStoreTests: LocalStoreTestCase {

    private let milk = CachedMacros(kcal: 52, p: 2.9, f: 2.5, c: 4.7)
    private let glass = CachedMacros(kcal: 104, p: 5.8, f: 5, c: 9.4)
    private let ean13 = "4006381333931"
    private let gtin14 = "04006381333931"

    func test_remotePick_whoseBarcodeIsInTheLibrary_reusesThatProduct() async throws {
        let data = try await makeData()
        let foods = FoodRepository(data: data)
        let own = try await foods.saveCustomFood(.makeMock(name: "Milk 2.5%", barcode: ean13, per100g: milk), uid: uid)

        let outcome = try await foods.commitCart(items: [
            .remote(slug: "silpo-milk-900", barcode: ean13, source: .silpo, name: "Молоко 2,5%", per100g: milk, grams: 200,
                    logged: glass, day: "2026-12-20")
        ], uid: uid)

        let library = await data.value(.libraryFoods)
        XCTAssertEqual(library.map(\.id), [own], "Picks dedupe against the library by barcode. No duplicate row.")
        XCTAssertEqual(library.first?.name, "Milk 2.5%", "The user's own product keeps its name.")
        let entry = try await entries(on: "2026-12-20", in: data).first
        XCTAssertEqual(entry?.foodId, own, "The new entry belongs to the product that was already in the library.")
        XCTAssertEqual(outcome.reusedFoodIdPaths[0], own, "The commit says which library product the pick turned out to be.")
    }

    func test_barcode_isStoredAsGTIN14_andAScannedEAN13FindsIt() async throws {
        let data = try await makeData()
        let foods = FoodRepository(data: data)

        let own = try await foods.saveCustomFood(.makeMock(name: "Milk 2.5%", barcode: ean13, per100g: milk), uid: uid)

        let stored = try await foods.fetchFood(foodIdPath: own, uid: uid)
        XCTAssertEqual(stored?.barcode, gtin14, "Barcodes are stored as GTIN-14 (zero-padded).")
        let byScan = try await foods.findByBarcode(ean13, uid: uid)
        let byPadded = try await foods.findByBarcode(gtin14, uid: uid)
        XCTAssertEqual(byScan?.id, own, "A raw EAN-13 scan must match the library.")
        XCTAssertEqual(byPadded?.id, own)
    }

    func test_remotePick_whoseSlugIsInTheLibrary_reusesThatProduct() async throws {
        let data = try await makeData()
        let foods = FoodRepository(data: data)
        let own = try await foods.saveCustomFood(
            .makeMock(name: "Milk 2.5%", slug: "zakaz-milk-25", per100g: milk, source: .zakaz),
            uid: uid
        )

        let outcome = try await foods.commitCart(items: [
            .remote(slug: "zakaz-milk-25", barcode: nil, name: "Milk 2.5%", per100g: milk, grams: 200, logged: glass,
                    day: "2026-12-20")
        ], uid: uid)

        let library = await data.value(.libraryFoods)
        XCTAssertEqual(library.map(\.id), [own], "Picks dedupe against the library by barcode, then slug.")
        let entry = try await entries(on: "2026-12-20", in: data).first
        XCTAssertEqual(entry?.foodId, own)
        XCTAssertEqual(outcome.reusedFoodIdPaths[0], own)
    }

    func test_newRemotePick_isSavedWithItsProvenance() async throws {
        let data = try await makeData()
        let foods = FoodRepository(data: data)

        try await foods.commitCart(items: [
            .remote(slug: "silpo-milk-900", barcode: ean13, source: .silpo, name: "Milk 2.5%", brand: "Farm", per100g: milk,
                    grams: 200, logged: glass, day: "2026-12-20")
        ], uid: uid)

        let saved = try await unwrapped(data.value(.libraryFoods).first)
        XCTAssertEqual(saved.name, "Milk 2.5%")
        XCTAssertEqual(saved.brand, "Farm")
        XCTAssertEqual(saved.source, .silpo, "The source is threaded from the pick's provenance.")
        XCTAssertEqual(saved.slug, "silpo-milk-900")
        XCTAssertEqual(saved.barcode, gtin14)
        XCTAssertEqual(saved.per100g, milk)
    }

    func test_entries_landInTheChosenMealAndDay() async throws {
        let data = try await makeData()
        let foods = FoodRepository(data: data)
        let own = try await foods.saveCustomFood(.makeMock(name: "Milk 2.5%", per100g: milk), uid: uid)

        try await foods.commitCart(items: [
            .library(own, grams: 200, logged: glass, meal: .lunch, day: "2026-12-20"),
            .library(own, grams: 100, logged: milk, meal: .snacks, day: "2026-12-21")
        ], uid: uid)

        let first = try await entries(on: "2026-12-20", in: data)
        let second = try await entries(on: "2026-12-21", in: data)
        let between = try await entries(on: "2026-12-22", in: data)
        XCTAssertEqual(first.map(\.meal), [.lunch], "The entry is in the meal whose Add button was used.")
        XCTAssertEqual(first.map(\.grams), [200], "The entry is on the day that was open.")
        XCTAssertEqual(second.map(\.meal), [.snacks])
        XCTAssertEqual(second.map(\.grams), [100])
        XCTAssertTrue(between.isEmpty, "No other day gets an entry.")
    }

    func test_amountScreen_storesGramsTimesPer100Over100() async throws {
        let data = try await makeData()
        let picked = SelectedFood.makeMockRemote(
            slug: "zakaz-granola",
            barcode: "5901234123457",
            per100g: CachedMacros(kcal: 350, p: 12, f: 8, c: 50),
            defaultServingG: nil
        )
        let item = CartItem.food(picked)
        let cart = CartCommitViewModel(
            items: [item],
            meal: .breakfast,
            day: CalendarDay(year: 2026, month: 12, day: 20),
            foodRepository: FoodRepository(data: data)
        )
        cart.setGrams(item, 150)

        let saved = await cart.commit(uid: uid)

        XCTAssertTrue(saved, "A valid cart is saved on the phone without a server.")
        let entry = try await unwrapped(entries(on: "2026-12-20", in: data).first)
        XCTAssertEqual(entry.grams, 150)
        XCTAssertEqual(entry.cachedMacros.kcal, 525, accuracy: 0.001, "150 g × 350 kcal / 100 = 525 kcal.")
        XCTAssertEqual(entry.cachedMacros.p, 18, accuracy: 0.001, "150 g × 12 / 100 = 18 g protein.")
        XCTAssertEqual(entry.cachedMacros.f, 12, accuracy: 0.001, "150 g × 8 / 100 = 12 g fat.")
        XCTAssertEqual(entry.cachedMacros.c, 75, accuracy: 0.001, "150 g × 50 / 100 = 75 g carbs.")
        XCTAssertEqual(entry.meal, .breakfast)
        XCTAssertEqual(entry.name, "Mock Remote Food")
    }

    func test_recentDiary_isNewestFirst() async throws {
        let data = try await makeData(clock: tickingClock())
        let foods = FoodRepository(data: data)
        let apple = try await foods.saveCustomFood(.makeMock(name: "Apple"), uid: uid)
        let bread = try await foods.saveCustomFood(.makeMock(name: "Bread"), uid: uid)
        let numbers = CachedMacros(kcal: 25, p: 1, f: 0.5, c: 4)

        try await foods.commitCart(items: [.library(apple, grams: 10, logged: numbers, day: "2026-12-18")], uid: uid)
        try await foods.commitCart(items: [.library(bread, grams: 20, logged: numbers, day: "2026-12-20")], uid: uid)
        try await foods.commitCart(items: [.library(apple, grams: 30, logged: numbers, day: "2026-12-19")], uid: uid)

        let recent = await data.value(.recentDiary)
        XCTAssertEqual(recent.map(\.grams), [30, 20, 10],
                       "'Recently used' and the prefilled grams come from the newest entry, by when it was logged, " +
                           "not by its day.")
        XCTAssertEqual(recent.map(\.name), ["Apple", "Bread", "Apple"])
    }
}
