import SwiftUI

struct ScanView: View {

    @Binding var route: [AddSheetRoute]
    let onAdd: (CartItem) -> Void

    @State private var vm: ScanViewModel

    init(
        uid: String,
        route: Binding<[AddSheetRoute]>,
        onAdd: @escaping (CartItem) -> Void
    ) {
        self._route = route
        self.onAdd = onAdd
        self._vm = State(initialValue: ScanViewModel(uid: uid))
    }

    var body: some View {
        ScannerScreen(
            engine: vm.engine,
            onBack: closeScanner,
            onSearchOnline: { replaceScanner(with: .searchDB(seed: "")) },
            onCreateProduct: { replaceScanner(with: .custom($0)) }
        ) { food in
            ScannedProductCard(
                product: ScannedProduct(food),
                confirmTitle: "Add",
                onScanAgain: { Task { await vm.engine.resumeScanning() } },
                onConfirm: { add(food) }
            )
        }
    }

    private func add(_ food: SelectedFood) {
        onAdd(.food(food))
        closeScanner()
    }

    private func closeScanner() {
        route.removeAll { $0 == .scan }
    }

    private func replaceScanner(with destination: AddSheetRoute) {
        guard route.contains(.scan) else { return }
        closeScanner()
        route.append(destination)
    }
}
