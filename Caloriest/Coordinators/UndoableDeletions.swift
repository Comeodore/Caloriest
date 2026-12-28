import Foundation

@Observable
final nonisolated class UndoableDeletions {

    struct Pending: Identifiable {

        let id: UUID
        let itemId: String
        let name: String
        let scheduledAt: Date
        let task: Task<Void, Never>
        var canUndo = true
    }

    private(set) var pending: [String: Pending] = [:]

    deinit {
        for (_, p) in self.pending {
            p.task.cancel()
        }
    }

    @MainActor
    var visibleToast: Pending? {
        pending.values.filter(\.canUndo).max { $0.scheduledAt < $1.scheduledAt }
    }

    @MainActor
    func schedule(
        _ itemId: String,
        name: String,
        window: Duration,
        delete: @escaping @MainActor () async -> Void
    ) {
        pending[itemId]?.task.cancel()

        let pendingId = UUID()
        let task = Task { @MainActor [weak self] in
            try? await Task.sleep(for: window)
            guard !Task.isCancelled, let self, pending[itemId]?.id == pendingId else { return }
            pending[itemId]?.canUndo = false
            await delete()
            try? await Task.sleep(for: .seconds(AppMotion.Duration.listDropsTheRow))
            guard pending[itemId]?.id == pendingId else { return }
            pending[itemId] = nil
        }

        pending[itemId] = Pending(id: pendingId, itemId: itemId, name: name, scheduledAt: Date(), task: task)
    }

    @MainActor
    func undo(_ itemId: String) {
        guard let p = pending[itemId], p.canUndo else { return }
        pending[itemId] = nil
        p.task.cancel()
    }
}
