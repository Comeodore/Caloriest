@preconcurrency import FirebaseFirestore
import Foundation
import os

nonisolated extension Query {

    func snapshots(cacheGrace: Duration = .milliseconds(500)) -> AsyncStream<Result<QuerySnapshot, Error>> {
        AsyncStream { continuation in
            let answered = OSAllocatedUnfairLock(initialState: false)
            let registration = addSnapshotListener(includeMetadataChanges: true) { snapshot, error in
                answered.withLock { $0 = true }
                if let snapshot {
                    continuation.yield(.success(snapshot))
                } else if let error {
                    continuation.yield(.failure(error))
                }
            }
            let fromCache = Task {
                try await Task.sleep(for: cacheGrace)
                let cached = try await getDocuments(source: .cache)
                answered.withLock { hasAnswer in
                    guard !hasAnswer else { return }
                    continuation.yield(.success(cached))
                }
            }
            continuation.onTermination = { _ in
                fromCache.cancel()
                registration.remove()
            }
        }
    }

    func firstAnswer() async -> Result<QuerySnapshot, Error>? {
        for await answer in snapshots() {
            return answer
        }
        return nil
    }
}
