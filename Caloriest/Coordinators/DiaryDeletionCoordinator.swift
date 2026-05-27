import CaloriestShared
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

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Diary.Delete")

    private(set) var pending: [String: Pending] = [:]

    init() {
        Self.logger.info("[Diary] DiaryDeletionCoordinator.init")
    }

    deinit {
        Self.logger.info("[Diary] DiaryDeletionCoordinator.deinit cancelling pending=\(self.pending.count, privacy: .public)")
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
            Self.logger
                .info("[Diary] scheduleDeletion cancelling earlier pending id=\(entryId, privacy: .private)")
            existing.task.cancel()
        }

        Self.logger
            .info(
                "[Diary] scheduleDeletion id=\(entryId, privacy: .private) meal=\(entry.meal.rawValue, privacy: .public) foodName=\(foodName, privacy: .private)"
            )

        let pendingId = UUID()
        let scheduledAt = Date()

        let task = Task { @MainActor in
            do {
                try await Task.sleep(for: window)
            } catch {
                Self.logger
                    .info("[Diary] scheduleDeletion undone id=\(entryId, privacy: .private)")
                self.pending.removeValue(forKey: entryId)
                return
            }

            if Task.isCancelled {
                Self.logger.info("[Diary] scheduleDeletion cancelled after sleep id=\(entryId, privacy: .private)")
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
        Self.logger.info("[Diary] undo id=\(entryId, privacy: .private)")
        p.task.cancel()
    }
}
