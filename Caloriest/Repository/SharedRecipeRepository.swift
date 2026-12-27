import CaloriestStore
import Foundation
import OSLog

nonisolated enum SharedRecipeError: Error, Equatable {
    case request(ProxyError)
    case notFound
    case tooManyPeople

    init(_ error: Error) {
        self = (error as? SharedRecipeError) ?? .request(ProxyError(error))
    }

    var message: String {
        switch self {
        case .notFound: String(localized: "Ask the sender for a new link.")
        case .tooManyPeople: String(localized: "Too many people have this recipe already.")
        case .request(.offline): String(localized: "Connect to the internet, then try again.")
        case let .request(failure): failure.message
        }
    }

    var canBeTriedAgain: Bool {
        if case .request = self { return true }
        return false
    }
}

protocol SharedRecipeRepositoryProtocol {

    func invite(to dishes: [Dish]) async throws -> URL
    func invitation(token: String) async throws -> SharedRecipes
    func accept(token: String) async throws
}

struct SharedRecipeRepository: SharedRecipeRepositoryProtocol {

    nonisolated static let logger: Logger = .caloriest(.repositorySharedRecipe)

    private let client: RecipeShareClientProtocol
    private let tokenProvider: @Sendable () async throws -> String?
    private let sync: @Sendable () async -> ProxyError?

    nonisolated init(
        client: RecipeShareClientProtocol = RecipeShareClient(),
        tokenProvider: @escaping @Sendable () async throws -> String? = SessionToken.current,
        sync: @escaping @Sendable () async -> ProxyError? = Self.sync
    ) {
        self.client = client
        self.tokenProvider = tokenProvider
        self.sync = sync
    }

    func invite(to dishes: [Dish]) async throws -> URL {
        try await perform("invite") { bearer in
            if let failure = await sync() { throw failure }
            let token = try await client.invite(to: dishes.compactMap(\.id).map { $0.lowercased() }, bearer: bearer)
            guard let url = RecipeShareLinkBuilder.universalLink(token: token) else { throw ProxyError.malformed }
            return url
        }
    }

    func invitation(token: String) async throws -> SharedRecipes {
        try await perform("invitation") { try await client.invitation(token: token, bearer: $0) }
    }

    func accept(token: String) async throws {
        try await perform("accept") { bearer in
            if let failure = await sync() { throw failure }
            try await client.accept(token: token, bearer: bearer)
        }
        _ = await sync()
    }

    @MainActor
    private static func sync() async -> ProxyError? {
        guard SyncScheduler.shared.isRunning else { return nil }
        guard let report = await SyncScheduler.shared.refresh() else { return .unreachable }
        return switch report.stop {
        case .finished: nil
        case .signInNeeded, .accountDeleted: .signInAgain
        case .unavailable, .serverBehind, .copyRefused, .appTooOld: SyncScheduler.shared.isOnline ? .unreachable : .offline
        }
    }

    private func perform<Value>(_ what: String, _ request: (String) async throws -> Value) async throws -> Value {
        do {
            guard let bearer = try await tokenProvider() else { throw ProxyError.signInAgain }
            let value = try await request(bearer)
            Self.logger.notice("[SharedRecipe] \(what, privacy: .public) done")
            return value
        } catch where error.isCancellation {
            throw CancellationError()
        } catch {
            let failure: SharedRecipeError = switch ProxyError(error) {
            case .refused(status: 404): .notFound
            case .refused(status: 409): .tooManyPeople
            case let other: .request(other)
            }
            Self.logger.error("[SharedRecipe] \(what, privacy: .public) failed: \(String(describing: failure), privacy: .public)")
            throw failure
        }
    }
}
