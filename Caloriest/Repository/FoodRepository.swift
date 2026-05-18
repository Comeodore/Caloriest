import Foundation
import FirebaseFirestore

struct FoodRepository {
    let db: Firestore

    init(db: Firestore = Firestore.firestore()) {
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

        let batch = db.batch()
        try batch.setData(from: foodCopy, forDocument: foodRef, merge: false)
        try batch.setData(from: diaryCopy, forDocument: diaryRef, merge: false)
        try await batch.commit()
    }
}
