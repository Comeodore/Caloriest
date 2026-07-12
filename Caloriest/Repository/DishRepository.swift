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

    func deleteDish(id: String, uid: String) async throws

    func importDishes(_ dishes: [Dish], existing: [Dish], uid: String) async throws -> Int
}

struct DishRepository: DishRepositoryProtocol {

    nonisolated static let logger: Logger = .caloriest(.repositoryDish)

    nonisolated(unsafe) let db: Firestore

    nonisolated init(db: Firestore = Firestore.firestore()) {
        self.db = db
    }

    func dishesQuery(uid: String) -> Query {
        FirestorePaths.dishes(db, uid)
            .order(by: "name")
    }

    func observeReadiness(uid: String) -> AsyncStream<ReadinessSnapshot> {
        QueryReadiness.observe(dishesQuery(uid: uid), label: "Dish", uid: uid, logger: Self.logger)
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

        Self.logger
            .info(
                "[Dish] saveDish.batch.commit start: uid=\(uid, privacy: .private) dishId=\(dishRef.documentID, privacy: .private) ingredients=\(dish.ingredients.count, privacy: .public) cooked=\(dish.cookedWeightG != nil, privacy: .public)"
            )
        let fullHistory = await unionWithFullHistory(history, uid: uid)
        let batch = db.batch()
        do {
            try batch.setData(from: dishCopy, forDocument: dishRef, merge: false)

            var createdCount = 0
            var updatedCount = 0
            for ingredient in dish.ingredients {
                let match = fullHistory.first { ingredient.identity.matches($0.identity) }
                if let match, let matchId = match.id {
                    let ref = FirestorePaths.ingredients(db, uid).document(matchId)
                    batch.updateData(Self.historyRefreshPayload(from: ingredient), forDocument: ref)
                    updatedCount += 1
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
                    createdCount += 1
                }
            }

            try await batch.commit()
            Self.logger
                .notice(
                    "[Dish] saveDish.batch.commit success: dishId=\(dishRef.documentID, privacy: .private) historyCreated=\(createdCount, privacy: .public) historyUpdated=\(updatedCount, privacy: .public)"
                )
            return dishRef.documentID
        } catch {
            Self.logger
                .error(
                    "[Dish] saveDish.batch.commit failed: dishId=\(dishRef.documentID, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                )
            throw error
        }
    }

    func deleteDish(id: String, uid: String) async throws {
        Self.logger.info("[Dish] deleteDish start: uid=\(uid, privacy: .private) dishId=\(id, privacy: .private)")
        do {
            try await FirestorePaths.dishes(db, uid).document(id).delete()
            Self.logger.notice("[Dish] deleteDish success: dishId=\(id, privacy: .private)")
        } catch {
            Self.logger
                .error(
                    "[Dish] deleteDish failed: dishId=\(id, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                )
            throw error
        }
    }

    func importDishes(_ dishes: [Dish], existing: [Dish], uid: String) async throws -> Int {
        Self.logger
            .info(
                "[Dish] importDishes start: uid=\(uid, privacy: .private) incoming=\(dishes.count, privacy: .public) existing=\(existing.count, privacy: .public)"
            )

        var takenNames = Set(existing.map { Self.normalizedName($0.name) })
        var toImport: [Dish] = []
        for dish in dishes {
            let key = Self.normalizedName(dish.name)
            guard !takenNames.contains(key) else { continue }
            takenNames.insert(key)
            toImport.append(dish)
        }

        let skipped = dishes.count - toImport.count
        Self.logger.info("[Dish] importDishes deduped: skipped=\(skipped, privacy: .public) writing=\(toImport.count, privacy: .public)")

        guard !toImport.isEmpty else {
            Self.logger.notice("[Dish] importDishes success: written=0 (all deduped)")
            return 0
        }

        let collection = FirestorePaths.dishes(db, uid)
        do {
            for chunkStart in stride(from: 0, to: toImport.count, by: Self.maxImportDishesPerBatch) {
                let chunkEnd = min(chunkStart + Self.maxImportDishesPerBatch, toImport.count)
                let batch = db.batch()
                for index in chunkStart..<chunkEnd {
                    let ref = collection.document()
                    var copy = toImport[index]
                    copy.id = ref.documentID
                    copy.createdAt = nil
                    copy.updatedAt = nil
                    try batch.setData(from: copy, forDocument: ref, merge: false)
                }
                try await batch.commit()
                Self.logger
                    .info(
                        "[Dish] importDishes chunk committed range=\(chunkStart, privacy: .public)..<\(chunkEnd, privacy: .public)"
                    )
            }
            Self.logger.notice("[Dish] importDishes success: written=\(toImport.count, privacy: .public)")
            return toImport.count
        } catch {
            Self.logger
                .error("[Dish] importDishes failed: msg=\(error.localizedDescription, privacy: .public)")
            throw error
        }
    }

    private func unionWithFullHistory(_ history: [Ingredient], uid: String) async -> [Ingredient] {
        guard let snap = try? await FirestorePaths.ingredients(db, uid).getDocuments() else {
            Self.logger.warning("[Dish] saveDish fullHistorySweep unavailable — matching against the passed window only")
            return history
        }
        var seen = Set(history.compactMap(\.id))
        var union = history
        for doc in snap.documents where !seen.contains(doc.documentID) {
            guard let ingredient = try? doc.data(as: Ingredient.self) else { continue }
            seen.insert(doc.documentID)
            union.append(ingredient)
        }
        Self.logger
            .info(
                "[Dish] saveDish fullHistorySweep window=\(history.count, privacy: .public) union=\(union.count, privacy: .public)"
            )
        return union
    }

    private static let maxImportDishesPerBatch = 225

    private static func normalizedName(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private static func historyRefreshPayload(from ingredient: DishIngredient) -> [String: Any] {
        var payload: [String: Any] = [
            "per100g": [
                "kcal": ingredient.per100g.kcal,
                "p": ingredient.per100g.p,
                "f": ingredient.per100g.f,
                "c": ingredient.per100g.c
            ],
            "lastUsedAt": FieldValue.serverTimestamp(),
            "updatedAt": FieldValue.serverTimestamp()
        ]
        if let emoji = ingredient.emoji {
            payload["emoji"] = emoji
        }
        if let imageURL = ingredient.imageURL {
            payload["imageURL"] = imageURL
        }
        if let isLiquid = ingredient.isLiquid {
            payload["isLiquid"] = isLiquid
        }
        return payload
    }
}
