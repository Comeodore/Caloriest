@preconcurrency import FirebaseFirestore
import Foundation

nonisolated enum UnsentChanges {

    static func remain(in db: Firestore, after limit: Duration = .seconds(3)) async -> Bool {
        do {
            try await ProxyDeadline.run(limit) {
                try await db.waitForPendingWrites()
            }
            return false
        } catch {
            return true
        }
    }
}
