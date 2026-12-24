import CaloriestStore
import Foundation
import OSLog

protocol FoodRepositoryProtocol {

    func findByBarcode(_ barcode: String, uid: String) async throws -> Food?

    @discardableResult
    func saveCustomFood(_ food: Food, uid: String) async throws -> String

    func applyIdentityEdit(
        foodIdPath: String,
        name: String,
        brand: String?,
        uid: String
    ) async throws

    func updateProduct(foodIdPath: String, to edit: ProductEdit, updatesPastEntries: Bool, uid: String) async throws

    func fetchFood(foodIdPath: String, uid: String) async throws -> Food?

    func updateDefaultServing(foodIdPath: String, grams: Double?, uid: String) async throws

    func deleteFood(foodId: String, uid: String) async throws

    @discardableResult
    func commitCart(items: [CartCommitItem], uid: String) async throws -> CartCommitOutcome
}

nonisolated struct CartCommitItem {

    enum Kind {
        case ownLibraryFood(foodId: String)
        case remoteFood(slug: String, barcode: String?, source: FoodSource)
        case dish(dishId: String)
    }

    var kind: Kind
    var meal: Meal
    var day: String
    var grams: Double
    var cachedMacros: CachedMacros
    var per100g: CachedMacros
    var name: String
    var brand: String?
    var isLiquid: Bool
    var emoji: String?
    var imageURL: String?
    var defaultServingG: Double?
    var packageG: Double?
}

nonisolated struct CartCommitOutcome {

    var reusedFoodIdPaths: [Int: String] = [:]
}

struct FoodRepository: FoodRepositoryProtocol {
    nonisolated static let logger: Logger = .caloriest(.repositoryFood)

    let data: LocalData

    nonisolated init(data: LocalData = .shared) {
        self.data = data
    }

    func findByBarcode(_ barcode: String, uid: String) async throws -> Food? {
        try await data.store.read(.libraryProduct(barcode: barcode)).map(Food.init)
    }

    @discardableResult
    func saveCustomFood(_ food: Food, uid: String) async throws -> String {
        let product = food.newProduct
        let id = try await data.write(.product) { try await $0.saveProduct(product) }
        Self.logger.notice("[Food] saveCustomFood success: foodId=\(id, privacy: .private)")
        return RowID.text(id)
    }

    func applyIdentityEdit(
        foodIdPath: String,
        name: String,
        brand: String?,
        uid: String
    ) async throws {
        guard let id = RowID.uuid(foodIdPath) else { return }
        try await data.write(.product) { try await $0.renameProduct(id, name: name, brand: brand) }
    }

    func updateProduct(foodIdPath: String, to edit: ProductEdit, updatesPastEntries: Bool, uid: String) async throws {
        guard let id = RowID.uuid(foodIdPath) else { return }
        let correction = CaloriestStore.ProductEdit(
            name: edit.name,
            brand: edit.brand,
            isLiquid: edit.isLiquid,
            per100: edit.per100g.nutrition,
            servingG: edit.defaultServingG.flatMap { $0 > 0 ? $0 : nil }
        )
        try await data.write(.product) { store in
            try await store.correctProduct(id, to: correction, updatesPastEntries: updatesPastEntries)
        }
    }

    func fetchFood(foodIdPath: String, uid: String) async throws -> Food? {
        guard let id = RowID.uuid(foodIdPath), let row = try await data.store.read(.product(id)), row.inLibrary else {
            return nil
        }
        return Food(row)
    }

    func updateDefaultServing(foodIdPath: String, grams: Double?, uid: String) async throws {
        guard let id = RowID.uuid(foodIdPath) else { return }
        let serving = grams.flatMap { $0 > 0 ? $0 : nil }
        do {
            try await data.write(.product) { try await $0.setServing(of: id, grams: serving) }
        } catch StoreError.missingRow {
            Self.logger.info("[Food] updateDefaultServing skipped: the product is gone")
        }
    }

    func deleteFood(foodId: String, uid: String) async throws {
        guard let id = RowID.uuid(foodId) else { return }
        try await data.write(.product) { try await $0.removeProduct(id) }
    }

    @discardableResult
    func commitCart(items: [CartCommitItem], uid: String) async throws -> CartCommitOutcome {
        var outcome = CartCommitOutcome()
        var lines: [(meal: Meal, day: String, line: CartLine)] = []
        for (index, item) in items.enumerated() {
            guard let cartItem = try await cartItem(for: item, index: index, outcome: &outcome) else { continue }
            lines.append((item.meal, item.day, CartLine(item: cartItem, grams: item.grams, nutrition: item.cachedMacros.nutrition)))
        }
        var start = 0
        while start < lines.count {
            let first = lines[start]
            let end = lines[start...].firstIndex { $0.meal != first.meal || $0.day != first.day } ?? lines.count
            let batch = lines[start..<end].map(\.line)
            if let day = CalendarDay(iso: first.day) {
                try await data.write(.diary) { try await $0.commitCart(batch, to: first.meal.row, on: day.row) }
            }
            start = end
        }
        return outcome
    }

    private func cartItem(
        for item: CartCommitItem,
        index: Int,
        outcome: inout CartCommitOutcome
    ) async throws -> CartLine.Item? {
        switch item.kind {
        case let .ownLibraryFood(foodId):
            return RowID.uuid(foodId).map(CartLine.Item.product)
        case let .dish(dishId):
            return RowID.uuid(dishId).map(CartLine.Item.recipe)
        case let .remoteFood(slug, barcode, source):
            if let own = try await ownProduct(barcode: barcode, slug: slug) {
                outcome.reusedFoodIdPaths[index] = RowID.text(own)
                return .product(own)
            }
            return .newProduct(NewProduct(
                name: item.name,
                brand: item.brand,
                source: source,
                slug: slug,
                imageURL: item.imageURL,
                emoji: item.emoji,
                barcode: barcode,
                isLiquid: item.isLiquid,
                per100g: item.per100g,
                servingG: item.defaultServingG,
                packageG: item.packageG
            ))
        }
    }

    private func ownProduct(barcode: String?, slug: String) async throws -> UUID? {
        if let barcode, let own = try await data.store.read(.libraryProduct(barcode: barcode)) {
            return own.id
        }
        guard let slug = slug.trimmedNonEmpty else { return nil }
        return try await data.store.read(.libraryProduct(slug: slug))?.id
    }
}
