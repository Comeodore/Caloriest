import CaloriestShared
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

    func commitCart(items: [CartCommitItem], uid: String) async throws
}

nonisolated struct CartCommitItem {

    enum Kind {
        case ownLibraryFood(foodId: String)
        case remoteFood(slug: String, barcode: String?, source: String?)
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
        QueryReadiness.observe(ownLibraryQuery(uid: uid), label: "Food", uid: uid, logger: Self.logger)
    }

    func recentsQuery(uid: String, limit: Int = 200) -> Query {
        FirestorePaths.diary(db, uid)
            .order(by: "updatedAt", descending: true)
            .limit(to: limit)
    }

    func findByBarcode(_ barcode: String, uid: String) async throws -> Food? {
        Self.logger.info("[Food] findByBarcode start: uid=\(uid, privacy: .private) barcode=\(barcode, privacy: .public)")
        do {
            let snap = try await FirestorePaths.foods(db, uid)
                .whereField("barcode", isEqualTo: barcode)
                .limit(to: 1)
                .getDocuments()
            guard let doc = snap.documents.first else {
                Self.logger.info("[Food] findByBarcode miss barcode=\(barcode, privacy: .public)")
                return nil
            }
            let food = try doc.data(as: Food.self)
            Self.logger.info("[Food] findByBarcode hit barcode=\(barcode, privacy: .public) foodId=\(doc.documentID, privacy: .private)")
            return food
        } catch {
            Self.logger
                .error(
                    "[Food] findByBarcode failed barcode=\(barcode, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                )
            throw error
        }
    }

    @discardableResult
    func saveCustomFood(_ food: Food, uid: String) async throws -> String {
        let ref = FirestorePaths.foods(db, uid).document()
        var copy = food
        copy.id = ref.documentID
        Self.logger
            .info(
                "[Food] saveCustomFood start: uid=\(uid, privacy: .private) foodId=\(ref.documentID, privacy: .private) source=\(food.source.rawValue, privacy: .public)"
            )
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

        Self.logger
            .info(
                "[Food] materializeAndLog.batch.commit start: uid=\(uid, privacy: .private) foodId=\(foodRef.documentID, privacy: .private) entryId=\(diaryRef.documentID, privacy: .private) day=\(diaryEntry.day, privacy: .public) meal=\(diaryEntry.meal.rawValue, privacy: .public) source=\(food.source.rawValue, privacy: .public)"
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
        let trimmedBrand = brand?.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasBrand = !(trimmedBrand?.isEmpty ?? true)
        Self.logger
            .info(
                "[Food] applyIdentityEdit start: uid=\(uid, privacy: .private) foodId=\(bareFoodId, privacy: .private) name=\(name, privacy: .private) hasBrand=\(hasBrand, privacy: .public)"
            )
        do {
            let foodRef = FirestorePaths.foods(db, uid).document(bareFoodId)
            let foodSnapshot = try await foodRef.getDocument()
            let foodExists = foodSnapshot.exists

            let diarySnapshot = try await FirestorePaths.diary(db, uid)
                .whereField("foodId", isEqualTo: foodIdPath)
                .getDocuments()
            let diaryRefs = diarySnapshot.documents.map(\.reference)

            Self.logger
                .info(
                    "[Food] applyIdentityEdit targets foodExists=\(foodExists, privacy: .public) diaryCount=\(diaryRefs.count, privacy: .public)"
                )

            let brandValue: Any = hasBrand ? (trimmedBrand ?? "") : FieldValue.delete()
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

    func commitCart(items: [CartCommitItem], uid: String) async throws {
        Self.logger
            .info("[Food] commitCart start: uid=\(uid, privacy: .private) items=\(items.count, privacy: .public)")
        guard !items.isEmpty else {
            Self.logger.info("[Food] commitCart noop (empty)")
            return
        }

        var resolvedRemoteFoodIds: [Int: String] = [:]
        for (index, item) in items.enumerated() {
            if case let .remoteFood(_, barcode, _) = item.kind, let barcode {
                if let existing = try await findByBarcode(barcode, uid: uid), let existingId = existing.id {
                    resolvedRemoteFoodIds[index] = existingId
                }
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
                Self.logger
                    .info("[Food] commitCart chunk committed range=\(chunkStart, privacy: .public)..<\(chunkEnd, privacy: .public)")
            }
            Self.logger.notice("[Food] commitCart success: items=\(items.count, privacy: .public)")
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
        case let .remoteFood(_, barcode, source):
            if let reusedId = resolvedRemoteFoodIds[index] {
                foodIdPath = "foods/\(reusedId)"
            } else {
                let foodRef = FirestorePaths.foods(db, uid).document()
                let resolvedSource = source.flatMap(FoodSource.init(rawValue:)) ?? .system
                let food = makeFoodDoc(item: item, id: foodRef.documentID, barcode: barcode, source: resolvedSource)
                try batch.setData(from: food, forDocument: foodRef, merge: false)
                foodIdPath = "foods/\(foodRef.documentID)"
            }
        case .customFood:
            let foodRef = FirestorePaths.foods(db, uid).document()
            let food = makeFoodDoc(item: item, id: foodRef.documentID, barcode: nil, source: .userCreated)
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

    private func makeFoodDoc(item: CartCommitItem, id: String, barcode: String?, source: FoodSource) -> Food {
        Food(
            id: id,
            name: item.name,
            brand: item.brand,
            barcode: barcode,
            per100g: item.per100g,
            defaultServingG: item.defaultServingG ?? item.grams,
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
