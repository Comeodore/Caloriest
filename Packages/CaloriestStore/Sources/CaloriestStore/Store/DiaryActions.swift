import Foundation

public nonisolated struct CartLine: Sendable {

    public enum Item: Sendable {
        case product(UUID)
        case newProduct(NewProduct)
        case recipe(UUID)
    }

    public var item: Item
    public var grams: Double
    public var nutrition: Nutrition

    public init(item: Item, grams: Double, nutrition: Nutrition) {
        self.item = item
        self.grams = grams
        self.nutrition = nutrition
    }
}

public nonisolated extension Store {

    @discardableResult
    func commitCart(_ lines: [CartLine], to meal: Meal, on day: CalendarDay) async throws -> [UUID] {
        try await perform(.diary) { change in
            var added: [NewProduct: UUID] = [:]
            return try lines.map { line in
                let foodId: UUID? = switch line.item {
                case let .product(id): id
                case let .newProduct(product): try change.ownProduct(for: product, added: &added)
                case .recipe: nil
                }
                let recipeId: UUID? = if case let .recipe(id) = line.item { id } else { nil }
                let entry = DiaryEntry(
                    id: change.newID(),
                    day: day,
                    meal: meal,
                    foodId: foodId,
                    recipeId: recipeId,
                    grams: line.grams,
                    kcal: line.nutrition.kcal,
                    proteinG: line.nutrition.macros?.protein,
                    fatG: line.nutrition.macros?.fat,
                    carbsG: line.nutrition.macros?.carbs,
                    createdAt: change.now
                )
                try change.save(entry)
                return entry.id
            }
        }
    }

    func editEntry(_ id: UUID, meal: Meal, grams: Double, nutrition: Nutrition, newName: ItemName? = nil) async throws {
        try await perform(.diary) { change in
            var entry = try change.existing(DiaryEntry.self, id)
            entry.meal = meal
            entry.grams = grams
            entry.nutrition = nutrition
            try change.save(entry)
            guard let newName else { return }
            if let foodId = entry.foodId { try change.renameProduct(foodId, to: newName) }
            if let recipeId = entry.recipeId { try change.renameRecipe(recipeId, to: newName.name) }
        }
    }

    func deleteEntry(_ id: UUID) async throws {
        try await perform(.diary) { change in
            guard try LocalRows.find(id, in: change.db) as DiaryEntry? != nil else { return }
            change.delete(DiaryEntry.self, id)
        }
    }
}

public nonisolated struct ItemName: Sendable {

    public var name: String
    public var brand: String?

    public init(name: String, brand: String?) {
        self.name = name
        self.brand = brand
    }
}

private nonisolated extension ChangeBuilder {

    mutating func renameProduct(_ id: UUID, to new: ItemName) throws {
        var food = try existing(Food.self, id)
        food.name = new.name
        food.brand = new.brand?.trimmedNonEmpty
        try save(food)
    }

    mutating func renameRecipe(_ id: UUID, to name: String) throws {
        var recipe = try existing(Recipe.self, id)
        guard !recipe.isReceived else { throw StoreError.receivedRecipe }
        recipe.name = name
        try save(recipe)
    }

    mutating func ownProduct(for product: NewProduct, added: inout [NewProduct: UUID]) throws -> UUID {
        if let own = try LibraryLookup.product(barcode: product.barcode, slug: product.catalogSlug, in: db) {
            return own.id
        }
        let same = added.first { known, _ in
            known == product
                || known.barcode != nil && known.barcode == product.barcode
                || known.catalogSlug != nil && known.catalogSlug == product.catalogSlug
        }
        if let same { return same.value }
        let food = product.food(id: newID(), inLibrary: true, createdAt: now)
        try save(food)
        added[product] = food.id
        return food.id
    }
}
