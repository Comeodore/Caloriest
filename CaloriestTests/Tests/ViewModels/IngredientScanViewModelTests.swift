import XCTest
@testable import Caloriest

@MainActor
final class IngredientScanViewModelTests: BaseTestCase {

    private func makeScanningVM(
        ownProducts: [Food] = [],
        repo: MockIngredientRepository = MockIngredientRepository(),
        client: MockFoodSearchClient = MockFoodSearchClient()
    ) -> IngredientScanViewModel {
        let vm = IngredientScanViewModel(
            uid: "uid-scan",
            ownProducts: OwnProducts(foods: ownProducts),
            ingredientRepository: repo,
            client: client,
            imageWarmer: MockFoodImageWarmer(),
            camera: MockScannerCamera()
        )
        vm.engine.stage = .scanning
        return vm
    }

    private func detectedIngredient(_ stage: BarcodeScanEngine<Ingredient>.Stage) -> Ingredient? {
        if case let .detected(ingredient) = stage { return ingredient }
        return nil
    }

    private func errorMessage(_ stage: BarcodeScanEngine<Ingredient>.Stage) -> String? {
        if case let .error(message) = stage { return message }
        return nil
    }

    func test_knownIngredient_isFoundWithoutTheServer() async {
        let repo = MockIngredientRepository()
        let existing = Ingredient.makeMock(id: "ing-history-1", name: "Chicken Thigh Raw",
                                           barcode: "04820000000017")
        repo.findByBarcodeHandler = { _, _ in existing }
        let client = MockFoodSearchClient()
        let vm = makeScanningVM(repo: repo, client: client)

        vm.engine.handleBarcode("4820000000017")
        await vm.engine.lookupTask?.value

        XCTAssertEqual(detectedIngredient(vm.engine.stage)?.id, "ing-history-1",
                       "A scanned product that the ingredient history knows is shown from there, with its id.")
        XCTAssertEqual(repo.findByBarcodeLastBarcode, "04820000000017",
                       "BarcodeFormat.gtin14: handleBarcode canonicalizes the scanned 13-digit '4820000000017' to " +
                           "the 14-digit GTIN '04820000000017' BEFORE runLookup calls " +
                           "ingredientRepository.findByBarcode — the history lookup receives the canonical form, not " +
                           "the raw scan.")
        XCTAssertEqual(repo.findByBarcodeLastUid, "uid-scan",
                       "The history lookup is scoped to the signed-in uid's ingredients namespace.")
        XCTAssertEqual(client.barcodeCallCount, 0,
                       "History-first order: a history hit must NEVER reach the proxy /v1/barcode.")
    }

    func test_ownProduct_isFoundBeforeTheHistoryAndTheShops() async {
        let repo = MockIngredientRepository()
        repo.findByBarcodeHandler = { _, _ in Ingredient.makeMock(id: "old", name: "Yoghurt as it was", barcode: "04820000000017") }
        let client = MockFoodSearchClient()
        let own = Food.makeMock(id: "f1", name: "Yoghurt with my numbers", barcode: "4820000000017")
        let vm = makeScanningVM(ownProducts: [own], repo: repo, client: client)

        vm.engine.handleBarcode("4820000000017")
        await vm.engine.lookupTask?.value

        XCTAssertEqual(detectedIngredient(vm.engine.stage)?.name, "Yoghurt with my numbers")
        XCTAssertEqual(client.barcodeCallCount, 0)
    }

    func test_newIngredient_isFoundOnline_andKeepsTheScannedBarcode() async {
        let repo = MockIngredientRepository()
        let client = MockFoodSearchClient()
        client.barcodeHandler = { _ in
            MockFoodSearchClient.makeProduct(
                barcode: nil,
                slug: "scanned-product",
                name: "Scanned Yoghurt",
                kcal: 120,
                protein: 8,
                fat: 5,
                carbs: 12
            )
        }
        let vm = makeScanningVM(repo: repo, client: client)

        vm.engine.handleBarcode("5900000000011")
        await vm.engine.lookupTask?.value

        XCTAssertEqual(repo.findByBarcodeCallCount, 1,
                       "IngredientScanViewModel: the history check always runs first.")
        XCTAssertEqual(client.barcodeCallCount, 1,
                       "IngredientScanViewModel: only a history miss reaches proxy /v1/barcode.")
        XCTAssertEqual(client.barcodeLastEAN, "05900000000011",
                       "BarcodeFormat.gtin14: the proxy lookup receives the CANONICAL 14-digit GTIN " +
                           "'05900000000011', since handleBarcode canonicalizes the scanned 13-digit '5900000000011' " +
                           "before runLookup ever calls client.barcode.")
        let detected = detectedIngredient(vm.engine.stage)
        XCTAssertEqual(detected?.name, "Scanned Yoghurt",
                       "The proxy product becomes the detected ingredient.")
        XCTAssertEqual(detected?.barcode, "05900000000011",
                       "When the proxy payload lacks an echoed barcode, the CANONICAL scanned EAN is backfilled " +
                           "(Domain/BarcodeFormat.gtin14) so the next scan dedupes against history using the same " +
                           "wire-format value the server would have returned.")
    }

    func test_failedLookup_isShown() async {
        let repo = MockIngredientRepository()
        let client = MockFoodSearchClient()
        client.barcodeHandler = { _ in throw ProxyError.unreachable }
        let vm = makeScanningVM(repo: repo, client: client)

        vm.engine.handleBarcode("4820000000017")
        await vm.engine.lookupTask?.value

        XCTAssertEqual(errorMessage(vm.engine.stage), ProxyError.unreachable.message,
                       "A proxy failure surfaces its user-facing description on the error stage.")
    }

    func test_sameBarcode_canBeScannedAgain() async {
        let repo = MockIngredientRepository()
        repo.findByBarcodeHandler = { _, _ in nil }
        let client = MockFoodSearchClient()
        client.barcodeHandler = { _ in MockFoodSearchClient.makeProduct(slug: "slug", name: "Product") }
        let vm = makeScanningVM(repo: repo, client: client)

        vm.engine.handleBarcode("1234567890123")
        await vm.engine.lookupTask?.value

        XCTAssertNotNil(detectedIngredient(vm.engine.stage), "Pre-condition: stage is .detected after proxy hit")

        await vm.engine.resumeScanning()

        guard case .scanning = vm.engine.stage else {
            return XCTFail("resumeScanning must transition to .scanning; got \(String(describing: vm.engine.stage))")
        }

        vm.engine.handleBarcode("1234567890123")
        await vm.engine.lookupTask?.value

        XCTAssertEqual(repo.findByBarcodeCallCount, 2,
                       "The same barcode can be scanned again after the user closed the card of the first scan.")
    }
}
