@testable import CaloriestStore
import Foundation

struct FakeTransport: TestServer {

    let server = FakeServer()

    func answer(to request: SyncRequest, token: String) async -> SyncAnswer {
        await server.answer(to: request, token: token)
    }

    func reset() async throws -> TestAccount {
        await server.reset(epoch: nil)
    }

    func startNewEpoch() async throws -> TestAccount {
        await server.startNewEpoch(named: UUID().wire)
    }

    func write(_ change: Change) async throws -> Bool {
        await server.write(change)
    }

    func backup(token _: String) async throws -> FakeServer.Backup {
        await server.backup()
    }

    func restore(_ backup: FakeServer.Backup) async throws {
        await server.restore(backup)
    }

    func signOut(token: String) async throws {
        await server.signOut(token: token)
    }

    func deleteAccount(token: String) async throws {
        await server.deleteAccount(token: token)
    }

    func copy(token: String) async throws -> RawCopy {
        try await server.copy(token: token)
    }
}

actor FakeServer {

    fileprivate typealias Tables = [SyncedTable: [String: WireObject]]

    private struct Refusal: Error {
        let status: Int
        let code: String
        var reason: String?
        var epoch: String?
        var restoredFrom: [String: Int]?

        static func content(_ reason: String) -> Refusal {
            Refusal(status: 422, code: "refused", reason: reason)
        }
    }

    private struct SentCopy: Decodable {
        let epoch: String
        let lineage: [String: Int]
        let data: [SyncedTable: [WireObject]]
    }

    private static let userId = "00000000-0000-4000-8000-000000000001"
    private static let token = "cal_\(userId.replacingOccurrences(of: "-", with: ""))_" + String(repeating: "A", count: 43)
    private static let keys: [SyncedTable: String] = [
        .dailyTargets: "firstDay", .weights: "day", .measurements: "day", .foods: "id", .recipes: "id", .diaryEntries: "id"
    ]

    struct Backup {
        fileprivate let epoch: String
        fileprivate let revision: Int
        fileprivate let lineage: [String: Int]
        fileprivate let tables: Tables
        fileprivate let applied: [String: Int]
    }

    private var epoch = UUID().wire
    private var revision = 0
    private var lineage: [String: Int] = [:]
    private var tables: Tables = [:]
    private var applied: [String: Int] = [:]
    private var hasSession = true
    private var isDeleted = false
    private(set) var refusals: [String] = []

    @discardableResult
    func reset(epoch: String?) -> TestAccount {
        self.epoch = epoch ?? self.epoch
        revision = 0
        lineage = [:]
        tables = [:]
        applied = [:]
        hasSession = true
        isDeleted = false
        return account()
    }

    @discardableResult
    func startNewEpoch(named name: String) -> TestAccount {
        lineage[epoch] = revision
        epoch = name
        hasSession = true
        return account()
    }

    func backup() -> Backup {
        Backup(epoch: epoch, revision: revision, lineage: lineage, tables: tables, applied: applied)
    }

    func restore(_ backup: Backup) {
        epoch = backup.epoch
        revision = backup.revision
        lineage = backup.lineage
        tables = backup.tables
        applied = backup.applied
        startNewEpoch(named: UUID().wire)
    }

    func signOut(token _: String) {
        hasSession = false
    }

    func deleteAccount(token _: String) {
        isDeleted = true
    }

    func write(_ change: Change) -> Bool {
        do {
            tables = try written(change)
            revision += 1
            return true
        } catch {
            return false
        }
    }

    func copy(token _: String) throws -> RawCopy {
        RawCopy(epoch: epoch, revision: revision, data: rows())
    }

    func answer(to request: SyncRequest, token: String) -> SyncAnswer {
        do {
            let body = try answer(request, token)
            return SyncAnswer(status: body == nil ? 204 : 200, body: body ?? Data(), to: request)
        } catch let refusal as Refusal {
            if let reason = refusal.reason { refusals.append(reason) }
            var body: [String: Any] = ["code": refusal.code]
            body["reason"] = refusal.reason
            body["epoch"] = refusal.epoch
            body["restoredFrom"] = refusal.restoredFrom
            let data = (try? JSONSerialization.data(withJSONObject: body)) ?? Data()
            return SyncAnswer(status: refusal.status, body: data, to: request)
        } catch {
            return .unavailable
        }
    }

    private func answer(_ request: SyncRequest, _ token: String) throws -> Data? {
        if isDeleted { throw Refusal(status: 410, code: "account_deleted") }
        if !hasSession || token != Self.token { throw Refusal(status: 401, code: "session_ended") }
        switch request {
        case let .download(asked, known):
            if let asked { try check(epoch: asked) }
            if let known, known > revision { throw Refusal(status: 409, code: "server_behind") }
            return known == revision ? nil : try encodedCopy()
        case let .change(body):
            guard let change = SentChange(.change(body)) else { throw Refusal.content("envelope") }
            try check(epoch: change.epoch)
            if let known = applied[change.id] { return try JSONEncoder().encode(["revision": known]) }
            if change.baseRevision > revision { throw Refusal(status: 409, code: "server_behind") }
            if change.baseRevision < revision { throw Refusal(status: 409, code: "stale") }
            var content = Change()
            content.inserts = change.inserts
            content.updates = change.updates
            content.deletes = change.deletes
            tables = try written(content)
            revision += restoredFrom.isEmpty ? 1 : 2
            applied[change.id] = revision
            return try JSONEncoder().encode(["revision": revision])
        case let .giveBack(body):
            guard let copy = try? JSONDecoder().decode(SentCopy.self, from: body), !copy.lineage.isEmpty else {
                throw Refusal.content("lineage")
            }
            guard Set(copy.data.keys) == Set(SyncedTable.allCases) else { throw Refusal.content("data") }
            try check(epoch: copy.epoch)
            let holdsIt = restoredFrom.contains { $0.value == 0 || copy.lineage[$0.key] ?? -1 >= $0.value }
            guard holdsIt, let newest = copy.lineage.values.max(), newest > revision else {
                throw Refusal(status: 409, code: "replace_not_allowed")
            }
            var content = Change()
            content.inserts = copy.data
            content.inserts[.recipes] = copy.data[.recipes]?.map { $0.merging(["photoId": .null]) { $1 } }
            let old = tables
            tables = [:]
            do {
                tables = try written(content)
            } catch {
                tables = old
                throw error
            }
            lineage.merge(copy.lineage) { max($0, $1) }
            revision = max(revision, lineage.values.max() ?? 0) + 1
            return try encodedCopy()
        }
    }

    private var restoredFrom: [String: Int] {
        lineage.filter { $0.value == revision }
    }

    private func check(epoch asked: String) throws {
        guard asked != epoch else { return }
        throw Refusal(status: 409, code: "epoch_changed", epoch: epoch, restoredFrom: restoredFrom)
    }

    private func account() -> TestAccount {
        TestAccount(userId: UUID(uuidString: Self.userId) ?? UUID(), token: Self.token, epoch: epoch)
    }

    private func rows() -> [SyncedTable: [WireObject]] {
        tables.mapValues { Array($0.values) }.sortedByKey()
    }

    private func encodedCopy() throws -> Data {
        let content = try JSONSerialization.jsonObject(with: JSONEncoder().encode(rows()))
        return try JSONSerialization.data(withJSONObject: [
            "epoch": epoch, "revision": revision, "lineage": lineage, "data": content
        ])
    }

    private func written(_ change: Change) throws -> Tables {
        var next = tables
        for table in [SyncedTable.diaryEntries, .recipes, .foods, .weights, .measurements, .dailyTargets] {
            for key in change.deletes[table] ?? [] {
                next[table]?[key] = nil
            }
        }
        for (table, patches) in change.updates {
            var seen: Set<String> = []
            for patch in patches {
                let key = try key(of: patch, in: table)
                guard seen.insert(key).inserted, let row = next[table]?[key] else { throw Refusal.content("missing_row") }
                try WireRules.check(patch, in: table, isWhole: false)
                next[table]?[key] = row.merging(patch) { $1 }
            }
        }
        for (table, rows) in change.inserts {
            for row in rows {
                let key = try key(of: row, in: table)
                try WireRules.check(row, in: table, isWhole: true)
                guard next[table]?[key] == nil || [.profiles, .dailyTargets, .weights, .measurements].contains(table) else {
                    throw Refusal.content("\(table)_pkey")
                }
                next[table, default: [:]][key] = row
            }
        }
        try checkRelations(next)
        return next
    }

    private func checkRelations(_ next: Tables) throws {
        let foods = next[.foods] ?? [:]
        let recipes = next[.recipes] ?? [:]
        var ingredientIDs: Set<String> = []
        for recipe in recipes.values {
            let list = recipe["ingredients"]?.list ?? []
            guard (1...40).contains(list.count) else { throw Refusal.content("recipes_ingredients_check") }
            guard recipe["photoId"] == .null else { throw Refusal.content("recipes_photo_fkey") }
            for item in list {
                guard let food = item["foodId"]?.text, foods[food] != nil else { throw Refusal.content("recipe_ingredients_food_fkey") }
                guard ingredientIDs.insert(item["id"]?.text ?? "").inserted else { throw Refusal.content("recipe_ingredients_pkey") }
            }
        }
        for entry in (next[.diaryEntries] ?? [:]).values {
            let food = entry["foodId"]?.text
            let recipe = entry["recipeId"]?.text
            guard (food == nil) != (recipe == nil) else { throw Refusal.content("diary_entries_item_check") }
            guard food.map({ foods[$0] != nil }) ?? true else { throw Refusal.content("diary_entries_food_fkey") }
            guard recipe.map({ recipes[$0] != nil }) ?? true else { throw Refusal.content("diary_entries_recipe_fkey") }
            if food != nil, let grams = entry["grams"]?.number, let kcal = entry["kcal"]?.number, kcal > grams * 100 + 1 {
                throw Refusal.content("diary_entries_density_check")
            }
        }
        for column in ["barcode", "catalogSlug"] {
            let values = foods.values.filter { $0["inLibrary"] == .bool(true) }.compactMap { $0[column]?.text }
            guard Set(values).count == values.count else { throw Refusal.content("foods_library_\(column)_key") }
        }
    }

    private func key(of row: WireObject, in table: SyncedTable) throws -> String {
        guard let column = Self.keys[table] else { return "" }
        guard let key = row[column]?.text else { throw Refusal.content("\(table)_fields") }
        return key
    }

    private enum WireRules {

        enum Kind {
            case id, flag, text, one, three, whole, day, time, ingredients, centimeters
        }

        static let columns: [SyncedTable: [String: Kind]] = [
            .foods: [
                "id": .id, "inLibrary": .flag, "name": .text, "brand": .text, "source": .text, "catalogSlug": .text,
                "hasImage": .flag, "barcode": .text, "isLiquid": .flag, "kcalPer100": .three,
                "proteinPer100": .three, "fatPer100": .three, "carbsPer100": .three, "servingG": .one, "packageG": .one,
                "lastUsedInRecipeAt": .time, "createdAt": .time
            ],
            .recipes: [
                "id": .id, "inLibrary": .flag, "name": .text, "description": .text, "photoId": .text,
                "isLiquid": .flag, "cookedWeightG": .one, "createdAt": .time, "ingredients": .ingredients,
                "isReceived": .flag, "authorName": .text
            ],
            .profiles: [
                "displayName": .text, "sex": .text, "dateOfBirth": .day, "heightCm": .one, "activity": .text, "goal": .text,
                "targetWeightKg": .one, "pacePercent": .whole, "manualKcal": .whole, "manualProteinG": .three,
                "manualFatG": .three, "manualCarbsG": .three, "calculatedForKg": .one
            ],
            .dailyTargets: ["firstDay": .day, "kcal": .whole, "proteinG": .three, "fatG": .three, "carbsG": .three],
            .weights: ["day": .day, "kg": .one],
            .measurements: [
                "day": .day, "neckCm": .centimeters, "shouldersCm": .centimeters, "chestCm": .centimeters,
                "waistCm": .centimeters, "hipsCm": .centimeters, "bicepsLeftCm": .centimeters, "bicepsRightCm": .centimeters,
                "forearmLeftCm": .centimeters, "forearmRightCm": .centimeters, "wristLeftCm": .centimeters,
                "wristRightCm": .centimeters, "thighLeftCm": .centimeters, "thighRightCm": .centimeters,
                "calfLeftCm": .centimeters, "calfRightCm": .centimeters
            ],
            .diaryEntries: [
                "id": .id, "day": .day, "meal": .text, "foodId": .id, "recipeId": .id, "grams": .one, "kcal": .three,
                "proteinG": .three, "fatG": .three, "carbsG": .three, "createdAt": .time
            ]
        ]

        static let groups: [SyncedTable: [Set<String>]] = [
            .foods: [["kcalPer100", "proteinPer100", "fatPer100", "carbsPer100"], ["catalogSlug", "hasImage"]],
            .diaryEntries: [["grams", "kcal", "proteinG", "fatG", "carbsG"], ["foodId", "recipeId"]],
            .profiles: [["goal", "targetWeightKg", "pacePercent"], ["manualKcal", "manualProteinG", "manualFatG", "manualCarbsG"]],
            .dailyTargets: [["kcal", "proteinG", "fatG", "carbsG"]]
        ]

        static func check(_ row: WireObject, in table: SyncedTable, isWhole: Bool) throws {
            let known = columns[table] ?? [:]
            let sent = Set(row.keys)
            let fields = sent.subtracting([FakeServer.keys[table] ?? ""])
            let areNamesRight = isWhole ? sent == Set(known.keys) : !fields.isEmpty && fields.isSubset(of: known.keys) && row["createdAt"] == nil
            guard areNamesRight else { throw Refusal.content("\(table)_fields") }
            for group in groups[table] ?? [] where !isWhole && !fields.isDisjoint(with: group) && !group.isSubset(of: fields) {
                throw Refusal.content("\(table)_incomplete_group")
            }
            if let name = row["name"], name.text?.trimmedNonEmpty == nil { throw Refusal.content("\(table)_name_check") }
            if table == .measurements, isWhole, fields.allSatisfy({ row[$0] == .null }) { throw Refusal.content("measurements_empty_check") }
            for (field, value) in row where value != .null {
                guard let kind = known[field], isRight(value, kind) else { throw Refusal.content("\(table)_\(field)") }
            }
        }

        private static func isRight(_ value: WireValue, _ kind: Kind) -> Bool {
            switch (kind, value) {
            case let (.id, .text(text)): UUID(uuidString: text)?.uuidString.lowercased() == text
            case (.flag, .bool), (.text, .text): true
            case let (.one, .number(number)): (number * 10).rounded() / 10 == number
            case let (.centimeters, .number(number)): (5...300).contains(number) && isRight(value, .one)
            case let (.three, .number(number)): (number * 1000).rounded() / 1000 == number
            case let (.whole, .number(number)): number.rounded() == number
            case let (.day, .text(text)): CalendarDay(iso: text) != nil
            case let (.time, .text(text)): text.wholeMatch(of: #/\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}Z/#) != nil
            case let (.ingredients, .list(items)):
                items.allSatisfy { item in
                    Set(item.keys) == ["id", "foodId", "grams"]
                        && isRight(item["id"] ?? .null, .id) && isRight(item["foodId"] ?? .null, .id) && isRight(item["grams"] ?? .null, .one)
                }
            default: false
            }
        }
    }
}

private extension WireValue {

    var number: Double? {
        guard case let .number(value) = self else { return nil }
        return value
    }
}
