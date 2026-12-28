import Foundation
import OSLog

@Observable
final nonisolated class MeasurementsDeletionCoordinator {

    private static let logger: Logger = .caloriest(.measurements)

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
        of record: BodyMeasurements,
        name: String,
        repo: any MeasurementsRepositoryProtocol,
        uid: String,
        window: Duration = .seconds(4)
    ) {
        deletions.schedule(record.id, name: name, window: window) {
            do {
                try await repo.delete(uid: uid, record: record)
            } catch {
                Self.logger
                    .error(
                        "[Measurements] scheduleDeletion failed day=\(record.id, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                    )
            }
        }
    }

    @MainActor
    func undo(recordId: String) {
        deletions.undo(recordId)
    }
}
