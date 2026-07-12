import Foundation
import OSLog

@Observable
final nonisolated class ShareImportCoordinator {

    enum Reason: Equatable {
        case notFound
        case expired
        case malformed
    }

    enum State: Equatable {
        case idle
        case loading
        case pending([Dish])
        case failed(Reason)
    }

    private static let logger: Logger = .caloriest(.sharing)

    private(set) var state: State = .idle
    private(set) var pendingToken: String?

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

    var isRetryable: Bool {
        state == .failed(.notFound)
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

    func clear() {
        state = .idle
        pendingToken = nil
    }

    private func fetch(token: String) {
        pendingToken = token
        state = .loading
        Task { @MainActor in
            do {
                let dishes = try await repository.fetch(token: token)
                state = .pending(dishes)
            } catch let error as SharedRecipeError {
                let reason = Self.reason(for: error)
                Self.logger.error("[Sharing] import fetch failed reason=\(String(describing: reason), privacy: .public)")
                state = .failed(reason)
            } catch {
                Self.logger.error("[Sharing] import fetch failed reason=\(error.localizedDescription, privacy: .public)")
                state = .failed(.malformed)
            }
        }
    }

    private static func reason(for error: SharedRecipeError) -> Reason {
        switch error {
        case .notFound, .offline, .unauthenticated:
            .notFound
        case .expired:
            .expired
        case .malformed, .invalidPayload:
            .malformed
        }
    }
}
