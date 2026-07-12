@preconcurrency import FirebaseFirestore
import Foundation
import OSLog

nonisolated enum QueryReadiness {

    static func observe(
        _ query: Query,
        label: String,
        logger: Logger
    ) -> AsyncStream<ReadinessSnapshot> {
        AsyncStream { continuation in
            let registration = query.addSnapshotListener(includeMetadataChanges: true) { snapshot, error in
                if let error {
                    logger
                        .error(
                            "[\(label, privacy: .public)] readiness.error msg=\(error.localizedDescription, privacy: .public)"
                        )
                    continuation.yield(ReadinessSnapshot(isFromCache: false, isEmpty: true))
                    return
                }
                let isFromCache = snapshot?.metadata.isFromCache ?? true
                let isEmpty = snapshot?.documents.isEmpty ?? true
                continuation.yield(ReadinessSnapshot(isFromCache: isFromCache, isEmpty: isEmpty))
            }
            continuation.onTermination = { _ in
                registration.remove()
            }
        }
    }
}
