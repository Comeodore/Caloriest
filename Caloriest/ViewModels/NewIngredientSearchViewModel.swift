import Foundation
import OSLog

@Observable
final nonisolated class NewIngredientSearchViewModel {

    private static let logger: Logger = .caloriest(.ingredients)

    var typed: String = ""
    var committedQuery: String = ""
    var searched: Bool = false
    var dbLoading: Bool = false
    var dbResults: [FoodSearchHit] = []
    var dbError: SearchError?
    var aiState: AISuggestionState = .idle

    private let imageWarmer: FoodImageWarming
    private var searchTask: Task<Void, Never>?
    private var aiTask: Task<Void, Never>?

    init(imageWarmer: FoodImageWarming = FoodImageWarmer()) {
        self.imageWarmer = imageWarmer
        Self.logger.info("[Ingredients] NewIngredientSearchViewModel.init")
    }

    var showsMiss: Bool {
        guard searched, !dbLoading, dbResults.isEmpty, dbError == nil else { return false }
        switch aiState {
        case .notFound, .failed: return true
        case .idle, .loading, .loaded, .rateLimited: return false
        }
    }

    func clear() {
        Self.logger.info("[Ingredients] search.clear")
        searchTask?.cancel()
        searchTask = nil
        aiTask?.cancel()
        aiTask = nil
        typed = ""
        searched = false
        dbLoading = false
        dbResults = []
        dbError = nil
        aiState = .idle
    }

    func runSearch(client: FoodSearchClientProtocol) {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        searchTask?.cancel()
        aiTask?.cancel()
        committedQuery = trimmed
        searched = true
        dbLoading = true
        dbResults = []
        dbError = nil
        aiState = .loading

        Self.logger.info("[Ingredients] search.run start query.length=\(trimmed.count, privacy: .public)")
        Self.logger.info("[Ingredients] search.aiLookup start query.length=\(trimmed.count, privacy: .public)")

        searchTask = Task { [weak self] in
            await self?.executeSearch(client: client, query: trimmed)
        }
        aiTask = Task { [weak self] in
            await self?.executeAILookup(client: client, query: trimmed)
        }
    }

    func selectDB(hit: FoodSearchHit, client: FoodSearchClientProtocol) async -> Ingredient? {
        Self.logger.info("[Ingredients] search.selectDB slug=\(hit.slug, privacy: .public)")
        do {
            let product = try await client.product(slug: hit.slug, name: hit.name, brand: hit.brand)
            guard let product, product.found else {
                Self.logger.info("[Ingredients] search.selectDB miss slug=\(hit.slug, privacy: .public)")
                return nil
            }
            return Self.makeIngredient(product: product, fallbackName: hit.name, fallbackIsLiquid: hit.isLiquid)
        } catch is CancellationError {
            Self.logger.info("[Ingredients] search.selectDB cancelled slug=\(hit.slug, privacy: .public)")
            return nil
        } catch {
            Self.logger
                .warning(
                    "[Ingredients] search.selectDB error slug=\(hit.slug, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                )
            return nil
        }
    }

    func selectGemini() -> Ingredient? {
        guard case let .loaded(selected) = aiState else { return nil }
        Self.logger.info("[Ingredients] search.selectGemini name=\(selected.name, privacy: .public)")
        return Self.makeIngredient(selected: selected)
    }

    private func executeSearch(client: FoodSearchClientProtocol, query: String) async {
        do {
            let hits = try await client.search(query: query, page: 0)
            try Task.checkCancellation()
            await imageWarmer.warm(urls: FoodImagePrefetcher.imageURLs(from: hits, limit: 8), deadline: 0.6)
            try Task.checkCancellation()
            dbResults = hits
            dbLoading = false
            Self.logger.info("[Ingredients] search.run success count=\(hits.count, privacy: .public)")
        } catch is CancellationError {
            Self.logger.info("[Ingredients] search.run cancelled")
        } catch let food as FoodSearchError {
            dbError = SearchError(food)
            dbResults = []
            dbLoading = false
            Self.logger.warning("[Ingredients] search.run FoodSearchError: \(String(describing: food), privacy: .public)")
        } catch {
            dbError = .generic
            dbResults = []
            dbLoading = false
            Self.logger.error("[Ingredients] search.run error: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func executeAILookup(client: FoodSearchClientProtocol, query: String) async {
        do {
            let product = try await client.aiLookup(query: query)
            try Task.checkCancellation()
            guard let product, product.found else {
                aiState = .notFound
                Self.logger.info("[Ingredients] search.aiLookup notFound")
                return
            }
            guard let selected = SearchViewModel.makeAISelectedFood(query: query, product: product) else {
                aiState = .failed
                return
            }
            aiState = .loaded(selected)
            Self.logger.info("[Ingredients] search.aiLookup success name=\(product.name ?? "—", privacy: .public)")
        } catch is CancellationError {
            Self.logger.info("[Ingredients] search.aiLookup cancelled")
        } catch FoodSearchError.rateLimited {
            aiState = .rateLimited
            Self.logger.warning("[Ingredients] search.aiLookup rateLimited")
        } catch {
            aiState = .failed
            Self.logger.warning("[Ingredients] search.aiLookup failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    static func makeIngredient(selected: SelectedFood) -> Ingredient {
        let barcode: String? = switch selected.provenance {
        case let .remote(_, code): code
        case .ownLibrary, .custom: nil
        }
        return Ingredient(
            id: nil,
            name: selected.name,
            brand: selected.brand,
            barcode: barcode,
            per100g: selected.per100g,
            isLiquid: selected.isLiquid,
            emoji: selected.emoji,
            imageURL: selected.imageURL,
            source: selected.source,
            lastUsedAt: nil,
            createdAt: nil,
            updatedAt: nil
        )
    }

    static func makeIngredient(
        product: FoodProduct,
        fallbackName: String,
        fallbackIsLiquid: Bool?
    ) -> Ingredient? {
        guard let source = product.source.flatMap(FoodSource.init(rawValue:)) else {
            logger.error("[Ingredients] makeIngredient dropped: unparseable source=\(product.source ?? "nil", privacy: .public)")
            return nil
        }
        return Ingredient(
            id: nil,
            name: product.name ?? fallbackName,
            brand: product.brand,
            barcode: product.barcode,
            per100g: CachedMacros(
                kcal: product.per100g.kcal ?? 0,
                p: product.per100g.protein ?? 0,
                f: product.per100g.fat ?? 0,
                c: product.per100g.carbs ?? 0
            ),
            isLiquid: product.isLiquid ?? fallbackIsLiquid ?? false,
            emoji: product.emoji,
            imageURL: product.imageURL,
            source: source,
            lastUsedAt: nil,
            createdAt: nil,
            updatedAt: nil
        )
    }
}
