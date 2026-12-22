import Foundation

nonisolated struct RemotePickFailure: Equatable {
    let hit: FoodSearchHit
    let message: String
}

@Observable
final nonisolated class RemotePicker<Picked> {

    private(set) var resolvingSlug: String?
    private(set) var failure: RemotePickFailure?
    private(set) var task: Task<Void, Never>?

    @MainActor
    func resolve(
        _ hit: FoodSearchHit,
        with lookup: @escaping @MainActor () async -> RemotePick<Picked>,
        onPicked: @escaping @MainActor (Picked) -> Void,
        onIncomplete: @escaping @MainActor (ProductPrefill) -> Void
    ) {
        cancel()
        resolvingSlug = hit.slug
        task = Task { @MainActor [weak self] in
            let pick = await lookup()
            guard !Task.isCancelled else { return }
            self?.resolvingSlug = nil
            switch pick {
            case let .picked(picked):
                onPicked(picked)
            case let .incomplete(prefill):
                onIncomplete(prefill)
            case let .failed(message):
                self?.failure = RemotePickFailure(hit: hit, message: message)
            case .cancelled:
                break
            }
        }
    }

    @MainActor
    func cancel() {
        task?.cancel()
        task = nil
        resolvingSlug = nil
        failure = nil
    }
}
