import Foundation

@Observable
final nonisolated class RecipeImportViewModel {

    nonisolated enum State: Equatable {
        case ready
        case importing
        case done
        case failed(SharedRecipeError)
    }

    let token: String
    let shared: SharedRecipes

    private(set) var state: State

    private let repository: SharedRecipeRepositoryProtocol

    init(
        token: String,
        shared: SharedRecipes,
        repository: SharedRecipeRepositoryProtocol = RepositoryFactory.sharedRecipeRepository()
    ) {
        self.token = token
        self.shared = shared
        self.repository = repository
        state = shared.newCount == 0 ? .done : .ready
    }

    var note: String? {
        if case let .failed(error) = state { return error.message }
        guard shared.newCount < shared.offers.count else { return nil }
        if shared.newCount > 0 { return String(localized: "You already have the others.") }
        let isOne = shared.offers.count == 1
        if shared.offers.allSatisfy({ $0.standing == .yours }) {
            return isOne ? String(localized: "This is your recipe.") : String(localized: "These are your recipes.")
        }
        return isOne ? String(localized: "You already have this recipe.") : String(localized: "You already have these recipes.")
    }

    @MainActor
    func add() async -> Bool {
        guard state != .importing, state != .done else { return false }
        state = .importing
        do {
            try await repository.accept(token: token)
            state = .done
            return true
        } catch is CancellationError {
            state = .ready
        } catch {
            state = .failed(SharedRecipeError(error))
        }
        return false
    }
}
