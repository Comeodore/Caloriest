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
    private(set) var imageCleanupTask: Task<Void, Never>?

    private let imageRepository: RecipeImageRepositoryProtocol

    init(imageRepository: RecipeImageRepositoryProtocol = RepositoryFactory.recipeImageRepository()) {
        self.imageRepository = imageRepository
    }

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
            existing.task.cancel()
        }

        let pendingId = UUID()
        let scheduledAt = Date()
        let imageURL = dish.imageURL

        let task = Task { @MainActor in
            do {
                try await Task.sleep(for: window)
            } catch {
                self.removePending(dishId: dishId, ifMatches: pendingId)
                return
            }

            if Task.isCancelled {
                self.removePending(dishId: dishId, ifMatches: pendingId)
                return
            }

            if await Self.commitDeletion(dishId: dishId, repo: repo, uid: uid) {
                self.scheduleImageCleanup(imageURL: imageURL)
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
    private func scheduleImageCleanup(imageURL: String?) {
        guard let imageId = RecipeImageURL.id(from: imageURL) else { return }
        let repository = imageRepository
        imageCleanupTask = Task {
            await repository.delete(id: imageId)
        }
    }

    @MainActor
    private static func commitDeletion(dishId: String, repo: any DishRepositoryProtocol, uid: String) async -> Bool {
        do {
            try await repo.deleteDish(id: dishId, uid: uid)
            logger.notice("[Recipe] scheduleDeletion committed dishId=\(dishId, privacy: .private)")
            return true
        } catch {
            logger
                .error(
                    "[Recipe] scheduleDeletion failed, retrying once: dishId=\(dishId, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                )
        }
        do {
            try await repo.deleteDish(id: dishId, uid: uid)
            logger.notice("[Recipe] scheduleDeletion committed on retry dishId=\(dishId, privacy: .private)")
            return true
        } catch {
            logger
                .error(
                    "[Recipe] scheduleDeletion retry failed (giving up, leaving row removed locally): dishId=\(dishId, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                )
            return false
        }
    }

    @MainActor
    private func removePending(dishId: String, ifMatches pendingId: UUID) {
        guard pending[dishId]?.id == pendingId else { return }
        pending.removeValue(forKey: dishId)
    }

    @MainActor
    func undo(dishId: String) {
        guard let p = pending.removeValue(forKey: dishId) else { return }
        p.task.cancel()
    }
}
