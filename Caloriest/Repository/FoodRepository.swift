@preconcurrency import FirebaseFirestore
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

    nonisolated(unsafe) let db: Firestore
    let outbox: WriteOutbox

    nonisolated init(db: Firestore = Firestore.firestore(), outbox: WriteOutbox = .live) {
        self.db = db
        self.outbox = outbox
    }

    func ownLibraryQuery(uid: String) -> Query {
        FirestorePaths.foods(db, uid)
            .order(by: "name")
    }

    func findByBarcode(_ barcode: String, uid: String) async throws -> Food? {
        await cachedFood(where: "barcode", equals: barcode, uid: uid)
    }

    private func cachedFood(where field: String, equals value: String, uid: String) async -> Food? {
        await FirestorePaths.foods(db, uid)
            .whereField(field, isEqualTo: value)
            .cachedDocuments()
            .readable(as: Food.self)
            .first
    }

    @discardableResult
    func saveCustomFood(_ food: Food, uid: String) async throws -> String {
        let ref = FirestorePaths.foods(db, uid).document()
        var copy = food
        copy.id = ref.documentID
        do {
            try ref.setData(from: copy, merge: false, completion: outbox.receipt(.product, "saveCustomFood"))
            Self.logger.notice("[Food] saveCustomFood success: foodId=\(ref.documentID, privacy: .private)")
            return ref.documentID
        } catch {
            Self.logger
                .error(
                    "[Food] saveCustomFood failed: foodId=\(ref.documentID, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                )
            throw error
        }
    }

    func applyIdentityEdit(
        foodIdPath: String,
        name: String,
        brand: String?,
        uid: String
    ) async throws {
        let foodRef = FirestorePaths.foods(db, uid).document(Self.bareFoodId(from: foodIdPath))
        let entries = FirestorePaths.diary(db, uid).whereField("foodId", isEqualTo: foodIdPath)
        let identity: [String: Any] = [
            "name": name,
            "brand": FirestoreEncoding.brandFieldValue(brand)
        ]

        let cached = await [foodRef.cachedDocument()].compactMap(\.self) + entries.cachedDocuments()
        let carriesIdentity: (DocumentSnapshot) -> Bool = { document in
            document.get("name") as? String == name && document.get("brand") as? String == brand?.trimmedNonEmpty
        }
        update(cached.map(\.reference), with: identity)

        entries.getDocuments { snapshot, _ in
            guard !db.isClosed, let snapshot, let edited = cached.first?.reference else { return }
            edited.getDocument(source: .cache) { current, _ in
                guard !db.isClosed, let current, carriesIdentity(current) else { return }
                update(snapshot.documents.filter { !carriesIdentity($0) }.map(\.reference), with: identity)
            }
        }
    }

    private func update(_ references: [DocumentReference], with fields: [String: Any]) {
        for start in stride(from: 0, to: references.count, by: Self.maxBatchWrites) {
            let batch = db.batch()
            for reference in references[start..<min(start + Self.maxBatchWrites, references.count)] {
                batch.updateData(fields, forDocument: reference)
            }
            batch.commit(completion: outbox.receipt(.product, "applyIdentityEdit"))
        }
    }

    func updateProduct(foodIdPath: String, to edit: ProductEdit, updatesPastEntries: Bool, uid: String) async throws {
        let foodRef = FirestorePaths.foods(db, uid).document(Self.bareFoodId(from: foodIdPath))
        let entries = FirestorePaths.diary(db, uid).whereField("foodId", isEqualTo: foodIdPath)
        let identity: [String: Any] = [
            "name": edit.name,
            "brand": FirestoreEncoding.brandFieldValue(edit.brand)
        ]
        let product = identity.merging([
            "isLiquid": edit.isLiquid,
            "per100g": edit.per100g.firestoreMap,
            "defaultServingG": FirestoreEncoding.servingFieldValue(edit.defaultServingG),
            "updatedAt": FieldValue.serverTimestamp()
        ]) { $1 }
        let entryFields: (DocumentSnapshot) -> [String: Any] = { entry in
            guard updatesPastEntries, let grams = entry.get("grams") as? Double else { return identity }
            return identity.merging([
                "isLiquid": edit.isLiquid,
                "cachedMacros": edit.per100g.scaled(by: grams / 100).firestoreMap
            ]) { $1 }
        }

        let cached = await entries.cachedDocuments()
        commitProductChanges([(foodRef, product)] + cached.map { ($0.reference, entryFields($0)) })

        let changed = Set(cached.map(\.documentID))
        entries.getDocuments { snapshot, _ in
            guard !db.isClosed,
                  let missed = snapshot?.documents.filter({ !changed.contains($0.documentID) }), !missed.isEmpty else { return }
            foodRef.getDocument(source: .cache) { current, _ in
                guard !db.isClosed, let food = try? current?.data(as: Food.self), edit.isCarried(by: food) else { return }
                commitProductChanges(missed.map { ($0.reference, entryFields($0)) })
            }
        }
    }

    private func commitProductChanges(_ changes: [(reference: DocumentReference, fields: [String: Any])]) {
        for start in stride(from: 0, to: changes.count, by: Self.maxBatchWrites) {
            let batch = db.batch()
            for change in changes[start..<min(start + Self.maxBatchWrites, changes.count)] {
                batch.updateData(change.fields, forDocument: change.reference)
            }
            batch.commit(completion: outbox.receipt(.product, "updateProduct"))
        }
    }

    func fetchFood(foodIdPath: String, uid: String) async throws -> Food? {
        let bareFoodId = Self.bareFoodId(from: foodIdPath)
        let ref = FirestorePaths.foods(db, uid).document(bareFoodId)
        do {
            if let cached = await ref.cachedDocument() {
                return try cached.data(as: Food.self)
            }
            let snapshot = try await ref.getDocument()
            guard snapshot.exists else { return nil }
            return try snapshot.data(as: Food.self)
        } catch {
            Self.logger
                .error(
                    "[Food] fetchFood failed: foodId=\(bareFoodId, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                )
            throw error
        }
    }

    func updateDefaultServing(foodIdPath: String, grams: Double?, uid: String) async throws {
        FirestorePaths.foods(db, uid).document(Self.bareFoodId(from: foodIdPath)).updateData(
            [
                "defaultServingG": FirestoreEncoding.servingFieldValue(grams),
                "updatedAt": FieldValue.serverTimestamp()
            ],
            completion: outbox.receipt(.product, "updateDefaultServing", ignoring: .notFound)
        )
    }

    func deleteFood(foodId: String, uid: String) async throws {
        FirestorePaths.foods(db, uid).document(foodId).delete(completion: outbox.receipt(.product, "deleteFood"))
    }

    @discardableResult
    func commitCart(items: [CartCommitItem], uid: String) async throws -> CartCommitOutcome {
        guard !items.isEmpty else {
            return CartCommitOutcome()
        }

        var resolvedRemoteFoodIds: [Int: String] = [:]
        for (index, item) in items.enumerated() {
            guard case let .remoteFood(slug, barcode, _) = item.kind else { continue }
            resolvedRemoteFoodIds[index] = try await ownFoodId(barcode: barcode, slug: slug, uid: uid)
        }

        let batches = try stride(from: 0, to: items.count, by: Self.maxCartItemsPerBatch).map { start in
            let batch = db.batch()
            for index in start..<min(start + Self.maxCartItemsPerBatch, items.count) {
                try appendCartWrites(
                    item: items[index],
                    index: index,
                    resolvedRemoteFoodIds: resolvedRemoteFoodIds,
                    uid: uid,
                    batch: batch
                )
            }
            return batch
        }
        for batch in batches {
            batch.commit(completion: outbox.receipt(.diary, "commitCart"))
        }
        return CartCommitOutcome(reusedFoodIdPaths: resolvedRemoteFoodIds.mapValues { "foods/\($0)" })
    }

    private func ownFoodId(barcode: String?, slug: String, uid: String) async throws -> String? {
        if let barcode, let existing = try await cachedFood(where: "barcode", equals: barcode, uid: uid) {
            return existing.id
        }
        guard let slug = slug.trimmedNonEmpty else { return nil }
        return try await cachedFood(where: "slug", equals: slug, uid: uid)?.id
    }

    private func appendCartWrites(
        item: CartCommitItem,
        index: Int,
        resolvedRemoteFoodIds: [Int: String],
        uid: String,
        batch: WriteBatch
    ) throws {
        let diaryRef = FirestorePaths.diary(db, uid).document()
        var foodIdPath: String?
        var dishIdPath: String?

        switch item.kind {
        case let .ownLibraryFood(foodId):
            foodIdPath = "foods/\(foodId)"
        case let .remoteFood(slug, barcode, source):
            if let reusedId = resolvedRemoteFoodIds[index] {
                foodIdPath = "foods/\(reusedId)"
            } else {
                let foodRef = FirestorePaths.foods(db, uid).document()
                let food = makeFoodDoc(item: item, id: foodRef.documentID, slug: slug, barcode: barcode, source: source)
                try batch.setData(from: food, forDocument: foodRef, merge: false)
                foodIdPath = "foods/\(foodRef.documentID)"
            }
        case let .dish(dishId):
            dishIdPath = "dishes/\(dishId)"
        }

        let entry = DiaryEntry(
            id: diaryRef.documentID,
            day: item.day,
            meal: item.meal,
            foodId: foodIdPath,
            dishId: dishIdPath,
            grams: item.grams,
            cachedMacros: item.cachedMacros,
            name: item.name,
            brand: item.brand,
            isLiquid: item.isLiquid,
            emoji: item.emoji,
            imageURL: item.imageURL,
            createdAt: nil,
            updatedAt: nil
        )
        try batch.setData(from: entry, forDocument: diaryRef, merge: false)
    }

    private func makeFoodDoc(
        item: CartCommitItem,
        id: String,
        slug: String?,
        barcode: String?,
        source: FoodSource
    ) -> Food {
        Food(
            id: id,
            name: item.name,
            brand: item.brand,
            barcode: barcode,
            slug: slug,
            per100g: item.per100g,
            defaultServingG: item.defaultServingG,
            packageG: item.packageG,
            source: source,
            isLiquid: item.isLiquid,
            emoji: item.emoji,
            imageURL: item.imageURL,
            createdAt: nil,
            updatedAt: nil
        )
    }

    private static let maxBatchWrites = 450

    private static let maxCartItemsPerBatch = 225

    private static func bareFoodId(from path: String) -> String {
        if let separator = path.lastIndex(of: "/") {
            return String(path[path.index(after: separator)...])
        }
        return path
    }
}
