import Foundation
import OSLog

@Observable
final nonisolated class DiaryDeletionCoordinator {

    struct Pending: Identifiable {

        let id: UUID
        let entryId: String
        let entrySnapshot: DiaryEntry
        let foodName: String
        let scheduledAt: Date
        let task: Task<Void, Never>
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
        pending.values.max { $0.scheduledAt < $1.scheduledAt }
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

        if let existing = pending[entryId] {
            existing.task.cancel()
        }

        let pendingId = UUID()
        let scheduledAt = Date()

        let task = Task { @MainActor in
            do {
                try await Task.sleep(for: window)
            } catch {
                self.pending.removeValue(forKey: entryId)
                return
            }

            if Task.isCancelled {
                self.pending.removeValue(forKey: entryId)
                return
            }

            do {
                try await repo.deleteEntry(id: entryId, uid: uid)
                Self.logger.notice("[Diary] scheduleDeletion committed id=\(entryId, privacy: .private)")
            } catch {
                Self.logger
                    .error(
                        "[Diary] scheduleDeletion failed, retrying once: id=\(entryId, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                    )
                do {
                    try await repo.deleteEntry(id: entryId, uid: uid)
                    Self.logger
                        .notice("[Diary] scheduleDeletion committed on retry id=\(entryId, privacy: .private)")
                } catch {
                    Self.logger
                        .error(
                            "[Diary] scheduleDeletion retry failed (giving up, leaving row removed locally): id=\(entryId, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                        )
                }
            }
            self.pending.removeValue(forKey: entryId)
        }

        pending[entryId] = Pending(
            id: pendingId,
            entryId: entryId,
            entrySnapshot: entry,
            foodName: foodName,
            scheduledAt: scheduledAt,
            task: task
        )
    }

    @MainActor
    func undo(entryId: String) {
        guard let p = pending.removeValue(forKey: entryId) else { return }
        p.task.cancel()
    }
}
