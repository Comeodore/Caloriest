import Foundation
import OSLog

@Observable
final nonisolated class DiaryDeletionCoordinator {

    struct Pending: Identifiable {

        let id: UUID
        let entryId: String
        let foodName: String
        let scheduledAt: Date
        let task: Task<Void, Never>
        var canUndo = true
    }

    private static let logger: Logger = .caloriest(.diaryDelete)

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
    func scheduleDeletion(
        of entry: DiaryEntry,
        foodName: String,
        repo: any DiaryRepositoryProtocol,
        uid: String,
        window: Duration = .seconds(4)
    ) {
        guard let entryId = entry.id else {
            Self.logger.fault("[Diary] scheduleDeletion missing entry.id meal=\(entry.meal.rawValue, privacy: .public)")
            return
        }

        pending[entryId]?.task.cancel()

        let pendingId = UUID()
        let task = Task { @MainActor [weak self] in
            try? await Task.sleep(for: window)
            guard !Task.isCancelled, let self, pending[entryId]?.id == pendingId else { return }
            pending[entryId]?.canUndo = false
            do {
                try await repo.deleteEntry(id: entryId, uid: uid)
            } catch {
                Self.logger
                    .error(
                        "[Diary] scheduleDeletion failed id=\(entryId, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                    )
            }
            try? await Task.sleep(for: .seconds(AppMotion.Duration.listDropsTheRow))
            guard pending[entryId]?.id == pendingId else { return }
            pending[entryId] = nil
        }

        pending[entryId] = Pending(
            id: pendingId,
            entryId: entryId,
            foodName: foodName,
            scheduledAt: Date(),
            task: task
        )
    }

    @MainActor
    func undo(entryId: String) {
        guard let p = pending[entryId], p.canUndo else { return }
        pending[entryId] = nil
        p.task.cancel()
    }
}
