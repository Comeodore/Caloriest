import CaloriestStore
import Foundation
import OSLog

protocol DishRepositoryProtocol {

    @discardableResult
    func saveDishUpsertingIngredients(
        dish: Dish,
        history: [Ingredient],
        uid: String
    ) async throws -> String

    func deleteDish(id: String, uid: String, acknowledged: @escaping @Sendable () -> Void) async throws

    func importDishes(_ dishes: [Dish], uid: String) async throws -> Int

    func isDeleted(dishId: String, uid: String) async -> Bool

    func isPhotoInUse(id: String, uid: String) async -> Bool
}

struct DishRepository: DishRepositoryProtocol {
    nonisolated static let logger: Logger = .caloriest(.repositoryDish)

    let data: LocalData
    let images: RecipeImageRepositoryProtocol

    nonisolated init(
        data: LocalData = .shared,
        images: RecipeImageRepositoryProtocol = RepositoryFactory.recipeImageRepository()
    ) {
        self.data = data
        self.images = images
    }

    @discardableResult
    func saveDishUpsertingIngredients(
        dish: Dish,
        history: [Ingredient],
        uid: String
    ) async throws -> String {
        let draft = try await draft(of: dish, keepingPhoto: true)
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

    func isDeleted(dishId: String, uid: String) async -> Bool {
        guard let id = RowID.uuid(dishId), let card = try? await data.store.read(.recipe(id)) else { return true }
        return !card.recipe.inLibrary
    }

    func isPhotoInUse(id: String, uid: String) async -> Bool {
        await (try? data.store.read(.isPhotoInUse(id))) ?? true
    }

    func importDishes(_ dishes: [Dish], uid: String) async throws -> Int {
        var known = await Set(data.value(.recipes).map(\.content))
        var imported: [(id: UUID, sharedPhoto: String?)] = []
        for dish in dishes where known.insert(dish.content).inserted {
            var copy = dish
            copy.id = nil
            let draft = try await draft(of: copy, keepingPhoto: false)
            let id = try await data.write(.recipe) { try await $0.saveRecipe(draft) }
            imported.append((id, RecipeImageURL.id(from: dish.imageURL)))
        }
        copySharedPhotos(of: imported)
        return imported.count
    }

    private func copySharedPhotos(of recipes: [(id: UUID, sharedPhoto: String?)]) {
        Task {
            for recipe in recipes {
                guard let shared = recipe.sharedPhoto, let copy = try? await images.copy(id: shared) else { continue }
                let isShown = try? await data.write(.recipe) { store in
                    try await store.setPhoto(of: recipe.id, to: copy.id, insteadOf: nil)
                }
                if isShown != true {
                    await images.delete(id: copy.id)
                }
            }
        }
    }

    private func draft(of dish: Dish, keepingPhoto: Bool) async throws -> RecipeDraft {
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
            emoji: dish.emoji,
            photoId: keepingPhoto ? RecipeImageURL.id(from: dish.imageURL) : nil,
            isLiquid: dish.isLiquid ?? false,
            cookedWeightG: dish.cookedWeightG,
            ingredients: ingredients
        )
    }
}
