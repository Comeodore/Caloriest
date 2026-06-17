@preconcurrency import FirebaseFirestore
import Foundation
import OSLog

nonisolated enum QueryReadiness {

    static func observe(
        _ query: Query,
        label: String,
        uid: String,
        logger: Logger
    ) -> AsyncStream<ReadinessSnapshot> {
        AsyncStream { continuation in
            logger.info("[\(label, privacy: .public)] readiness.attach uid=\(uid, privacy: .private)")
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
                logger
                    .debug(
                        "[\(label, privacy: .public)] readiness.fire cached=\(isFromCache, privacy: .public) empty=\(isEmpty, privacy: .public)"
                    )
                continuation.yield(ReadinessSnapshot(isFromCache: isFromCache, isEmpty: isEmpty))
            }
            continuation.onTermination = { _ in
                logger.info("[\(label, privacy: .public)] readiness.detach uid=\(uid, privacy: .private)")
                registration.remove()
            }
        }
    }
}
