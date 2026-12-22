@preconcurrency import FirebaseFirestore
import Foundation

nonisolated struct AccountDataEraser {

    private static let pageSize = 400
    private static let collections = ["private", "weights", "diary", "foods", "dishes", "ingredients"]

    let db: Firestore
    let sharedRecipes: SharedRecipeRepositoryProtocol
    let recipeImages: RecipeImageRepositoryProtocol
    let limit: Duration
    let fetch: @Sendable (Query) async throws -> [QueryDocumentSnapshot]
    let commit: @Sendable (WriteBatch) async throws -> Void

    init(
        db: Firestore = Firestore.firestore(),
        sharedRecipes: SharedRecipeRepositoryProtocol = SharedRecipeRepository(),
        recipeImages: RecipeImageRepositoryProtocol = RecipeImageRepository(),
        limit: Duration = .seconds(30),
        fetch: @escaping @Sendable (Query) async throws -> [QueryDocumentSnapshot] = { query in
            try await query.getDocuments(source: .server).documents
        },
        commit: @escaping @Sendable (WriteBatch) async throws -> Void = { batch in
            try await batch.commit()
        }
    ) {
        self.db = db
        self.sharedRecipes = sharedRecipes
        self.recipeImages = recipeImages
        self.limit = limit
        self.fetch = fetch
        self.commit = commit
    }

    func erase(uid: String) async throws {
        try await sharedRecipes.deleteOwned(uid: uid)
        guard await recipeImages.deleteAllOwned(uid: uid) else {
            throw RecipeImageError.malformed
        }
        let user = FirestorePaths.userDoc(db, uid)
        for name in Self.collections {
            try await eraseDocuments(in: user.collection(name))
        }
        let batch = db.batch()
        batch.deleteDocument(user)
        try await answered { try await commit(batch) }
    }

    private func eraseDocuments(in collection: Query) async throws {
        while true {
            let documents = try await answered { try await fetch(collection.limit(to: Self.pageSize)) }
            guard !documents.isEmpty else { return }
            let batch = db.batch()
            documents.forEach { batch.deleteDocument($0.reference) }
            try await answered { try await commit(batch) }
        }
    }

    private func answered<Value: Sendable>(_ request: @escaping @MainActor () async throws -> Value) async throws -> Value {
        try await ProxyDeadline.run(limit, request)
    }
}
