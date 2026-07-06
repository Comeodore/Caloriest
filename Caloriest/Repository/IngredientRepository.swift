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

    nonisolated init(db: Firestore = Firestore.firestore()) {
        self.db = db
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
            match = try? await findAcrossFullHistory(ingredient.identity, uid: uid)
        }
        if let match, let matchId = match.id {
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
            if let imageURL = ingredient.imageURL?.trimmedNonEmpty {
                payload["imageURL"] = imageURL
            }
            if let isLiquid = ingredient.isLiquid {
                payload["isLiquid"] = isLiquid
            }
            if match.barcode == nil, let barcode = ingredient.barcode?.trimmedNonEmpty {
                payload["barcode"] = barcode
            }
            FirestorePaths.ingredients(db, uid).document(matchId).updateData(payload) { error in
                if let error {
                    Self.logger
                        .error(
                            "[Ingredient] upsert touch rejected ingredientId=\(matchId, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                        )
                }
            }
            Self.logger
                .info(
                    "[Ingredient] upsert touch ingredientId=\(matchId, privacy: .private) name=\(ingredient.name, privacy: .public)"
                )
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
        try ref.setData(from: created)
        Self.logger
            .info(
                "[Ingredient] upsert create ingredientId=\(ref.documentID, privacy: .private) name=\(ingredient.name, privacy: .public)"
            )
        return created
    }

    private func findAcrossFullHistory(_ identity: IngredientIdentity, uid: String) async throws -> Ingredient? {
        let snap = try await FirestorePaths.ingredients(db, uid).getDocuments()
        let hit = snap.documents
            .compactMap { try? $0.data(as: Ingredient.self) }
            .first { $0.identity.matches(identity) }
        Self.logger
            .info(
                "[Ingredient] fullHistorySweep docs=\(snap.documents.count, privacy: .public) hit=\(hit != nil, privacy: .public)"
            )
        return hit
    }

    func findByBarcode(_ barcode: String, uid: String) async throws -> Ingredient? {
        Self.logger
            .info(
                "[Ingredient] findByBarcode start: uid=\(uid, privacy: .private) barcode=\(barcode, privacy: .public)"
            )
        do {
            let snap = try await FirestorePaths.ingredients(db, uid)
                .whereField("barcode", isEqualTo: barcode)
                .limit(to: 1)
                .getDocuments()
            guard let doc = snap.documents.first else {
                Self.logger.info("[Ingredient] findByBarcode miss barcode=\(barcode, privacy: .public)")
                return nil
            }
            let ingredient = try doc.data(as: Ingredient.self)
            Self.logger
                .info(
                    "[Ingredient] findByBarcode hit barcode=\(barcode, privacy: .public) ingredientId=\(doc.documentID, privacy: .private)"
                )
            return ingredient
        } catch {
            Self.logger
                .error(
                    "[Ingredient] findByBarcode failed barcode=\(barcode, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                )
            throw error
        }
    }
}
