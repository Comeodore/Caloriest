import Foundation
import OSLog

@Observable
final nonisolated class ShareImportCoordinator {

    enum State: Equatable {
        case idle
        case loading
        case pending(SharedRecipes)
        case failed(SharedRecipeError)
    }

    private static let logger: Logger = .caloriest(.sharing)

    private(set) var state: State = .idle
    private(set) var pendingToken: String?
    private(set) var finishedImports: Int = 0
    private var fetching: Task<Void, Never>?

    private let repository: SharedRecipeRepositoryProtocol

    init(repository: SharedRecipeRepositoryProtocol = RepositoryFactory.sharedRecipeRepository()) {
        self.repository = repository
    }

    var hasPendingImport: Bool {
        switch state {
        case .idle: false
        case .loading, .pending, .failed: true
        }
    }

    func signedIn() {
        guard state == .failed(.request(.signInAgain)) else { return }
        retry()
    }

    @discardableResult
    func handleIncoming(url: URL) -> Bool {
        guard let token = RecipeShareLinkBuilder.parseImportToken(url) else {
            return false
        }
        fetch(token: token)
        return true
    }

    func retry() {
        guard let token = pendingToken else {
            return
        }
        fetch(token: token)
    }

    func finish() {
        clear()
        finishedImports += 1
    }

    func clear() {
        fetching?.cancel()
        state = .idle
        pendingToken = nil
    }

    private func fetch(token: String) {
        pendingToken = token
        state = .loading
        fetching?.cancel()
        fetching = Task { @MainActor in
            do {
                let shared = try await repository.invitation(token: token)
                guard !Task.isCancelled else { return }
                state = .pending(shared)
            } catch is CancellationError {
            } catch {
                guard !Task.isCancelled else { return }
                let failure = SharedRecipeError(error)
                Self.logger.error("[Sharing] import fetch failed: \(String(describing: failure), privacy: .public)")
                state = .failed(failure)
            }
        }
    }
}
