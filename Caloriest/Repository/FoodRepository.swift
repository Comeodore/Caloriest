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
}

struct FoodRepository: FoodRepositoryProtocol {

    nonisolated static let logger = Logger(subsystem: "com.caloriest.app", category: "Repository.Food")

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

    func quickAdd(
        uid: String,
        food: Food,
        diaryEntry: DiaryEntry
    ) async throws {
        let foodRef = db.collection("users").document(uid)
            .collection("foods").document()
        let diaryRef = db.collection("users").document(uid)
            .collection("diary").document()

        let (foodCopy, diaryCopy) = Self.assembleQuickAddInputs(
            food: food,
            foodId: foodRef.documentID,
            diaryEntry: diaryEntry,
            diaryId: diaryRef.documentID
        )

        Self.logger
            .info(
                "[Food] quickAdd.batch.commit start: uid=\(uid, privacy: .private) foodId=\(foodRef.documentID, privacy: .private) entryId=\(diaryRef.documentID, privacy: .private) day=\(diaryEntry.day, privacy: .public) meal=\(diaryEntry.meal.rawValue, privacy: .public) source=\(food.source.rawValue, privacy: .public)"
            )
        let batch = db.batch()
        do {
            try batch.setData(from: foodCopy, forDocument: foodRef, merge: false)
            try batch.setData(from: diaryCopy, forDocument: diaryRef, merge: false)
            try await batch.commit()
            Self.logger
                .notice(
                    "[Food] quickAdd.batch.commit success: foodId=\(foodRef.documentID, privacy: .private) entryId=\(diaryRef.documentID, privacy: .private)"
                )
        } catch {
            Self.logger
                .error(
                    "[Food] quickAdd.batch.commit failed: foodId=\(foodRef.documentID, privacy: .private) entryId=\(diaryRef.documentID, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                )
            throw error
        }
    }

    func ownLibraryQuery(uid: String) -> Query {
        db.collection("users").document(uid).collection("foods")
            .order(by: "name")
    }

    func recentsQuery(uid: String, limit: Int = 200) -> Query {
        db.collection("users").document(uid).collection("diary")
            .order(by: "updatedAt", descending: true)
            .limit(to: limit)
    }

    func favoritesQuery(uid: String) -> Query {
        db.collection("users").document(uid).collection("foods")
            .whereField("isFavorite", isEqualTo: true)
            .order(by: "name")
    }

    func findByBarcode(_ barcode: String, uid: String) async throws -> Food? {
        Self.logger.info("[Food] findByBarcode start: uid=\(uid, privacy: .private) barcode=\(barcode, privacy: .public)")
        do {
            let snap = try await db.collection("users").document(uid).collection("foods")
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
        let ref = db.collection("users").document(uid).collection("foods").document()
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
        let foodRef = db.collection("users").document(uid)
            .collection("foods").document()
        let diaryRef = db.collection("users").document(uid)
            .collection("diary").document()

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
}
