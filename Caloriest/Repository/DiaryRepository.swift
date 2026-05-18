import Foundation
import FirebaseFirestore

struct DiaryRepository {
    let db: Firestore

    init(db: Firestore = Firestore.firestore()) {
        self.db = db
    }

    func entriesQuery(uid: String, day: CalendarDay) -> Query {
        db.collection("users").document(uid).collection("diary")
            .whereField("day", isEqualTo: day.iso)
            .order(by: "meal")
    }

    func addEntry(_ entry: DiaryEntry, uid: String) async throws {
        let ref = db.collection("users").document(uid)
            .collection("diary").document()
        var copy = entry
        copy.id = ref.documentID
        try ref.setData(from: copy, merge: false)
    }

    func updateGrams(entryId: String, uid: String, grams: Double) async throws {
        try await db.collection("users").document(uid)
            .collection("diary").document(entryId).updateData([
                "grams": grams,
                "updatedAt": FieldValue.serverTimestamp()
            ])
    }

    func deleteEntry(id: String, uid: String) async throws {
        try await db.collection("users").document(uid)
            .collection("diary").document(id).delete()
    }
}
