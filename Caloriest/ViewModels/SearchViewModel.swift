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
    case gated
    case loading
    case loaded(SelectedFood)
    case notFound
    case rateLimited
    case failed
}

@Observable
final nonisolated class SearchViewModel {

    private static let logger: Logger = .caloriest(.addFood)

    var tab: SearchTab = .library

    private let engine: FoodSearchEngine

    init(imageWarmer: FoodImageWarming = FoodImageWarmer()) {
        self.engine = FoodSearchEngine(
            logger: Self.logger,
            searchScope: "[AddFood] SearchView.runSearch",
            aiScope: "[AddFood] SearchView.aiLookup",
            aiRequiresFound: false,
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

    var remoteResults: [FoodSearchHit] {
        engine.results
    }

    var searchLoading: Bool {
        engine.loading
    }

    var searchError: SearchError? {
        engine.searchError
    }

    var aiState: AISuggestionState {
        engine.aiState
    }

    func clear() {
        engine.clear()
    }

    func onTabChange(_ next: SearchTab) {
        guard next != tab else { return }
        tab = next
    }

    func runSearch(client: FoodSearchClientProtocol) {
        engine.runSearch(client: client)
    }

    func runAILookup(client: FoodSearchClientProtocol) {
        engine.runAILookup(client: client)
    }

    func selectRemote(hit: FoodSearchHit, client: FoodSearchClientProtocol) async -> SelectedFood? {
        do {
            guard let product = try await client.product(slug: hit.slug) else {
                return nil
            }
            guard product.found else {
                return nil
            }
            return Self.makeSelectedFood(hit: hit, product: product)
        } catch is CancellationError {
            return nil
        } catch {
            Self.logger
                .warning(
                    "[AddFood] SearchView.selectRemote error slug=\(hit.slug, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                )
            return nil
        }
    }

    nonisolated static func makeInstantSelectedFood(hit: FoodSearchHit) -> SelectedFood? {
        guard let rawSource = hit.source else { return nil }
        guard let source = FoodSource(rawValue: rawSource) else {
            logger
                .error(
                    "[AddFood] SearchView.makeInstantSelectedFood dropped: unparseable source=\(rawSource, privacy: .public) slug=\(hit.slug, privacy: .public)"
                )
            return nil
        }
        guard
            let kcal = hit.kcal100,
            let protein = hit.protein100,
            let fat = hit.fat100,
            let carbs = hit.carbs100 else { return nil }
        return SelectedFood(
            name: hit.name,
            brand: hit.brand,
            per100g: CachedMacros(kcal: kcal, p: protein, f: fat, c: carbs),
            defaultServingG: hit.defaultServingG,
            lastLoggedGrams: nil,
            servingName: nil,
            emoji: nil,
            imageURL: FoodImageCachePolicy.proxyImageURL(slug: hit.slug),
            isLiquid: hit.isLiquid ?? false,
            source: source,
            provenance: .remote(slug: hit.slug, barcode: nil)
        )
    }

    nonisolated static func makeSelectedFood(hit: FoodSearchHit, product: FoodProduct) -> SelectedFood? {
        makeSelectedFood(hit: hit, product: product, slug: product.slug ?? hit.slug)
    }

    nonisolated static func makeEnrichedSelectedFood(hit: FoodSearchHit, product: FoodProduct) -> SelectedFood? {
        makeSelectedFood(hit: hit, product: product, slug: hit.slug)
    }

    private nonisolated static func makeSelectedFood(
        hit: FoodSearchHit,
        product: FoodProduct,
        slug: String
    ) -> SelectedFood? {
        guard let source = product.source.flatMap(FoodSource.init(rawValue:)) else {
            logger
                .error(
                    "[AddFood] SearchView.makeSelectedFood dropped: unparseable source=\(product.source ?? "nil", privacy: .public) slug=\(hit.slug, privacy: .public)"
                )
            return nil
        }
        guard let per100g = product.per100g.complete else {
            logger
                .warning(
                    "[AddFood] SearchView.makeSelectedFood dropped: incomplete per100g slug=\(hit.slug, privacy: .public)"
                )
            return nil
        }
        return SelectedFood(
            remote: product,
            source: source,
            per100g: per100g,
            name: product.name ?? hit.name,
            brand: product.brand ?? hit.brand,
            defaultServingG: product.defaultServingG ?? hit.defaultServingG,
            servingName: nil,
            isLiquid: product.isLiquid ?? hit.isLiquid ?? false,
            slug: slug,
            barcode: product.barcode
        )
    }

    nonisolated static func makeAISelectedFood(query: String, product: FoodProduct) -> SelectedFood? {
        guard let source = product.source.flatMap(FoodSource.init(rawValue:)) else {
            logger
                .error("[AddFood] SearchView.makeAISelectedFood dropped: unparseable source=\(product.source ?? "nil", privacy: .public)")
            return nil
        }
        guard let per100g = product.per100g.complete else {
            logger.warning("[AddFood] SearchView.makeAISelectedFood dropped: incomplete per100g")
            return nil
        }
        return SelectedFood(
            remote: product,
            source: source,
            per100g: per100g,
            name: product.name ?? query,
            brand: product.brand,
            defaultServingG: product.defaultServingG,
            servingName: product.servingName,
            isLiquid: product.isLiquid ?? false,
            slug: product.slug ?? "",
            barcode: product.barcode
        )
    }
}
