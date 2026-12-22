import Foundation
import OSLog

@Observable
final nonisolated class FoodSearchEngine {

    private static let logger: Logger = .caloriest(.addFood)

    var typed: String
    private(set) var committedQuery: String
    private(set) var searched: Bool
    private(set) var loading: Bool
    private(set) var results: [FoodSearchHit] = []
    private(set) var partial = false
    private(set) var searchError: ProxyError?
    private(set) var aiState: AISuggestionState

    private let imageWarmer: FoodImageWarming
    private(set) var searchTask: Task<Void, Never>?
    private(set) var aiTask: Task<Void, Never>?

    init(seed: String = "", imageWarmer: FoodImageWarming = FoodImageWarmer()) {
        let query = seed.trimmed
        typed = query
        committedQuery = query
        searched = !query.isEmpty
        loading = !query.isEmpty
        aiState = query.isEmpty ? .idle : .gated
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
        partial = false
        searchError = nil
        aiState = .idle
    }

    func runSeededSearch(client: FoodSearchClientProtocol) {
        guard loading, searchTask == nil else { return }
        search(committedQuery, client: client)
    }

    func runSearch(client: FoodSearchClientProtocol) {
        search(typed.trimmed, client: client)
    }

    func retrySearch(client: FoodSearchClientProtocol) {
        search(committedQuery, keepingEstimate: true, client: client)
    }

    func runAILookup(client: FoodSearchClientProtocol) {
        switch aiState {
        case .gated, .failed: break
        case .idle, .loading, .loaded, .notFound: return
        }
        let query = committedQuery
        guard !query.isEmpty else { return }
        aiTask?.cancel()
        aiState = .loading
        aiTask = Task { [weak self] in
            await self?.executeAILookup(client: client, query: query)
        }
    }

    func cancelAILookup() {
        guard aiState == .loading else { return }
        aiTask?.cancel()
        aiTask = nil
        aiState = .gated
    }

    private func search(_ query: String, keepingEstimate: Bool = false, client: FoodSearchClientProtocol) {
        guard !query.isEmpty else { return }
        searchTask?.cancel()
        committedQuery = query
        searched = true
        loading = true
        results = []
        partial = false
        searchError = nil
        if !keepingEstimate {
            aiTask?.cancel()
            aiState = .gated
        }
        searchTask = Task { [weak self] in
            await self?.executeSearch(client: client, query: query)
        }
    }

    private func executeSearch(client: FoodSearchClientProtocol, query: String) async {
        do {
            let page = try await client.search(query: query, page: 0)
            try Task.checkCancellation()
            await imageWarmer.warm(urls: FoodImagePrefetcher.imageURLs(from: page.items, limit: 8), deadline: 0.6)
            try Task.checkCancellation()
            results = page.items
            partial = page.partial
            loading = false
        } catch is CancellationError {
        } catch {
            let failure = ProxyError(error)
            searchError = failure
            loading = false
            Self.logger.warning("[Search] run failed: \(String(describing: failure), privacy: .public)")
        }
    }

    private func executeAILookup(client: FoodSearchClientProtocol, query: String) async {
        do {
            let product = try await client.aiLookup(query: query)
            try Task.checkCancellation()
            guard let product, product.found else {
                aiState = .notFound
                return
            }
            guard let selected = SearchViewModel.makeAISelectedFood(query: query, product: product) else {
                aiState = .failed(.malformed)
                return
            }
            aiState = .loaded(selected)
        } catch is CancellationError {
        } catch {
            let failure = ProxyError(error)
            aiState = .failed(failure)
            Self.logger.warning("[Search] estimate failed: \(String(describing: failure), privacy: .public)")
        }
    }
}
