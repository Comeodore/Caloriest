import Foundation
import OSLog

nonisolated enum SearchError: Error, Equatable {
    case offline
    case unreachable
    case generic

    init(_ source: FoodSearchError) {
        switch source {
        case .offline: self = .offline
        case .proxyUnavailable: self = .unreachable
        case .rateLimited, .malformed, .unknown: self = .generic
        }
    }

    var message: String {
        switch self {
        case .offline:
            "You're offline. Library and Recent still work."
        case .unreachable:
            "Couldn't reach the food service. Try again."
        case .generic:
            "Couldn't load results. Try again."
        }
    }
}

nonisolated enum AISuggestionState: Equatable {
    case idle
    case loading
    case loaded(SelectedFood)
    case notFound
    case rateLimited
    case failed
}

@Observable
final nonisolated class SearchViewModel {

    private static let logger: Logger = .caloriest(.addFood)

    var typed: String = ""
    var committedQuery: String = ""
    var searched: Bool = false
    var tab: SearchTab = .library
    var remoteResults: [FoodSearchHit] = []
    var searchLoading: Bool = false
    var searchError: SearchError?
    var aiState: AISuggestionState = .idle

    private let imageWarmer: FoodImageWarming
    private var searchTask: Task<Void, Never>?
    private var aiTask: Task<Void, Never>?

    init(imageWarmer: FoodImageWarming = FoodImageWarmer()) {
        self.imageWarmer = imageWarmer
        Self.logger.info("[AddFood] SearchViewModel.init")
    }

    func clear() {
        Self.logger.info("[AddFood] SearchView.clear")
        searchTask?.cancel()
        searchTask = nil
        aiTask?.cancel()
        aiTask = nil
        typed = ""
        searched = false
        remoteResults = []
        searchError = nil
        aiState = .idle
    }

    func onTabChange(_ next: SearchTab) {
        guard next != tab else { return }
        Self.logger.info("[AddFood] SearchView.tabChange: \(self.tab.rawValue, privacy: .public) → \(next.rawValue, privacy: .public)")
        tab = next
    }

    func runSearch(client: FoodSearchClientProtocol) {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        searchTask?.cancel()
        aiTask?.cancel()
        committedQuery = trimmed
        searched = true
        searchLoading = true
        searchError = nil
        aiState = .loading

        Self.logger.info("[AddFood] SearchView.runSearch start query.length=\(trimmed.count, privacy: .public)")
        Self.logger.info("[AddFood] SearchView.aiLookup start query.length=\(trimmed.count, privacy: .public)")

        searchTask = Task { [weak self] in
            await self?.executeSearch(client: client, query: trimmed)
        }
        aiTask = Task { [weak self] in
            await self?.executeAILookup(client: client, query: trimmed)
        }
    }

    func selectRemote(hit: FoodSearchHit, client: FoodSearchClientProtocol) async -> SelectedFood? {
        Self.logger.info("[AddFood] SearchView.selectRemote slug=\(hit.slug, privacy: .public)")
        do {
            guard let product = try await client.product(slug: hit.slug, name: hit.name, brand: hit.brand) else {
                Self.logger.info("[AddFood] SearchView.selectRemote miss slug=\(hit.slug, privacy: .public)")
                return nil
            }
            guard product.found else {
                Self.logger.info("[AddFood] SearchView.selectRemote not found slug=\(hit.slug, privacy: .public)")
                return nil
            }
            return Self.makeSelectedFood(hit: hit, product: product)
        } catch is CancellationError {
            Self.logger.info("[AddFood] SearchView.selectRemote cancelled slug=\(hit.slug, privacy: .public)")
            return nil
        } catch {
            Self.logger
                .warning(
                    "[AddFood] SearchView.selectRemote error slug=\(hit.slug, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                )
            return nil
        }
    }

    private func executeSearch(client: FoodSearchClientProtocol, query: String) async {
        do {
            let hits = try await client.search(query: query, page: 0)
            try Task.checkCancellation()
            await imageWarmer.warm(urls: FoodImagePrefetcher.imageURLs(from: hits, limit: 8), deadline: 0.6)
            try Task.checkCancellation()
            remoteResults = hits
            searchLoading = false
            Self.logger.info("[AddFood] SearchView.runSearch success count=\(hits.count, privacy: .public)")
        } catch is CancellationError {
            Self.logger.info("[AddFood] SearchView.runSearch cancelled")
        } catch let food as FoodSearchError {
            searchError = SearchError(food)
            remoteResults = []
            searchLoading = false
            Self.logger.warning("[AddFood] SearchView.runSearch FoodSearchError: \(String(describing: food), privacy: .public)")
        } catch {
            searchError = .generic
            remoteResults = []
            searchLoading = false
            Self.logger.error("[AddFood] SearchView.runSearch error: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func executeAILookup(client: FoodSearchClientProtocol, query: String) async {
        do {
            let product = try await client.aiLookup(query: query)
            try Task.checkCancellation()
            guard let product else {
                aiState = .notFound
                Self.logger.info("[AddFood] SearchView.aiLookup notFound")
                return
            }
            guard let selected = Self.makeAISelectedFood(query: query, product: product) else {
                aiState = .failed
                return
            }
            aiState = .loaded(selected)
            Self.logger.info("[AddFood] SearchView.aiLookup success name=\(product.name ?? "—", privacy: .public)")
        } catch is CancellationError {
            Self.logger.info("[AddFood] SearchView.aiLookup cancelled")
        } catch FoodSearchError.rateLimited {
            aiState = .rateLimited
            Self.logger.warning("[AddFood] SearchView.aiLookup rateLimited")
        } catch {
            aiState = .failed
            Self.logger.warning("[AddFood] SearchView.aiLookup failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    nonisolated static func makeSelectedFood(hit: FoodSearchHit, product: FoodProduct) -> SelectedFood? {
        guard let source = product.source.flatMap(FoodSource.init(rawValue:)) else {
            logger
                .error(
                    "[AddFood] SearchView.makeSelectedFood dropped: unparseable source=\(product.source ?? "nil", privacy: .public) slug=\(hit.slug, privacy: .public)"
                )
            return nil
        }
        let macros = CachedMacros(
            kcal: product.per100g.kcal ?? 0,
            p: product.per100g.protein ?? 0,
            f: product.per100g.fat ?? 0,
            c: product.per100g.carbs ?? 0
        )
        return SelectedFood(
            name: product.name ?? hit.name,
            brand: product.brand ?? hit.brand,
            per100g: macros,
            defaultServingG: product.defaultServingG,
            servingName: nil,
            emoji: product.emoji,
            imageURL: product.imageURL,
            isLiquid: product.isLiquid ?? hit.isLiquid ?? false,
            source: source,
            provenance: .remote(slug: product.slug ?? hit.slug, barcode: product.barcode)
        )
    }

    nonisolated static func makeAISelectedFood(query: String, product: FoodProduct) -> SelectedFood? {
        guard let source = product.source.flatMap(FoodSource.init(rawValue:)) else {
            logger
                .error("[AddFood] SearchView.makeAISelectedFood dropped: unparseable source=\(product.source ?? "nil", privacy: .public)")
            return nil
        }
        let macros = CachedMacros(
            kcal: product.per100g.kcal ?? 0,
            p: product.per100g.protein ?? 0,
            f: product.per100g.fat ?? 0,
            c: product.per100g.carbs ?? 0
        )
        return SelectedFood(
            name: product.name ?? query,
            brand: product.brand,
            per100g: macros,
            defaultServingG: product.defaultServingG,
            servingName: product.servingName,
            emoji: product.emoji,
            imageURL: product.imageURL,
            isLiquid: product.isLiquid ?? false,
            source: source,
            provenance: .remote(slug: product.slug ?? "", barcode: product.barcode)
        )
    }
}
