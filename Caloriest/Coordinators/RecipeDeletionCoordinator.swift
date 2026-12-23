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
        var canUndo = true
    }

    private static let logger: Logger = .caloriest(.recipe)

    private(set) var pending: [String: Pending] = [:]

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
        pending.values.filter(\.canUndo).max { $0.scheduledAt < $1.scheduledAt }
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

        pending[dishId]?.task.cancel()

        let pendingId = UUID()
        let imageCleanup = imageCleanup(imageURL: dish.imageURL, repo: repo, uid: uid)
        let task = Task { @MainActor [weak self] in
            try? await Task.sleep(for: window)
            guard !Task.isCancelled, let self, pending[dishId]?.id == pendingId else { return }
            pending[dishId]?.canUndo = false
            do {
                try await repo.deleteDish(id: dishId, uid: uid, acknowledged: imageCleanup)
            } catch {
                Self.logger
                    .error(
                        "[Recipe] scheduleDeletion failed dishId=\(dishId, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                    )
            }
            try? await Task.sleep(for: .seconds(AppMotion.Duration.listDropsTheRow))
            guard pending[dishId]?.id == pendingId else { return }
            pending[dishId] = nil
        }

        pending[dishId] = Pending(
            id: pendingId,
            dishId: dishId,
            dishName: dish.name,
            scheduledAt: Date(),
            task: task
        )
    }

    private func imageCleanup(
        imageURL: String?,
        repo: any DishRepositoryProtocol,
        uid: String
    ) -> @Sendable () -> Void {
        guard let imageId = RecipeImageURL.id(from: imageURL) else { return {} }
        let repository = imageRepository
        return {
            Task {
                guard await !repo.isPhotoInUse(id: imageId, uid: uid) else { return }
                await repository.delete(id: imageId)
            }
        }
    }

    @MainActor
    func undo(dishId: String) {
        guard let p = pending[dishId], p.canUndo else { return }
        pending[dishId] = nil
        p.task.cancel()
    }
}
