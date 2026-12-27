import SwiftUI

struct IngredientScanView: View {

    let onBack: () -> Void
    let onSearchOnline: () -> Void
    let onCreateProduct: (ProductPrefill) -> Void
    let onPick: (Ingredient) -> Void

    @State private var vm: IngredientScanViewModel

    init(
        uid: String,
        ownProducts: OwnProducts,
        onBack: @escaping () -> Void,
        onSearchOnline: @escaping () -> Void,
        onCreateProduct: @escaping (ProductPrefill) -> Void,
        onPick: @escaping (Ingredient) -> Void
    ) {
        self.onBack = onBack
        self.onSearchOnline = onSearchOnline
        self.onCreateProduct = onCreateProduct
        self.onPick = onPick
        self._vm = State(initialValue: IngredientScanViewModel(uid: uid, ownProducts: ownProducts))
    }

    var body: some View {
        ScannerScreen(
            engine: vm.engine,
            onBack: onBack,
            onSearchOnline: onSearchOnline,
            onCreateProduct: onCreateProduct
        ) { ingredient in
            ScannedProductCard(
                product: ScannedProduct(ingredient),
                confirmTitle: "Add to recipe",
                onScanAgain: { Task { await vm.engine.resumeScanning() } },
                onConfirm: { onPick(ingredient) }
            )
        }
    }
}
