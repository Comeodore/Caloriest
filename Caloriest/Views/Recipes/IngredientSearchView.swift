import SwiftUI

struct IngredientSearchView: View {

    let uid: String
    let draft: RecipeDraftViewModel
    let ownProducts: OwnProducts
    let onBack: () -> Void
    let onCreateProduct: (ProductPrefill) -> Void
    let onPick: (Ingredient) -> Void

    @State private var vm: NewIngredientSearchViewModel
    @State private var client: FoodSearchClientProtocol = RepositoryFactory.foodSearchClient()
    @State private var picker = RemotePicker<Ingredient>()

    private let ingredientRepository = RepositoryFactory.ingredientRepository()

    init(
        uid: String,
        draft: RecipeDraftViewModel,
        seed: String,
        ownProducts: OwnProducts,
        onBack: @escaping () -> Void,
        onCreateProduct: @escaping (ProductPrefill) -> Void,
        onPick: @escaping (Ingredient) -> Void
    ) {
        self.uid = uid
        self.draft = draft
        self.ownProducts = ownProducts
        self.onBack = onBack
        self.onCreateProduct = onCreateProduct
        self.onPick = onPick
        self._vm = State(initialValue: NewIngredientSearchViewModel(seed: seed))
    }

    var body: some View {
        OnlineSearchScreen(
            engine: vm.engine,
            client: client,
            resolvingSlug: picker.resolvingSlug,
            pickFailure: picker.failure,
            isOwnProduct: { ownProducts.match(barcode: $0.barcode, slug: $0.slug) != nil },
            onBack: leave,
            onCreateProduct: onCreateProduct,
            onPick: pick,
            onPickEstimate: { onPick(Ingredient(from: $0)) }
        )
        .onDisappear(perform: picker.cancel)
    }

    private func leave() {
        picker.cancel()
        onBack()
    }

    private func pick(_ hit: FoodSearchHit) {
        picker.resolve(hit, with: { await lookUp(hit) }, onPicked: onPick, onIncomplete: onCreateProduct)
    }

    private func lookUp(_ hit: FoodSearchHit) async -> RemotePick<Ingredient> {
        if let own = ownProducts.match(barcode: hit.barcode, slug: hit.slug) {
            return await .picked(preferHistoryDoc(over: Ingredient(food: own)))
        }
        let pick = await vm.selectDB(hit: hit, client: client)
        guard case let .picked(ingredient) = pick else { return pick }
        FoodImagePipeline.bridgeCache(from: hit.imageURL, to: ingredient.imageURL)
        return await .picked(preferHistoryDoc(over: ingredient))
    }

    private func preferHistoryDoc(over resolved: Ingredient) async -> Ingredient {
        guard
            resolved.id == nil,
            draft.row(matching: resolved.identity) == nil,
            let barcode = resolved.barcode?.trimmedNonEmpty else { return resolved }
        return await (try? ingredientRepository.findByBarcode(barcode, uid: uid)) ?? resolved
    }
}
