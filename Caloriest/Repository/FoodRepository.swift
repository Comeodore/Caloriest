@preconcurrency import FirebaseFirestore
import Foundation
import OSLog

struct FoodRepository {

    nonisolated static let logger = Logger(subsystem: "com.caloriest.app", category: "Repository.Food")

    nonisolated(unsafe) let db: Firestore

    nonisolated init(db: Firestore = Firestore.firestore()) {
        self.db = db
    }

    func quickAdd(
        uid: String,
        food: Food,
        diaryEntry: DiaryEntry
    ) async throws {
        let foodRef = db.collection("users").document(uid)
            .collection("foods").document()
        var foodCopy = food
        foodCopy.id = foodRef.documentID

        let diaryRef = db.collection("users").document(uid)
            .collection("diary").document()
        var diaryCopy = diaryEntry
        diaryCopy.id = diaryRef.documentID

        diaryCopy.foodId = "foods/\(foodRef.documentID)"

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
}
