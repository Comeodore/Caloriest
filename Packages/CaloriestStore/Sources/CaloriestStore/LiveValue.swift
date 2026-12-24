import Foundation
import GRDB
import Observation

@Observable
public final nonisolated class LiveValue<Value: Equatable & Sendable> {
    public private(set) var value: Value
    public private(set) var hasFailed = false
    @ObservationIgnored private var observation: AnyDatabaseCancellable?

    public init(_ initial: Value) {
        value = initial
    }

    @MainActor
    public func showOnce(_ query: ScreenQuery<Value>, from store: Store) {
        guard observation == nil else { return }
        show(query, from: store)
    }

    @MainActor
    public func show(_ query: ScreenQuery<Value>, from store: Store) {
        observation = store.observe(query) { [weak self] _ in
            self?.hasFailed = true
        } onChange: { [weak self] new in
            guard let self, value != new else { return }
            value = new
        }
    }
}

public nonisolated extension Store {
    func stream<Value>(_ query: ScreenQuery<Value>) -> AsyncStream<Value> {
        let values = values(query)
        return AsyncStream { continuation in
            let task = Task {
                do {
                    for try await value in values {
                        continuation.yield(value)
                    }
                } catch {}
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
