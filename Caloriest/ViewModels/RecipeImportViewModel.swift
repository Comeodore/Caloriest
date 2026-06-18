import Foundation
import OSLog

@Observable
final nonisolated class RecipeImportViewModel {

    nonisolated enum State: Equatable {
        case ready
        case importing
        case done(added: Int, total: Int)
        case failed
    }

    private static let logger: Logger = .caloriest(.sharing)

    private(set) var state: State = .ready

    private let repository: DishRepositoryProtocol

    init(repository: DishRepositoryProtocol = RepositoryFactory.dishRepository()) {
        self.repository = repository
    }

    func importDishes(_ dishes: [Dish], existing: [Dish], uid: String) async {
        guard !dishes.isEmpty else {
            Self.logger.error("[Sharing] ImportVM.import called with empty dishes")
            state = .failed
            return
        }
        Self.logger
            .info(
                "[Sharing] ImportVM.import start recipes=\(dishes.count, privacy: .public) existing=\(existing.count, privacy: .public) uid=\(uid, privacy: .private)"
            )
        state = .importing
        do {
            let added = try await repository.importDishes(dishes, existing: existing, uid: uid)
            Self.logger
                .notice("[Sharing] ImportVM.import committed added=\(added, privacy: .public) total=\(dishes.count, privacy: .public)")
            state = .done(added: added, total: dishes.count)
        } catch {
            Self.logger.error("[Sharing] ImportVM.import failed reason=\(error.localizedDescription, privacy: .public)")
            state = .failed
        }
    }
}
