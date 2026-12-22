@preconcurrency import FirebaseFirestore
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

    nonisolated(unsafe) let db: Firestore
    let outbox: WriteOutbox
    let images: RecipeImageRepositoryProtocol

    nonisolated init(
        db: Firestore = Firestore.firestore(),
        outbox: WriteOutbox = .live,
        images: RecipeImageRepositoryProtocol = RepositoryFactory.recipeImageRepository()
    ) {
        self.db = db
        self.outbox = outbox
        self.images = images
    }

    func dishesQuery(uid: String) -> Query {
        FirestorePaths.dishes(db, uid)
            .order(by: "name")
    }

    @discardableResult
    func saveDishUpsertingIngredients(
        dish: Dish,
        history: [Ingredient],
        uid: String
    ) async throws -> String {
        let collection = FirestorePaths.dishes(db, uid)
        let dishRef = dish.id.map { collection.document($0) } ?? collection.document()
        var dishCopy = dish
        dishCopy.id = dishRef.documentID

        var knownIds: [String?] = []
        for ingredient in dish.ingredients {
            await knownIds.append(knownIngredientId(of: ingredient, history: history, uid: uid))
        }
        let batch = db.batch()
        try batch.setData(from: dishCopy, forDocument: dishRef, merge: false)

        for (ingredient, knownId) in zip(dish.ingredients, knownIds) {
            if let knownId {
                let ref = FirestorePaths.ingredients(db, uid).document(knownId)
                batch.updateData(
                    ["lastUsedAt": FieldValue.serverTimestamp(), "updatedAt": FieldValue.serverTimestamp()],
                    forDocument: ref
                )
            } else {
                guard let source = ingredient.source else {
                    Self.logger
                        .warning("[Dish] saveDish history-doc skipped: missing source name=\(ingredient.name, privacy: .public)")
                    continue
                }
                let ref = FirestorePaths.ingredients(db, uid).document()
                let historyDoc = Ingredient(
                    id: ref.documentID,
                    name: ingredient.name,
                    brand: ingredient.brand,
                    barcode: nil,
                    per100g: ingredient.per100g,
                    isLiquid: ingredient.isLiquid,
                    emoji: ingredient.emoji,
                    imageURL: ingredient.imageURL,
                    source: source,
                    lastUsedAt: nil,
                    createdAt: nil,
                    updatedAt: nil
                )
                try batch.setData(from: historyDoc, forDocument: ref, merge: false)
            }
        }

        batch.commit(completion: outbox.receipt(.recipe, "saveDish"))
        return dishRef.documentID
    }

    func deleteDish(id: String, uid: String, acknowledged: @escaping @Sendable () -> Void) async throws {
        let ref = FirestorePaths.dishes(db, uid).document(id)
        ref.delete(completion: outbox.receipt(.recipe, "deleteDish", acknowledged: acknowledged))
        await ref.awaitLocalWrite()
    }

    func isDeleted(dishId: String, uid: String) async -> Bool {
        let recipe = FirestorePaths.dishes(db, uid).document(dishId)
        guard let answer = try? await recipe.getDocument(source: .cache) else { return false }
        return !answer.exists
    }

    func isPhotoInUse(id: String, uid: String) async -> Bool {
        guard !db.isClosed else { return true }
        return await FirestorePaths.dishes(db, uid).cachedDocuments().contains { recipe in
            RecipeImageURL.id(from: recipe.get("imageURL") as? String) == id
        }
    }

    func importDishes(_ dishes: [Dish], uid: String) async throws -> Int {
        let collection = FirestorePaths.dishes(db, uid)
        var known = await Set(collection.cachedDocuments().readable(as: Dish.self).map { $0.content })
        let recipes = dishes
            .filter { known.insert($0.content).inserted }
            .map { dish in
                var copy = dish
                copy.id = collection.document().documentID
                copy.createdAt = nil
                copy.updatedAt = nil
                return copy
            }

        let batches = try stride(from: 0, to: recipes.count, by: Self.maxImportDishesPerBatch).map { start in
            let batch = db.batch()
            for recipe in recipes[start..<min(start + Self.maxImportDishesPerBatch, recipes.count)] {
                guard let id = recipe.id else { continue }
                try batch.setData(from: recipe, forDocument: collection.document(id), merge: false)
            }
            return batch
        }
        for batch in batches {
            batch.commit(completion: outbox.receipt(.recipe, "importDishes"))
        }
        copySharedPhotos(of: recipes, uid: uid)
        return recipes.count
    }

    private func copySharedPhotos(of recipes: [Dish], uid: String) {
        Task {
            for recipe in recipes {
                guard let id = recipe.id, let sharedURL = recipe.imageURL,
                      let sharedId = RecipeImageURL.id(from: sharedURL),
                      let copy = try? await images.copy(id: sharedId) else { continue }
                await usePhoto(copy, insteadOf: sharedURL, in: FirestorePaths.dishes(db, uid).document(id))
            }
        }
    }

    private func usePhoto(_ copy: UploadedRecipeImage, insteadOf sharedURL: String, in recipe: DocumentReference) async {
        guard !db.isClosed else { return }
        guard await recipe.cachedDocument()?.get("imageURL") as? String == sharedURL else {
            await images.delete(id: copy.id)
            return
        }
        guard !db.isClosed else { return }
        recipe.updateData(
            ["imageURL": copy.url],
            completion: outbox.receipt(.recipe, "importedPhoto", ignoring: .notFound)
        )
    }

    private func knownIngredientId(of ingredient: DishIngredient, history: [Ingredient], uid: String) async -> String? {
        let collection = FirestorePaths.ingredients(db, uid)
        if let linkedId = ingredient.ingredientId?.split(separator: "/").last.map(String.init),
           await collection.document(linkedId).cachedDocument() != nil {
            return linkedId
        }
        if let recent = history.first(where: { ingredient.identity.matches($0.identity) })?.id {
            return recent
        }
        return await collection.whereField("name", isEqualTo: ingredient.name).cachedDocuments()
            .readable(as: Ingredient.self)
            .first { ingredient.identity.matches($0.identity) }?
            .id
    }

    private static let maxImportDishesPerBatch = 225
}
