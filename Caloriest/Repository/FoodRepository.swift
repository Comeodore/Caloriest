@preconcurrency import FirebaseFirestore
import Foundation
import OSLog

protocol FoodRepositoryProtocol {

    func findByBarcode(_ barcode: String, uid: String) async throws -> Food?

    @discardableResult
    func materializeAndLog(
        food: Food,
        diaryEntry: DiaryEntry,
        uid: String
    ) async throws -> (foodId: String, entryId: String)

    func applyIdentityEdit(
        foodIdPath: String,
        name: String,
        brand: String?,
        uid: String
    ) async throws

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
        case customFood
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
    var portionEdited = false
}

nonisolated struct CartCommitOutcome {

    var reusedFoodIdPaths: [Int: String] = [:]
}

struct FoodRepository: FoodRepositoryProtocol {

    nonisolated static let logger: Logger = .caloriest(.repositoryFood)

    nonisolated(unsafe) let db: Firestore

    nonisolated init(db: Firestore = Firestore.firestore()) {
        self.db = db
    }

    nonisolated static func assembleQuickAddInputs(
        food: Food,
        foodId: String,
        diaryEntry: DiaryEntry,
        diaryId: String
    ) -> (food: Food, diaryEntry: DiaryEntry) {
        var foodCopy = food
        foodCopy.id = foodId
        var diaryCopy = diaryEntry
        diaryCopy.id = diaryId
        diaryCopy.foodId = "foods/\(foodId)"
        return (foodCopy, diaryCopy)
    }

    func ownLibraryQuery(uid: String) -> Query {
        FirestorePaths.foods(db, uid)
            .order(by: "name")
    }

    func observeLibraryReadiness(uid: String) -> AsyncStream<ReadinessSnapshot> {
        QueryReadiness.observe(ownLibraryQuery(uid: uid), label: "Food", logger: Self.logger)
    }

    func findByBarcode(_ barcode: String, uid: String) async throws -> Food? {
        do {
            return try await FirestorePaths.foods(db, uid)
                .whereField("barcode", isEqualTo: barcode)
                .firstDoc(as: Food.self)
        } catch {
            Self.logger
                .error(
                    "[Food] findByBarcode failed barcode=\(barcode, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                )
            throw error
        }
    }

    func findBySlug(_ slug: String, uid: String) async throws -> Food? {
        do {
            return try await FirestorePaths.foods(db, uid)
                .whereField("slug", isEqualTo: slug)
                .firstDoc(as: Food.self)
        } catch {
            Self.logger
                .error(
                    "[Food] findBySlug failed slug=\(slug, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                )
            throw error
        }
    }

    @discardableResult
    func saveCustomFood(_ food: Food, uid: String) async throws -> String {
        let ref = FirestorePaths.foods(db, uid).document()
        var copy = food
        copy.id = ref.documentID
        do {
            try ref.setData(from: copy, merge: false)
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

    @discardableResult
    func materializeAndLog(
        food: Food,
        diaryEntry: DiaryEntry,
        uid: String
    ) async throws -> (foodId: String, entryId: String) {
        let foodRef = FirestorePaths.foods(db, uid).document()
        let diaryRef = FirestorePaths.diary(db, uid).document()

        let (foodCopy, diaryCopy) = Self.assembleQuickAddInputs(
            food: food,
            foodId: foodRef.documentID,
            diaryEntry: diaryEntry,
            diaryId: diaryRef.documentID
        )

        let batch = db.batch()
        do {
            try batch.setData(from: foodCopy, forDocument: foodRef, merge: false)
            try batch.setData(from: diaryCopy, forDocument: diaryRef, merge: false)
            try await batch.commit()
            Self.logger
                .notice(
                    "[Food] materializeAndLog.batch.commit success: foodId=\(foodRef.documentID, privacy: .private) entryId=\(diaryRef.documentID, privacy: .private)"
                )
            return (foodId: foodRef.documentID, entryId: diaryRef.documentID)
        } catch {
            Self.logger
                .error(
                    "[Food] materializeAndLog.batch.commit failed: foodId=\(foodRef.documentID, privacy: .private) entryId=\(diaryRef.documentID, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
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
        let bareFoodId = Self.bareFoodId(from: foodIdPath)
        do {
            let foodRef = FirestorePaths.foods(db, uid).document(bareFoodId)
            let foodSnapshot = try await foodRef.getDocument()
            let foodExists = foodSnapshot.exists

            let diarySnapshot = try await FirestorePaths.diary(db, uid)
                .whereField("foodId", isEqualTo: foodIdPath)
                .getDocuments()
            let diaryRefs = diarySnapshot.documents.map(\.reference)

            let brandValue = FirestoreEncoding.brandFieldValue(brand)
            let identityPayload: [String: Any] = [
                "name": name,
                "brand": brandValue,
                "updatedAt": FieldValue.serverTimestamp()
            ]

            if foodExists {
                let foodBatch = db.batch()
                foodBatch.updateData(identityPayload, forDocument: foodRef)
                try await foodBatch.commit()
            }

            for chunk in stride(from: 0, to: diaryRefs.count, by: Self.maxBatchWrites) {
                let slice = diaryRefs[chunk..<min(chunk + Self.maxBatchWrites, diaryRefs.count)]
                let batch = db.batch()
                for ref in slice {
                    batch.updateData(identityPayload, forDocument: ref)
                }
                try await batch.commit()
            }
            Self.logger
                .notice(
                    "[Food] applyIdentityEdit success: foodId=\(bareFoodId, privacy: .private) foodExists=\(foodExists, privacy: .public) diaryWrites=\(diaryRefs.count, privacy: .public)"
                )
        } catch {
            Self.logger
                .error(
                    "[Food] applyIdentityEdit failed: foodId=\(bareFoodId, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                )
            throw error
        }
    }

    func fetchFood(foodIdPath: String, uid: String) async throws -> Food? {
        let bareFoodId = Self.bareFoodId(from: foodIdPath)
        do {
            let snapshot = try await FirestorePaths.foods(db, uid).document(bareFoodId).getDocument()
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
        let bareFoodId = Self.bareFoodId(from: foodIdPath)
        do {
            try await FirestorePaths.foods(db, uid).document(bareFoodId).updateData([
                "defaultServingG": FirestoreEncoding.servingFieldValue(grams),
                "updatedAt": FieldValue.serverTimestamp()
            ])
            Self.logger
                .notice(
                    "[Food] updateDefaultServing success: foodId=\(bareFoodId, privacy: .private) cleared=\(grams == nil, privacy: .public)"
                )
        } catch let error as NSError where Self.isMissingDocument(error) {
            Self.logger.notice("[Food] updateDefaultServing skipped, missing food: foodId=\(bareFoodId, privacy: .private)")
        } catch {
            Self.logger
                .error(
                    "[Food] updateDefaultServing failed: foodId=\(bareFoodId, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                )
            throw error
        }
    }

    func deleteFood(foodId: String, uid: String) async throws {
        do {
            try await FirestorePaths.foods(db, uid).document(foodId).delete()
            Self.logger.notice("[Food] deleteFood success: foodId=\(foodId, privacy: .private)")
        } catch {
            Self.logger
                .error(
                    "[Food] deleteFood failed: foodId=\(foodId, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                )
            throw error
        }
    }

    @discardableResult
    func commitCart(items: [CartCommitItem], uid: String) async throws -> CartCommitOutcome {
        guard !items.isEmpty else {
            return CartCommitOutcome()
        }

        var resolvedRemoteFoodIds: [Int: String] = [:]
        for (index, item) in items.enumerated() {
            guard case let .remoteFood(slug, barcode, _) = item.kind else { continue }
            if let barcode, let existing = try await findByBarcode(barcode, uid: uid), let existingId = existing.id {
                resolvedRemoteFoodIds[index] = existingId
            } else if let existing = try await findBySlug(slug, uid: uid), let existingId = existing.id {
                resolvedRemoteFoodIds[index] = existingId
            }
        }

        do {
            for chunkStart in stride(from: 0, to: items.count, by: Self.maxCartItemsPerBatch) {
                let chunkEnd = min(chunkStart + Self.maxCartItemsPerBatch, items.count)
                let batch = db.batch()
                for index in chunkStart..<chunkEnd {
                    try appendCartWrites(
                        item: items[index],
                        index: index,
                        resolvedRemoteFoodIds: resolvedRemoteFoodIds,
                        uid: uid,
                        batch: batch
                    )
                }
                try await batch.commit()
            }
            Self.logger.notice("[Food] commitCart success: items=\(items.count, privacy: .public)")
            return CartCommitOutcome(reusedFoodIdPaths: resolvedRemoteFoodIds.mapValues { "foods/\($0)" })
        } catch {
            Self.logger
                .error("[Food] commitCart failed: msg=\(error.localizedDescription, privacy: .public)")
            throw error
        }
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
        case .customFood:
            let foodRef = FirestorePaths.foods(db, uid).document()
            let food = makeFoodDoc(item: item, id: foodRef.documentID, slug: nil, barcode: nil, source: .userCreated)
            try batch.setData(from: food, forDocument: foodRef, merge: false)
            foodIdPath = "foods/\(foodRef.documentID)"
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

    private func materializedServing(item: CartCommitItem) -> Double? {
        if item.portionEdited {
            return item.defaultServingG
        }
        return item.defaultServingG ?? item.grams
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
            defaultServingG: materializedServing(item: item),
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

    private static func isMissingDocument(_ error: NSError) -> Bool {
        error.domain == FirestoreErrorDomain && error.code == FirestoreErrorCode.notFound.rawValue
    }

    private static func bareFoodId(from path: String) -> String {
        if let separator = path.lastIndex(of: "/") {
            return String(path[path.index(after: separator)...])
        }
        return path
    }
}
