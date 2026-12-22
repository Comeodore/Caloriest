@preconcurrency import FirebaseFirestore
import Foundation
import OSLog

protocol IngredientRepositoryProtocol {

    func findByBarcode(_ barcode: String, uid: String) async throws -> Ingredient?

    @discardableResult
    func upsert(_ ingredient: Ingredient, matching existing: [Ingredient], uid: String) async throws -> Ingredient
}

struct IngredientRepository: IngredientRepositoryProtocol {

    nonisolated static let logger: Logger = .caloriest(.repositoryIngredient)

    nonisolated(unsafe) let db: Firestore
    let outbox: WriteOutbox

    nonisolated init(db: Firestore = Firestore.firestore(), outbox: WriteOutbox = .live) {
        self.db = db
        self.outbox = outbox
    }

    func recentsQuery(uid: String, limit: Int = 50) -> Query {
        FirestorePaths.ingredients(db, uid)
            .order(by: "lastUsedAt", descending: true)
            .limit(to: limit)
    }

    @discardableResult
    func upsert(_ ingredient: Ingredient, matching existing: [Ingredient], uid: String) async throws -> Ingredient {
        var match = existing.first { $0.identity.matches(ingredient.identity) }
        if match == nil {
            match = await findAcrossFullHistory(ingredient.identity, uid: uid)
        }
        if let match, let matchId = match.id {
            var payload: [String: Any] = [
                "per100g": ingredient.per100g.firestoreMap,
                "lastUsedAt": FieldValue.serverTimestamp(),
                "updatedAt": FieldValue.serverTimestamp()
            ]
            if let emoji = ingredient.emoji {
                payload["emoji"] = emoji
            }
            if let imageURL = ingredient.imageURL?.trimmedNonEmpty {
                payload["imageURL"] = imageURL
            }
            if let isLiquid = ingredient.isLiquid {
                payload["isLiquid"] = isLiquid
            }
            if match.barcode == nil, let barcode = ingredient.barcode?.trimmedNonEmpty {
                payload["barcode"] = barcode
            }
            FirestorePaths.ingredients(db, uid).document(matchId)
                .updateData(payload, completion: outbox.receipt(.recipe, "upsertIngredient", ignoring: .notFound))
            var merged = match
            merged.per100g = ingredient.per100g
            merged.emoji = ingredient.emoji ?? match.emoji
            merged.imageURL = ingredient.imageURL ?? match.imageURL
            merged.isLiquid = ingredient.isLiquid ?? match.isLiquid
            merged.barcode = match.barcode ?? ingredient.barcode
            return merged
        }
        let ref = FirestorePaths.ingredients(db, uid).document()
        var created = ingredient
        created.id = ref.documentID
        try ref.setData(from: created, completion: outbox.receipt(.recipe, "createIngredient"))
        return created
    }

    private func findAcrossFullHistory(_ identity: IngredientIdentity, uid: String) async -> Ingredient? {
        await FirestorePaths.ingredients(db, uid).cachedDocuments()
            .readable(as: Ingredient.self)
            .first { $0.identity.matches(identity) }
    }

    func findByBarcode(_ barcode: String, uid: String) async throws -> Ingredient? {
        do {
            return try await FirestorePaths.ingredients(db, uid)
                .whereField("barcode", isEqualTo: barcode)
                .firstDoc(as: Ingredient.self)
        } catch {
            Self.logger
                .error(
                    "[Ingredient] findByBarcode failed barcode=\(barcode, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                )
            throw error
        }
    }
}
