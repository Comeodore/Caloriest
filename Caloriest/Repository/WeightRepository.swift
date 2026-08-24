@preconcurrency import FirebaseFirestore
import Foundation
import OSLog

protocol WeightRepositoryProtocol {

    func upsert(uid: String, day: CalendarDay, kg: Double) async throws
}

struct WeightRepository: WeightRepositoryProtocol {

    nonisolated static let logger: Logger = .caloriest(.repositoryWeight)

    nonisolated(unsafe) let db: Firestore

    nonisolated init(db: Firestore = Firestore.firestore()) {
        self.db = db
    }

    func upsert(uid: String, day: CalendarDay, kg: Double) async throws {
        let ref = FirestorePaths.weights(db, uid).document(day.iso)
        do {
            try await ref.setData(
                [
                    "kg": kg,
                    "updatedAt": FieldValue.serverTimestamp()
                ],
                merge: true
            )
            Self.logger.notice("[Repository.Weight] upsert success: day=\(day.iso, privacy: .private)")
        } catch {
            Self.logger
                .error(
                    "[Repository.Weight] upsert failed: day=\(day.iso, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                )
            throw error
        }
    }
}
