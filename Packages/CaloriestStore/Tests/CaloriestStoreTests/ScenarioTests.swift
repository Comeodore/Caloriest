@testable import CaloriestStore
import GRDB
import XCTest

class ScenarioTests: StoreTestCase {

    enum World: CaseIterable {
        case onlyThisPhone
        case refusals
        case writesOnTheServer
        case restores
        case everything
    }

    private struct Tally {
        var foreignWrites = 0
        var restores = 0
        var filesPutBack = 0
        var undone = 0
        var saved = 0
        var removals = 0
        var overtaken = 0
        var answers: [String: Int] = [:]
    }

    private static let seeds = ProcessInfo.processInfo.environment["SEEDS"].flatMap(Int.init) ?? 20
    private static let firstSeed = ProcessInfo.processInfo.environment["FIRST_SEED"].flatMap(Int.init) ?? 1

    var worlds: [World] {
        World.allCases
    }

    func testSeededRunsEndWithTheSameRowsOnBothSides() async throws {
        let server = try makeServer()
        var total = Tally()
        for world in worlds {
            for seed in Self.firstSeed..<(Self.firstSeed + Self.seeds) {
                let tally = try await run(seed: seed, in: world, server)
                total.foreignWrites += tally.foreignWrites
                total.restores += tally.restores
                total.filesPutBack += tally.filesPutBack
                total.undone += tally.undone
                total.saved += tally.saved
                total.removals += tally.removals
                total.overtaken += tally.overtaken
                total.answers.merge(tally.answers) { $0 + $1 }
            }
        }
        print("SEEDS \(type(of: self)): \(Self.seeds * worlds.count) runs, \(total)")
    }

    private func run(seed: Int, in world: World, _ server: any TestServer) async throws -> Tally {
        let note = "seed \(seed) \(world)"
        try await startOver(server: server)
        var random = SeededRandom(seed: UInt64(seed))
        var tally = Tally()
        var restore: (@Sendable () async throws -> Void)?
        var oldFile: URL?
        try await signIn()
        try await store.finishOnboarding(
            SyntheticData.profile, weightKg: 80, target: DayTarget(kcal: 2000, macros: .zero), today: today
        )

        func count(_ report: SyncReport) {
            tally.undone += report.undone.count
        }

        for _ in 0..<60 {
            if random.next(upTo: 4) == 0 {
                network.plan([.requestLost, .answerLost, .sentTwice, .answeredTooLate][random.next(upTo: 4)])
            }
            if world == .writesOnTheServer || world == .everything, random.next(upTo: 8) == 0 {
                tally.foreignWrites += try await writeSomethingOnTheServer(&random) ? 1 : 0
            }
            if world == .restores || world == .everything {
                switch random.next(upTo: 40) {
                case 0...2: restore = try await makeBackup()
                case 3:
                    await network.calmDown()
                    guard let action = restore, try await canRestore() else { break }
                    try await action()
                    restore = nil
                    tally.restores += 1
                case 4:
                    await network.calmDown()
                    _ = try await server.startNewEpoch()
                    tally.restores += 1
                default: break
                }
            }
            if world == .everything {
                switch random.next(upTo: 40) {
                case 0: oldFile = try copyOfTheFile()
                case 1:
                    guard let old = oldFile else { break }
                    try putBack(old)
                    oldFile = nil
                    tally.filesPutBack += 1
                default: break
                }
            }
            tally.removals += try await act(&random, refusable: world == .refusals || world == .everything)
            switch random.next(upTo: 7) {
            case 0, 1: try await count(client.sendChanges())
            case 2: try await count(client.refresh())
            case 3: try killAndReopen()
            case 4:
                let client = try XCTUnwrap(client)
                async let report = client.sendChanges()
                do {
                    tally.removals += try await act(&random, refusable: false)
                } catch is StoreError where world != .onlyThisPhone && world != .restores {
                    tally.overtaken += 1
                }
                try await count(report)
            default: break
            }
        }

        var expected = try await local()
        for index in expected.recipes.indices {
            expected.recipes[index].photoId = nil
        }
        await network.calmDown()
        var report = try await client.refresh()
        count(report)
        for _ in 0..<5 where report.stop != .finished {
            report = try await client.refresh()
            count(report)
        }
        XCTAssertEqual(report.stop, .finished, note)
        let left = try await unsent()
        XCTAssertEqual(left, 0, note)
        let copy = try await assertPhoneEqualsServer(note)
        try await checkOtherPhones()
        tally.saved = try await store.database.read {
            try Int.fetchOne($0, sql: "SELECT seq FROM sqlite_sequence WHERE name = 'pendingChanges'") ?? 0
        }

        if world == .onlyThisPhone || world == .restores {
            let phone = try await local()
            XCTAssertEqual(phone, expected, "something the user did is lost, \(note)")
            XCTAssertEqual(tally.undone, 0, note)
        }
        if world != .restores, world != .everything {
            XCTAssertEqual(copy.revision, network.appliedCount + tally.foreignWrites, "a change was applied twice, \(note)")
        }
        if world != .refusals, world != .everything {
            XCTAssertEqual(Set(network.refusals).subtracting(["recipes_photo_fkey"]), [], note)
        }
        if world == .onlyThisPhone || world == .refusals {
            XCTAssertLessThanOrEqual(tally.saved, network.appliedCount + tally.undone + tally.removals, "a change disappeared, \(note)")
        }
        for request in network.requests {
            switch request {
            case .change: tally.answers["change", default: 0] += 1
            case .download: tally.answers["download", default: 0] += 1
            case .giveBack: tally.answers["give back", default: 0] += 1
            }
        }
        return tally
    }

    func canRestore() async throws -> Bool {
        true
    }

    func checkOtherPhones() async throws {}

    private func writeSomethingOnTheServer(_ random: inout SeededRandom) async throws -> Bool {
        let copy = try await server.copy(token: account.token)
        func pick(_ table: SyncedTable) -> WireObject? {
            copy.data[table]?.randomElement(using: &random)
        }
        var change = Change()
        switch random.next(upTo: 9) {
        case 0:
            guard let id = pick(.foods)?["id"] else { return false }
            change.updates[.foods] = [["id": id, "name": .text("Server \(random.next(upTo: 99))")]]
        case 1:
            guard let id = pick(.foods)?["id"] else { return false }
            change.updates[.foods] = [["id": id, "inLibrary": .bool(random.next(upTo: 2) == 0)]]
        case 2:
            guard let id = pick(.foods)?["id"]?.text else { return false }
            change.deletes[.foods] = [id]
        case 3:
            guard let id = pick(.diaryEntries)?["id"]?.text else { return false }
            change.deletes[.diaryEntries] = [id]
        case 4:
            guard let id = pick(.recipes)?["id"]?.text else { return false }
            change.deletes[.recipes] = [id]
        case 5:
            guard let recipe = pick(.recipes), let id = recipe["id"], let food = pick(.foods)?["id"] else { return false }
            change.updates[.recipes] = [["id": id, "ingredients": .list([["id": .text(randomID(&random)), "foodId": food, "grams": .number(9.5)]])]]
        case 6:
            let food = food(&random, refusable: false).food(
                id: UUID(uuidString: randomID(&random)) ?? UUID(), inLibrary: true, createdAt: Instant(clock.next())
            )
            change.inserts[.foods] = try [food.rounded().wire()]
        case 7:
            guard random.next(upTo: 2) == 0, let day = pick(.measurements)?["day"]?.text else {
                change.inserts[.measurements] = try [Measurements(day: today, values: [.hipsCm: 90 + Double(random.next(upTo: 9))]).wire()]
                break
            }
            change.deletes[.measurements] = [day]
        default:
            change.inserts[.weights] = [["day": .text(today.iso), "kg": .number(60 + Double(random.next(upTo: 9)))]]
        }
        return try await server.write(change)
    }

    private func randomID(_ random: inout SeededRandom) -> String {
        UUID(uuidString: String(format: "00000000-0000-4000-8000-%012llx", random.next() >> 16))?.wire ?? ""
    }

    private func food(_ random: inout SeededRandom, refusable: Bool) -> NewProduct {
        NewProduct(
            name: refusable && random.next(upTo: 6) == 0 ? " " : "Food \(random.next(upTo: 30))",
            catalogSlug: random.next(upTo: 2) == 0 ? "zakaz:\(random.next(upTo: 12))" : nil,
            barcode: random.next(upTo: 2) == 0 ? "48200000000\(10 + random.next(upTo: 12))" : nil,
            per100: nutrition(&random)
        )
    }

    private func nutrition(_ random: inout SeededRandom) -> Nutrition {
        Nutrition(
            kcal: Double(random.next(upTo: 900_000)) / 1000 / 3,
            macros: random.next(upTo: 4) == 0 ? nil : Macros(protein: Double(random.next(upTo: 90)) / 7, fat: 0, carbs: 0.1 + 0.2)
        )
    }

    private func act(_ random: inout SeededRandom, refusable: Bool) async throws -> Int {
        let data = try await local()
        guard data.profiles.count == 1 else { return 0 }
        let foods = data.foods.filter(\.inLibrary)
        let recipes = data.recipes.filter(\.inLibrary)
        let day = today.adding(days: -random.next(upTo: 3))
        let value = nutrition(&random)
        let fresh = food(&random, refusable: refusable)
        let meal = Meal.allCases[random.next(upTo: 4)]
        guard let food = foods.randomElement(using: &random) else {
            try await store.saveProduct(fresh)
            return 0
        }
        switch random.next(upTo: 16) {
        case 0, 1:
            var lines = [
                CartLine(item: .product(food.id), grams: 33.33, nutrition: value),
                CartLine(item: .newProduct(fresh), grams: 100, nutrition: value)
            ]
            if let recipe = recipes.randomElement(using: &random) {
                lines.append(CartLine(item: .recipe(recipe.id), grams: 250, nutrition: value))
            }
            try await store.commitCart(lines, to: meal, on: day)
        case 2:
            try await store.setServing(of: food.id, grams: random.next(upTo: 2) == 0 ? nil : 42)
        case 3, 4:
            guard let entry = data.diaryEntries.randomElement(using: &random) else { return 0 }
            let name = random.next(upTo: 2) == 0 ? ItemName(name: "Edited \(random.next(upTo: 9))", brand: "B") : nil
            try await store.editEntry(entry.id, meal: meal, grams: 12.5, nutrition: value, newName: name)
        case 5:
            guard let entry = data.diaryEntries.randomElement(using: &random) else { return 0 }
            try await store.deleteEntry(entry.id)
            return 1
        case 6:
            let edit = ProductEdit(
                name: "Renamed \(random.next(upTo: 9))", brand: nil, isLiquid: food.isLiquid, per100: food.per100, servingG: food.servingG
            )
            try await store.correctProduct(food.id, to: edit, updatesPastEntries: false)
        case 7:
            let edit = ProductEdit(name: food.name, brand: food.brand, isLiquid: true, per100: value, servingG: nil)
            try await store.correctProduct(food.id, to: edit, updatesPastEntries: random.next(upTo: 2) == 0)
        case 8, 9:
            var draft = RecipeDraft(name: "Recipe \(random.next(upTo: 9))", ingredients: [
                .init(item: .newProduct(fresh), grams: 10), .init(item: .product(food.id), grams: 20)
            ])
            if random.next(upTo: 8) == 0 { draft.photoId = "lost" }
            if random.next(upTo: 2) == 0, let recipe = recipes.randomElement(using: &random) {
                draft.id = recipe.id
                draft.ingredients += recipe.ingredients.shuffled(using: &random).dropLast().map {
                    .init(id: $0.id, item: .product($0.foodId), grams: $0.grams + 1)
                }
                draft.ingredients.shuffle(using: &random)
            }
            draft.ingredients = Array(draft.ingredients.prefix(40))
            try await store.saveRecipe(draft)
        case 10:
            guard let recipe = recipes.randomElement(using: &random) else { return 0 }
            try await store.removeRecipe(recipe.id)
            return 1
        case 11:
            try await store.removeProduct(food.id)
            return 1
        case 12:
            try await store.saveWeight(70 + Double(random.next(upTo: 100)) / 7, on: day)
        case 13:
            let isRefused = refusable && random.next(upTo: 6) == 0
            let taken = Measurements.Field.allCases.filter { _ in random.next(upTo: 3) == 0 }
            let values = Dictionary((taken + [.waistCm]).map { ($0, 30 + Double(random.next(upTo: 300)) / 7) }) { $1 }
            try await store.saveMeasurements(Measurements(day: day, values: isRefused ? [.waistCm: 300.1] : values))
        case 14:
            guard let record = data.measurements.randomElement(using: &random) else { return 0 }
            try await store.deleteMeasurements(record)
            return 1
        default:
            let target = DayTarget(kcal: 1500 + random.next(upTo: 900), macros: Macros(protein: 100.0 / 3, fat: 50, carbs: 100))
            if random.next(upTo: 2) == 0 {
                try await store.setManualTarget(target, today: today)
            } else {
                try await store.setCalculatedTarget(CalculatedTarget(target: target, forKg: data.weights.last?.kg ?? 80), today: today)
            }
        }
        return 0
    }
}

final class RealScenarioTests: ScenarioTests {

    override func makeServer() throws -> any TestServer {
        try MirroredServer(real: .fromEnvironment(), fake: FakeServer())
    }

    override func canRestore() async throws -> Bool {
        let phone = try await state()?.epoch
        let current = try await server.copy(token: account.token).epoch
        return phone == current
    }
}
