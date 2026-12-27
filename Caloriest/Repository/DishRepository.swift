import CaloriestStore
import Foundation

protocol DishRepositoryProtocol {

    @discardableResult
    func saveDishUpsertingIngredients(
        dish: Dish,
        history: [Ingredient],
        uid: String
    ) async throws -> String

    func deleteDish(id: String, uid: String, acknowledged: @escaping @Sendable () -> Void) async throws

    func canBeEdited(dishId: String, uid: String) async -> Bool

    func isPhotoInUse(id: String, uid: String) async -> Bool
}

struct DishRepository: DishRepositoryProtocol {
    let data: LocalData

    nonisolated init(data: LocalData = .shared) {
        self.data = data
    }

    @discardableResult
    func saveDishUpsertingIngredients(
        dish: Dish,
        history: [Ingredient],
        uid: String
    ) async throws -> String {
        let draft = try await draft(of: dish)
        let id = try await data.write(.recipe) { try await $0.saveRecipe(draft) }
        return RowID.text(id)
    }

    func deleteDish(id: String, uid: String, acknowledged: @escaping @Sendable () -> Void) async throws {
        guard let id = RowID.uuid(id) else { return }
        try await data.store.removeRecipe(id)
        Task { @MainActor in
            guard let report = await SyncScheduler.shared.send(), report.stop == .finished,
                  !report.undone.contains(.recipe) else { return }
            acknowledged()
        }
    }

    func canBeEdited(dishId: String, uid: String) async -> Bool {
        guard let id = RowID.uuid(dishId), let card = try? await data.store.read(.recipe(id)) else { return false }
        return card.recipe.inLibrary && !card.recipe.isReceived
    }

    func isPhotoInUse(id: String, uid: String) async -> Bool {
        await (try? data.store.read(.isPhotoInUse(id))) ?? true
    }

    private func draft(of dish: Dish) async throws -> RecipeDraft {
        var known: UUID?
        if let id = RowID.uuid(dish.id), try await data.store.read(.recipe(id)) != nil {
            known = id
        }
        var ingredients: [RecipeDraft.Ingredient] = []
        for ingredient in dish.ingredients {
            var item = RecipeDraft.Ingredient.Item.newProduct(ingredient.newProduct)
            if let id = RowID.uuid(ingredient.ingredientId), let row = try await data.store.read(.product(id)),
               ingredient.isSame(as: row) {
                item = .product(id)
            }
            ingredients.append(RecipeDraft.Ingredient(item: item, grams: ingredient.grams))
        }
        return RecipeDraft(
            id: known,
            name: dish.name,
            description: dish.descriptionText,
            photoId: RecipeImageURL.id(from: dish.imageURL),
            isLiquid: dish.isLiquid ?? false,
            cookedWeightG: dish.cookedWeightG,
            ingredients: ingredients
        )
    }
}
