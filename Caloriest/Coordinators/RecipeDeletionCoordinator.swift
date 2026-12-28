import Foundation
import OSLog

@Observable
final nonisolated class RecipeDeletionCoordinator {

    private static let logger: Logger = .caloriest(.recipe)

    private let deletions = UndoableDeletions()
    private let imageRepository: RecipeImageRepositoryProtocol

    init(imageRepository: RecipeImageRepositoryProtocol = RepositoryFactory.recipeImageRepository()) {
        self.imageRepository = imageRepository
    }

    var pending: [String: UndoableDeletions.Pending] {
        deletions.pending
    }

    @MainActor
    var visibleToast: UndoableDeletions.Pending? {
        deletions.visibleToast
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
        let imageCleanup = imageCleanup(imageURL: dish.imageURL, repo: repo, uid: uid)
        deletions.schedule(dishId, name: dish.name, window: window) {
            do {
                try await repo.deleteDish(id: dishId, uid: uid, acknowledged: imageCleanup)
            } catch {
                Self.logger
                    .error(
                        "[Recipe] scheduleDeletion failed dishId=\(dishId, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                    )
            }
        }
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
        deletions.undo(dishId)
    }
}
