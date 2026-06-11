import Foundation
import OSLog

@Observable
final nonisolated class RecipeDeletionCoordinator {

    struct Pending: Identifiable {

        let id: UUID
        let dishId: String
        let dishName: String
        let scheduledAt: Date
        let task: Task<Void, Never>
    }

    private static let logger: Logger = .caloriest(.recipe)

    private(set) var pending: [String: Pending] = [:]

    init() {
        Self.logger.info("[Recipe] RecipeDeletionCoordinator.init")
    }

    deinit {
        Self.logger
            .info("[Recipe] RecipeDeletionCoordinator.deinit cancelling pending=\(self.pending.count, privacy: .public)")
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
        of dish: Dish,
        repo: any DishRepositoryProtocol,
        uid: String,
        window: Duration = .seconds(4)
    ) {
        guard let dishId = dish.id else {
            Self.logger.fault("[Recipe] scheduleDeletion missing dish.id name=\(dish.name, privacy: .private)")
            return
        }

        if let existing = pending[dishId] {
            Self.logger.info("[Recipe] scheduleDeletion cancelling earlier pending dishId=\(dishId, privacy: .private)")
            existing.task.cancel()
        }

        Self.logger
            .info("[Recipe] scheduleDeletion dishId=\(dishId, privacy: .private) name=\(dish.name, privacy: .private)")

        let pendingId = UUID()
        let scheduledAt = Date()

        let task = Task { @MainActor in
            do {
                try await Task.sleep(for: window)
            } catch {
                Self.logger.info("[Recipe] scheduleDeletion undone dishId=\(dishId, privacy: .private)")
                self.removePending(dishId: dishId, ifMatches: pendingId)
                return
            }

            if Task.isCancelled {
                Self.logger.info("[Recipe] scheduleDeletion cancelled after sleep dishId=\(dishId, privacy: .private)")
                self.removePending(dishId: dishId, ifMatches: pendingId)
                return
            }

            do {
                try await repo.deleteDish(id: dishId, uid: uid)
                Self.logger.notice("[Recipe] scheduleDeletion committed dishId=\(dishId, privacy: .private)")
            } catch {
                Self.logger
                    .error(
                        "[Recipe] scheduleDeletion failed, retrying once: dishId=\(dishId, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                    )
                do {
                    try await repo.deleteDish(id: dishId, uid: uid)
                    Self.logger.notice("[Recipe] scheduleDeletion committed on retry dishId=\(dishId, privacy: .private)")
                } catch {
                    Self.logger
                        .error(
                            "[Recipe] scheduleDeletion retry failed (giving up, leaving row removed locally): dishId=\(dishId, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                        )
                }
            }
            self.removePending(dishId: dishId, ifMatches: pendingId)
        }

        pending[dishId] = Pending(
            id: pendingId,
            dishId: dishId,
            dishName: dish.name,
            scheduledAt: scheduledAt,
            task: task
        )
    }

    @MainActor
    private func removePending(dishId: String, ifMatches pendingId: UUID) {
        guard pending[dishId]?.id == pendingId else { return }
        pending.removeValue(forKey: dishId)
    }

    @MainActor
    func undo(dishId: String) {
        guard let p = pending.removeValue(forKey: dishId) else { return }
        Self.logger.info("[Recipe] undo dishId=\(dishId, privacy: .private)")
        p.task.cancel()
    }
}
