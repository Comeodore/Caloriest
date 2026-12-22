import Foundation

nonisolated enum AISuggestionState: Equatable {
    case idle
    case gated
    case loading
    case loaded(SelectedFood)
    case notFound
    case failed(ProxyError)
}

@Observable
final nonisolated class SearchViewModel {

    let engine: FoodSearchEngine

    init(seed: String = "", imageWarmer: FoodImageWarming = FoodImageWarmer()) {
        self.engine = FoodSearchEngine(seed: seed, imageWarmer: imageWarmer)
    }

    func selectRemote(hit: FoodSearchHit, client: FoodSearchClientProtocol) async -> RemotePick<SelectedFood> {
        await RemotePick.resolve(hit, client: client) { Self.makeSelectedFood(hit: hit, product: $0) }
    }

    nonisolated static func makeInstantSelectedFood(hit: FoodSearchHit) -> SelectedFood? {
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
            source: FoodSource(wire: hit.source),
            provenance: .remote(slug: hit.slug, barcode: hit.barcode),
            packageG: hit.packageG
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
        guard let per100g = product.per100g.complete else { return nil }
        var selected = SelectedFood(
            remote: product,
            source: FoodSource(wire: product.source),
            per100g: per100g,
            name: product.name ?? hit.name,
            brand: product.brand ?? hit.brand,
            defaultServingG: product.defaultServingG ?? hit.defaultServingG,
            servingName: nil,
            isLiquid: product.isLiquid ?? hit.isLiquid ?? false,
            slug: slug,
            barcode: product.barcode ?? hit.barcode
        )
        selected.packageG = product.packageG ?? hit.packageG
        return selected
    }

    nonisolated static func makeAISelectedFood(query: String, product: FoodProduct) -> SelectedFood? {
        guard let per100g = product.per100g.complete else { return nil }
        return SelectedFood(
            remote: product,
            source: FoodSource(wire: product.source),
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
