import Foundation
import OSLog

@Observable
final nonisolated class NewIngredientSearchViewModel {

    private static let logger: Logger = .caloriest(.ingredients)

    private let engine: FoodSearchEngine

    init(imageWarmer: FoodImageWarming = FoodImageWarmer()) {
        self.engine = FoodSearchEngine(
            logger: Self.logger,
            searchScope: "[Ingredients] search.run",
            aiScope: "[Ingredients] search.aiLookup",
            aiRequiresFound: true,
            imageWarmer: imageWarmer
        )
    }

    var typed: String {
        get { engine.typed }
        set { engine.typed = newValue }
    }

    var committedQuery: String {
        engine.committedQuery
    }

    var searched: Bool {
        engine.searched
    }

    var dbLoading: Bool {
        engine.loading
    }

    var dbResults: [FoodSearchHit] {
        engine.results
    }

    var dbError: SearchError? {
        engine.searchError
    }

    var aiState: AISuggestionState {
        engine.aiState
    }

    var showsMiss: Bool {
        guard searched, !dbLoading, dbResults.isEmpty, dbError == nil else { return false }
        switch aiState {
        case .notFound, .failed: return true
        case .idle, .gated, .loading, .loaded, .rateLimited: return false
        }
    }

    func clear() {
        engine.clear()
    }

    func runSearch(client: FoodSearchClientProtocol) {
        engine.runSearch(client: client)
    }

    func runAILookup(client: FoodSearchClientProtocol) {
        engine.runAILookup(client: client)
    }

    func selectDB(hit: FoodSearchHit, client: FoodSearchClientProtocol) async -> Ingredient? {
        do {
            let product = try await client.product(slug: hit.slug)
            guard let product, product.found else {
                return nil
            }
            return Self.makeIngredient(product: product, fallbackName: hit.name, fallbackIsLiquid: hit.isLiquid)
        } catch is CancellationError {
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
        return Self.makeIngredient(selected: selected)
    }

    static func makeIngredient(selected: SelectedFood) -> Ingredient {
        Ingredient(from: selected)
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
        guard let per100g = product.per100g.complete else {
            logger.warning("[Ingredients] makeIngredient dropped: incomplete per100g")
            return nil
        }
        return Ingredient(
            remote: product,
            source: source,
            per100g: per100g,
            fallbackName: fallbackName,
            fallbackIsLiquid: fallbackIsLiquid
        )
    }
}
