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
        state = .importing
        do {
            let added = try await repository.importDishes(dishes, existing: existing, uid: uid)
            state = .done(added: added, total: dishes.count)
        } catch {
            Self.logger.error("[Sharing] ImportVM.import failed reason=\(error.localizedDescription, privacy: .public)")
            state = .failed
        }
    }
}
