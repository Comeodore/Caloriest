import Foundation

@Observable
final nonisolated class NewIngredientSearchViewModel {

    let engine: FoodSearchEngine

    init(seed: String = "", imageWarmer: FoodImageWarming = FoodImageWarmer()) {
        self.engine = FoodSearchEngine(seed: seed, imageWarmer: imageWarmer)
    }

    func selectDB(hit: FoodSearchHit, client: FoodSearchClientProtocol) async -> RemotePick<Ingredient> {
        await RemotePick.resolve(hit, client: client) { product in
            var ingredient = Self.makeIngredient(
                product: product,
                fallbackName: hit.name,
                fallbackIsLiquid: hit.isLiquid
            )
            if ingredient?.barcode == nil {
                ingredient?.barcode = hit.barcode
            }
            return ingredient
        }
    }

    static func makeIngredient(
        product: FoodProduct,
        fallbackName: String,
        fallbackIsLiquid: Bool?
    ) -> Ingredient? {
        guard let per100g = product.per100g.complete else { return nil }
        return Ingredient(
            remote: product,
            source: FoodSource(wire: product.source),
            per100g: per100g,
            fallbackName: fallbackName,
            fallbackIsLiquid: fallbackIsLiquid
        )
    }
}
