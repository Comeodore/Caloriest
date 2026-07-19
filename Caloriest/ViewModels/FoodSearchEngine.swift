import Foundation
import OSLog

@Observable
final nonisolated class FoodSearchEngine {

    var typed: String = ""
    var committedQuery: String = ""
    var searched: Bool = false
    var loading: Bool = false
    var results: [FoodSearchHit] = []
    var searchError: SearchError?
    var aiState: AISuggestionState = .idle

    private let logger: Logger
    private let searchScope: String
    private let aiScope: String
    private let aiRequiresFound: Bool
    private let imageWarmer: FoodImageWarming
    private var searchTask: Task<Void, Never>?
    private var aiTask: Task<Void, Never>?

    init(
        logger: Logger,
        searchScope: String,
        aiScope: String,
        aiRequiresFound: Bool,
        imageWarmer: FoodImageWarming
    ) {
        self.logger = logger
        self.searchScope = searchScope
        self.aiScope = aiScope
        self.aiRequiresFound = aiRequiresFound
        self.imageWarmer = imageWarmer
    }

    func clear() {
        searchTask?.cancel()
        searchTask = nil
        aiTask?.cancel()
        aiTask = nil
        typed = ""
        searched = false
        loading = false
        results = []
        searchError = nil
        aiState = .idle
    }

    func runSearch(client: FoodSearchClientProtocol) {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        searchTask?.cancel()
        aiTask?.cancel()
        committedQuery = trimmed
        searched = true
        loading = true
        results = []
        searchError = nil
        aiState = .gated

        searchTask = Task { [weak self] in
            await self?.executeSearch(client: client, query: trimmed)
        }
    }

    func runAILookup(client: FoodSearchClientProtocol) {
        guard aiState == .gated else { return }
        let query = committedQuery
        guard !query.isEmpty else { return }
        aiTask?.cancel()
        aiState = .loading
        aiTask = Task { [weak self] in
            await self?.executeAILookup(client: client, query: query)
        }
    }

    private func executeSearch(client: FoodSearchClientProtocol, query: String) async {
        do {
            let hits = try await client.search(query: query, page: 0)
            try Task.checkCancellation()
            await imageWarmer.warm(urls: FoodImagePrefetcher.imageURLs(from: hits, limit: 8), deadline: 0.6)
            try Task.checkCancellation()
            results = hits
            loading = false
        } catch is CancellationError {
        } catch let food as FoodSearchError {
            searchError = SearchError(food)
            results = []
            loading = false
            logger.warning("\(self.searchScope, privacy: .public) FoodSearchError: \(String(describing: food), privacy: .public)")
        } catch {
            searchError = .generic
            results = []
            loading = false
            logger.error("\(self.searchScope, privacy: .public) error: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func executeAILookup(client: FoodSearchClientProtocol, query: String) async {
        do {
            let product = try await client.aiLookup(query: query)
            try Task.checkCancellation()
            guard let product, !aiRequiresFound || product.found else {
                aiState = .notFound
                return
            }
            guard let selected = SearchViewModel.makeAISelectedFood(query: query, product: product) else {
                aiState = .failed
                return
            }
            aiState = .loaded(selected)
        } catch is CancellationError {
        } catch FoodSearchError.rateLimited {
            aiState = .rateLimited
            logger.warning("\(self.aiScope, privacy: .public) rateLimited")
        } catch {
            aiState = .failed
            logger.warning("\(self.aiScope, privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
