import Foundation
import OSLog

@Observable
final nonisolated class DiaryDeletionCoordinator {

    private static let logger: Logger = .caloriest(.diaryDelete)

    private let deletions = UndoableDeletions()

    var pending: [String: UndoableDeletions.Pending] {
        deletions.pending
    }

    @MainActor
    var visibleToast: UndoableDeletions.Pending? {
        deletions.visibleToast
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
        deletions.schedule(entryId, name: foodName, window: window) {
            do {
                try await repo.deleteEntry(id: entryId, uid: uid)
            } catch {
                Self.logger
                    .error(
                        "[Diary] scheduleDeletion failed id=\(entryId, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                    )
            }
        }
    }

    @MainActor
    func undo(entryId: String) {
        deletions.undo(entryId)
    }
}
