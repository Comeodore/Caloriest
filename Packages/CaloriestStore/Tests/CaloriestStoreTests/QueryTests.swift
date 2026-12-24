@testable import CaloriestStore
import GRDB
import os
import XCTest

final class QueryTests: StoreTestCase {

    func testLaunchGateTellsNotDownloadedFromNoProfile() async throws {
        let before = try await store.read(.launchGate())
        network.goOffline(true)
        _ = try await client.refresh()
        let offline = try await store.read(.launchGate())
        network.goOffline(false)
        try await signIn()
        let empty = try await store.read(.launchGate())
        let target = DayTarget(kcal: 2000, macros: .zero)
        try await store.finishOnboarding(SyntheticData.profile, weightKg: 80, target: target, today: today)
        let done = try await store.read(.launchGate())
        XCTAssertEqual([before, offline, empty, done], [.notDownloadedYet, .notDownloadedYet, .needsOnboarding, .diary])
    }

    func testRecentsLastGramsAndLibraryOrder() async throws {
        let milk = try await addProduct("Milk")
        let bread = try await addProduct("Bread")
        let apple = try await addProduct("Apple")
        _ = apple
        try await log(milk, grams: 200)
        try await log(bread, grams: 40)
        let newest = try await log(milk, grams: 250, on: today.adding(days: -3))
        try await log(milk, grams: 10, to: .dinner)

        let recents = try await store.read(.recentProducts(in: .lunch))
        let library = try await store.read(.library())
        let grams = try await store.read(.lastLoggedGrams(ofProduct: milk))
        XCTAssertEqual(recents.map(\.name), ["Milk", "Bread"])
        XCTAssertEqual(library.map(\.food.name), ["Milk", "Bread", "Apple"])
        XCTAssertEqual(library.map(\.lastLoggedGrams), [10, 40, nil])
        XCTAssertEqual(grams, 10)

        let withoutDeleted = try await store.read(.recentProducts(in: .lunch, ignoring: [newest]))
        XCTAssertEqual(withoutDeleted.map(\.name), ["Bread", "Milk"])
    }

    func testTotalsKeepUnknownMacrosUnknownAndAnEmptyDayZero() async throws {
        let empty = try await store.read(.totals(of: today))
        XCTAssertEqual(empty, DayTotals(kcal: 0, macros: nil))
        let id = try await addProduct("Own")
        try await store.commitCart([
            CartLine(item: .product(id), grams: 100, nutrition: Nutrition(kcal: 80, macros: nil)),
            CartLine(item: .product(id), grams: 100, nutrition: nutrition(100))
        ], to: .lunch, on: today)
        let totals = try await store.read(.totals(of: today))
        XCTAssertEqual(totals, DayTotals(kcal: 180, macros: Macros(protein: 10, fat: 5, carbs: 2.5)))
    }

    func testSearchFoldsCyrillicCaseAndApostrophes() async throws {
        _ = try await addProduct("М’ясо Яловиче")
        let found = try await store.read(.search("м'ясо ялов"))
        XCTAssertEqual(found.count, 1)
    }

    func testTheOrderOfOneCartIsKept() async throws {
        let lines = (0..<300).map {
            CartLine(item: .newProduct(product("P\($0)")), grams: 1, nutrition: nutrition(1))
        }
        let ids = try await store.commitCart(lines, to: .lunch, on: today)
        let day = try await store.read(.day(today))
        XCTAssertEqual(day.map(\.id), ids)
        XCTAssertEqual(day.map(\.name), (0..<300).map { "P\($0)" })
    }

    func testADayBeginsAtFour() {
        let formatter = ISO8601DateFormatter()
        let zone = TimeZone(identifier: "Europe/Kyiv") ?? .gmt
        let before = formatter.date(from: "2026-12-23T01:59:00Z").map { CalendarDay.today(at: $0, in: zone) }
        let after = formatter.date(from: "2026-12-23T02:00:00Z").map { CalendarDay.today(at: $0, in: zone) }
        XCTAssertEqual(before?.iso, "2026-12-22")
        XCTAssertEqual(after?.iso, "2026-12-23")
    }

    func testServerTimesWithMicrosecondsAreReadAsMilliseconds() {
        for text in ["2026-12-23T10:00:00.123456+00:00", "2026-12-23T10:00:00.123Z", "2026-12-23T12:00:00.1234+02:00"] {
            XCTAssertEqual(Instant(wire: text)?.wire, "2026-12-23T10:00:00.123Z", text)
        }
        XCTAssertEqual(Instant(wire: "2026-12-23T10:00:00Z")?.wire, "2026-12-23T10:00:00.000Z")
    }

    func testEveryScreenQueryUsesAnIndex() async throws {
        let log = OSAllocatedUnfairLock(initialState: [String]())
        var configuration = Configuration()
        configuration.prepareDatabase { db in
            db.trace { event in
                guard case let .statement(statement) = event else { return }
                let sql = statement.expandedSQL
                log.withLock { $0.append(sql) }
            }
        }
        let folder = directory.appendingPathComponent("plans")
        let traced = try Store(directory: folder, now: { Date() }, configuration: configuration)
        let data = SyntheticData().dataset
        _ = try await traced.replaceQueue(over: ServerCopy(epoch: "e", revision: 1, lineage: [:], data: data))

        let food = try XCTUnwrap(data.foods.last)
        let recipe = try XCTUnwrap(data.recipes.first)
        let queries: [(String, @Sendable (Store) throws -> Void)] = [
            ("day", { _ = try $0.readNow(.day(CalendarDay(year: 2026, month: 12, day: 23))) }),
            ("day totals", { _ = try $0.readNow(.totals(of: CalendarDay(year: 2026, month: 12, day: 23))) }),
            ("logged days", {
                _ = try $0.readNow(.loggedDays(in: CalendarDay(year: 2026, month: 12, day: 1)...CalendarDay(year: 2026, month: 12, day: 31)))
            }),
            ("recent products", { _ = try $0.readNow(.recentProducts(in: .lunch)) }),
            ("recent recipes", { _ = try $0.readNow(.recentRecipes(in: .lunch)) }),
            ("last grams of a product", { _ = try $0.readNow(.lastLoggedGrams(ofProduct: food.id)) }),
            ("last grams of a recipe", { _ = try $0.readNow(.lastLoggedGrams(ofRecipe: recipe.id)) }),
            ("library", { _ = try $0.readNow(.library()) }),
            ("search", { _ = try $0.readNow(.search("milk")) }),
            ("product", { _ = try $0.readNow(.product(food.id)) }),
            ("by barcode", { _ = try $0.readNow(.libraryProduct(barcode: food.barcode ?? "")) }),
            ("by slug", { _ = try $0.readNow(.libraryProduct(slug: food.catalogSlug ?? "")) }),
            ("entries of a product", { _ = try $0.readNow(.entryCount(ofProduct: food.id)) }),
            ("recipes", { _ = try $0.readNow(.recipes()) }),
            ("recipe", { _ = try $0.readNow(.recipe(recipe.id)) }),
            ("recipes using a product", { _ = try $0.readNow(.recipeNames(using: food.id)) }),
            ("photo in use", { _ = try $0.readNow(.isPhotoInUse("x")) }),
            ("recent ingredients", { _ = try $0.readNow(.recentIngredients()) }),
            ("weights", { _ = try $0.readNow(.weights()) }),
            ("latest weight", { _ = try $0.readNow(.latestWeight()) }),
            ("target", { _ = try $0.readNow(.target(on: CalendarDay(year: 2026, month: 12, day: 23))) }),
            ("profile", { _ = try $0.readNow(.profile()) }),
            ("gate", { _ = try $0.readNow(.launchGate()) }),
            ("unsent", { _ = try $0.readNow(.unsentChanges()) })
        ]
        let plain = try DatabaseQueue(path: Store.file(in: folder).path)
        var report = ""
        for (name, run) in queries {
            log.withLock { $0 = [] }
            try run(traced)
            for sql in log.withLock({ $0 }) where sql.hasPrefix("SELECT") && !sql.contains("sqlite_master") {
                let plan = try await plain.read { try Row.fetchAll($0, sql: "EXPLAIN QUERY PLAN \(sql)").map { $0["detail"] as String } }
                report += "\(name): \(plan.joined(separator: " | "))\n"
                XCTAssertFalse(plan.contains { $0 == "SCAN diaryEntries" || $0 == "SCAN e" }, "\(name): \(plan)")
            }
        }
        print(report)
    }
}
