@preconcurrency import FirebaseFirestore
import Foundation

protocol WeightRepositoryProtocol {

    func upsert(uid: String, day: CalendarDay, kg: Double) async throws

    func hasWeight(uid: String, day: CalendarDay) async -> Bool
}

struct WeightRepository: WeightRepositoryProtocol {

    nonisolated(unsafe) let db: Firestore
    let outbox: WriteOutbox

    nonisolated init(db: Firestore = Firestore.firestore(), outbox: WriteOutbox = .live) {
        self.db = db
        self.outbox = outbox
    }

    func hasWeight(uid: String, day: CalendarDay) async -> Bool {
        await FirestorePaths.weights(db, uid).document(day.iso).cachedDocument() != nil
    }

    func upsert(uid: String, day: CalendarDay, kg: Double) async throws {
        FirestorePaths.weights(db, uid).document(day.iso).setData(
            [
                "kg": kg,
                "updatedAt": FieldValue.serverTimestamp()
            ],
            merge: true,
            completion: outbox.receipt(.weight, "upsertWeight")
        )
    }
}
