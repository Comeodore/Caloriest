import SwiftUI

struct SearchDBView: View {

    let ownProducts: OwnProducts
    @Binding var route: [AddSheetRoute]
    let onAdd: (CartItem) -> Void
    let onEnrich: (String, CartItem) -> Void

    @State private var vm: SearchViewModel
    @State private var client: FoodSearchClientProtocol = RepositoryFactory.foodSearchClient()
    @State private var picker = RemotePicker<SelectedFood>()

    init(
        seed: String,
        ownProducts: OwnProducts,
        route: Binding<[AddSheetRoute]>,
        onAdd: @escaping (CartItem) -> Void,
        onEnrich: @escaping (String, CartItem) -> Void
    ) {
        self.ownProducts = ownProducts
        self._route = route
        self.onAdd = onAdd
        self.onEnrich = onEnrich
        self._vm = State(initialValue: SearchViewModel(seed: seed))
    }

    var body: some View {
        OnlineSearchScreen(
            engine: vm.engine,
            client: client,
            resolvingSlug: picker.resolvingSlug,
            pickFailure: picker.failure,
            isOwnProduct: { ownProducts.match(barcode: $0.barcode, slug: $0.slug) != nil },
            onBack: close,
            onCreateProduct: openForm,
            onPick: pick,
            onPickEstimate: add
        )
        .onDisappear(perform: picker.cancel)
    }

    private func pick(_ hit: FoodSearchHit) {
        if let own = ownProducts.match(barcode: hit.barcode, slug: hit.slug), let foodId = own.id {
            add(SelectedFood(ownLibrary: own, foodId: foodId, defaultServingG: own.defaultServingG))
            return
        }
        if let instant = SearchViewModel.makeInstantSelectedFood(hit: hit) {
            FoodImagePipeline.bridgeCache(from: hit.imageURL, to: instant.imageURL)
            add(instant)
            Task { await enrich(instant, hit: hit) }
            return
        }
        picker.resolve(
            hit,
            with: { await vm.selectRemote(hit: hit, client: client) },
            onPicked: { food in
                FoodImagePipeline.bridgeCache(from: hit.imageURL, to: food.imageURL)
                add(food)
            },
            onIncomplete: openForm
        )
    }

    private func enrich(_ instant: SelectedFood, hit: FoodSearchHit) async {
        let pick = await RemotePick.resolve(hit, client: client) {
            SearchViewModel.makeEnrichedSelectedFood(hit: hit, product: $0)
        }
        guard case var .picked(enriched) = pick else { return }
        if enriched.per100g == .zero, instant.per100g != .zero {
            enriched.per100g = instant.per100g
        }
        onEnrich(CartItem.food(instant).id, .food(enriched))
        if enriched.imageURL != instant.imageURL {
            FoodImagePipeline.bridgeCache(from: instant.imageURL, to: enriched.imageURL)
        }
    }

    private func add(_ food: SelectedFood) {
        onAdd(.food(food))
        close()
    }

    private func openForm(_ prefill: ProductPrefill) {
        guard isOnTop else { return }
        route.append(.custom(prefill))
    }

    private func close() {
        picker.cancel()
        guard isOnTop else { return }
        route.removeLast()
    }

    private var isOnTop: Bool {
        guard case .searchDB = route.last else { return false }
        return true
    }
}
