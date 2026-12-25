import Foundation
import GRDB

public nonisolated struct RecipeDraft: Sendable {

    public struct Ingredient: Sendable {

        public enum Item: Sendable {
            case product(UUID)
            case newProduct(NewProduct)
        }

        public var id: UUID?
        public var item: Item
        public var grams: Double

        public init(id: UUID? = nil, item: Item, grams: Double) {
            self.id = id
            self.item = item
            self.grams = grams
        }
    }

    public var id: UUID?
    public var name: String
    public var description: String?
    public var emoji: String?
    public var photoId: String?
    public var isLiquid: Bool
    public var cookedWeightG: Double?
    public var ingredients: [Ingredient]

    public init(
        id: UUID? = nil,
        name: String,
        description: String? = nil,
        emoji: String? = nil,
        photoId: String? = nil,
        isLiquid: Bool = false,
        cookedWeightG: Double? = nil,
        ingredients: [Ingredient]
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.emoji = emoji
        self.photoId = photoId
        self.isLiquid = isLiquid
        self.cookedWeightG = cookedWeightG
        self.ingredients = ingredients
    }
}

public nonisolated extension Store {

    @discardableResult
    func saveRecipe(_ draft: RecipeDraft) async throws -> UUID {
        try await perform(.recipe) { change in
            let old = try draft.id.map { try change.existing(Recipe.self, $0) }
            let storedIDs = Set(old?.ingredients.map(\.id) ?? [])
            var added: [NewProduct: UUID] = [:]
            var used: Set<UUID> = []
            var ingredients: [Recipe.Ingredient] = []
            for ingredient in draft.ingredients {
                let foodId = switch ingredient.item {
                case let .product(id): id
                case let .newProduct(product): try change.ingredientProduct(for: product, added: &added)
                }
                let id = ingredient.id.flatMap { storedIDs.contains($0) ? $0 : nil } ?? change.newID()
                ingredients.append(Recipe.Ingredient(id: id, foodId: foodId, grams: ingredient.grams))
                if !added.values.contains(foodId), used.insert(foodId).inserted {
                    var food = try change.existing(Food.self, foodId)
                    food.lastUsedInRecipeAt = change.now
                    try change.save(food)
                }
            }
            let recipe = Recipe(
                id: old?.id ?? change.newID(),
                inLibrary: true,
                name: draft.name,
                description: draft.description?.trimmedNonEmpty,
                emoji: old == nil ? draft.emoji : old?.emoji,
                photoId: draft.photoId,
                isLiquid: draft.isLiquid,
                cookedWeightG: draft.cookedWeightG,
                createdAt: old?.createdAt ?? change.now,
                ingredients: ingredients
            )
            try change.save(recipe)
            return recipe.id
        }
    }

    @discardableResult
    func rememberIngredient(_ product: NewProduct) async throws -> UUID {
        try await perform(.recipe) { change in
            var added: [NewProduct: UUID] = [:]
            let id = try change.ingredientProduct(for: product, added: &added)
            guard added.isEmpty else { return id }
            var food = try change.existing(Food.self, id)
            food.lastUsedInRecipeAt = change.now
            try change.save(food)
            return id
        }
    }

    func setPhoto(of id: UUID, to photoId: String, insteadOf shown: String?) async throws -> Bool {
        try await perform(.recipe) { change in
            guard var recipe: Recipe = try LocalRows.find(id, in: change.db), recipe.inLibrary, recipe.photoId == shown else {
                return false
            }
            recipe.photoId = photoId
            try change.save(recipe)
            return true
        }
    }

    func removeRecipe(_ id: UUID) async throws {
        try await perform(.recipe) { change in
            var recipe = try change.existing(Recipe.self, id)
            guard try Bool.fetchOne(
                change.db,
                sql: "SELECT EXISTS (SELECT 1 FROM diaryEntries WHERE recipeId = ?)",
                arguments: [id]
            ) == true else {
                change.delete(Recipe.self, id)
                return
            }
            recipe.inLibrary = false
            recipe.photoId = nil
            try change.save(recipe)
        }
    }
}

private nonisolated extension ChangeBuilder {

    mutating func ingredientProduct(for product: NewProduct, added: inout [NewProduct: UUID]) throws -> UUID {
        if let known = added[product] { return known }
        if let same = try knownProduct(sameAs: product) { return same }
        var food = product.food(id: newID(), inLibrary: false, createdAt: now)
        food.lastUsedInRecipeAt = now
        try save(food)
        added[product] = food.id
        return food.id
    }

    private func knownProduct(sameAs product: NewProduct) throws -> UUID? {
        let wanted = product.food(id: UUID(), inLibrary: false, createdAt: now).rounded()
        return try Food.fetchAll(
            db,
            sql: "SELECT * FROM foods WHERE kcalPer100 = ? AND isLiquid = ? ORDER BY inLibrary DESC, createdAt DESC, id",
            arguments: [wanted.kcalPer100, wanted.isLiquid]
        )
        .first { known in
            guard known.per100 == wanted.per100 else { return false }
            if let barcode = known.barcode, let other = wanted.barcode { return barcode == other }
            if let slug = known.catalogSlug, let other = wanted.catalogSlug { return slug == other }
            return ProductIdentity.key(name: known.name, brand: known.brand)
                == ProductIdentity.key(name: wanted.name, brand: wanted.brand)
        }?
        .id
    }
}
