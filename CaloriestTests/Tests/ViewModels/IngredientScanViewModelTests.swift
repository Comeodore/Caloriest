import XCTest
@testable import Caloriest

@MainActor
final class IngredientScanViewModelTests: BaseTestCase {

    private func makeScanningVM(
        repo: MockIngredientRepository = MockIngredientRepository(),
        client: MockFoodSearchClient = MockFoodSearchClient()
    ) -> IngredientScanViewModel {
        let vm = IngredientScanViewModel(uid: "uid-scan", ingredientRepository: repo, client: client)
        vm.stage = .scanning
        return vm
    }

    private func pickedIngredient(_ stage: IngredientScanViewModel.Stage) -> Ingredient? {
        if case let .picked(ingredient) = stage { return ingredient }
        return nil
    }

    private func notFoundBarcode(_ stage: IngredientScanViewModel.Stage) -> String? {
        if case let .notFound(barcode) = stage { return barcode }
        return nil
    }

    private func errorMessage(_ stage: IngredientScanViewModel.Stage) -> String? {
        if case let .error(message) = stage { return message }
        return nil
    }

    func test_handleBarcode_historyHit_picksHistoryDoc_proxyNeverCalled_perSpec5_3HistoryFirst() async {
        let repo = MockIngredientRepository()
        let existing = Ingredient.makeMock(id: "ing-history-1", name: "Chicken Thigh Raw",
                                           barcode: "4820000000017")
        repo.findByBarcodeHandler = { _, _ in existing }
        let client = MockFoodSearchClient()
        let vm = makeScanningVM(repo: repo, client: client)

        vm.handleBarcode("4820000000017")
        await vm.lookupTask?.value

        XCTAssertEqual(pickedIngredient(vm.stage)?.id, "ing-history-1",
                       "recipes.md §5.3: 'a detected barcode first checks the ingredients history by barcode (NOT " +
                           "foods)' — the existing history doc is reused with its id intact.")
        XCTAssertEqual(repo.findByBarcodeLastBarcode, "4820000000017",
                       "The history lookup receives the scanned EAN.")
        XCTAssertEqual(repo.findByBarcodeLastUid, "uid-scan",
                       "The history lookup is scoped to the signed-in uid's ingredients namespace.")
        XCTAssertEqual(client.barcodeCallCount, 0,
                       "recipes.md §5.3 history-first order: a history hit must NEVER reach the proxy /v1/barcode.")
        XCTAssertEqual(vm.pickPulse, 1,
                       "A delivered pick bumps the pulse exactly once so the View unwinds once.")
    }

    func test_handleBarcode_historyMiss_callsProxy_andBackfillsBarcode_perSpec5_3() async {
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

        vm.handleBarcode("5900000000011")
        await vm.lookupTask?.value

        XCTAssertEqual(repo.findByBarcodeCallCount, 1,
                       "recipes.md §5.3: the history check always runs first.")
        XCTAssertEqual(client.barcodeCallCount, 1,
                       "recipes.md §5.3: only a history miss reaches proxy /v1/barcode.")
        XCTAssertEqual(client.barcodeLastEAN, "5900000000011",
                       "The proxy lookup receives the scanned EAN.")
        let picked = pickedIngredient(vm.stage)
        XCTAssertEqual(picked?.name, "Scanned Yoghurt",
                       "The proxy product becomes the picked ingredient.")
        XCTAssertEqual(picked?.barcode, "5900000000011",
                       "CLAUDE.md §7.6 barcode flow: when the proxy payload lacks an echoed barcode, the scanned EAN " +
                           "is backfilled so the next scan dedupes against history.")
        XCTAssertEqual(picked?.source, .tkProxy,
                       "recipes.md §3: scan acquisitions carry source tkProxy.")
    }

    func test_handleBarcode_proxyFoundFalse_transitionsToNotFound_perSpec5_3HonestMiss() async {
        let repo = MockIngredientRepository()
        let client = MockFoodSearchClient()
        client.barcodeHandler = { ean in MockFoodSearchClient.makeNotFoundProduct(barcode: ean) }
        let vm = makeScanningVM(repo: repo, client: client)

        vm.handleBarcode("5901234123457")
        await vm.lookupTask?.value

        XCTAssertEqual(notFoundBarcode(vm.stage), "5901234123457",
                       "CLAUDE.md §7.2.5 + recipes.md §5.3: found:false is an honest miss — the stage carries the " +
                           "barcode for the not-found screen, never a 0-kcal ingredient.")
        XCTAssertEqual(vm.pickPulse, 0,
                       "A miss must not fire the pick pulse — nothing unwinds to the draft.")
    }

    func test_handleBarcode_historyLookupThrows_transitionsToError() async {
        let repo = MockIngredientRepository()
        repo.findByBarcodeHandler = { _, _ in
            throw NSError(domain: "firestore", code: 14,
                          userInfo: [NSLocalizedDescriptionKey: "backend unavailable"])
        }
        let client = MockFoodSearchClient()
        let vm = makeScanningVM(repo: repo, client: client)

        vm.handleBarcode("4820000000017")
        await vm.lookupTask?.value

        XCTAssertEqual(errorMessage(vm.stage), "backend unavailable",
                       "A failed history read surfaces the error stage instead of silently falling through to the proxy.")
        XCTAssertEqual(client.barcodeCallCount, 0,
                       "A history-read failure must not mask itself by continuing to the proxy.")
    }

    func test_handleBarcode_proxyThrowsFoodSearchError_transitionsToErrorWithMessage() async {
        let repo = MockIngredientRepository()
        let client = MockFoodSearchClient()
        client.barcodeHandler = { _ in throw FoodSearchError.proxyUnavailable }
        let vm = makeScanningVM(repo: repo, client: client)

        vm.handleBarcode("4820000000017")
        await vm.lookupTask?.value

        XCTAssertEqual(errorMessage(vm.stage), "Couldn't reach the food service. Try again.",
                       "CLAUDE.md §7.2.5: a proxy failure surfaces its user-facing description on the error stage.")
    }

    func test_handleBarcode_duplicateDetection_isDeduped_singleLookup_perSpec7_2_2Dedup() async {
        let repo = MockIngredientRepository()
        let existing = Ingredient.makeMock(id: "ing-history-1", barcode: "4820000000017")
        repo.findByBarcodeHandler = { _, _ in existing }
        let client = MockFoodSearchClient()
        let vm = makeScanningVM(repo: repo, client: client)

        vm.handleBarcode("4820000000017")
        await vm.lookupTask?.value
        vm.stage = .scanning
        vm.handleBarcode("4820000000017")
        await vm.lookupTask?.value

        XCTAssertEqual(repo.findByBarcodeCallCount, 1,
                       "CLAUDE.md §7.2.2 (pattern reused): the delegate fires repeatedly for the same code — " +
                           "lastHandled dedupes, so the same EAN never triggers a second lookup.")
        XCTAssertEqual(vm.pickPulse, 1,
                       "The dedup also guarantees a single pick pulse per physical scan.")
    }

    func test_handleBarcode_whileNotScanning_isIgnored() {
        let repo = MockIngredientRepository()
        let client = MockFoodSearchClient()
        let vm = IngredientScanViewModel(uid: "uid-scan", ingredientRepository: repo, client: client)

        vm.handleBarcode("4820000000017")

        XCTAssertNil(vm.lookupTask,
                     "A barcode delivered outside the .scanning stage (permission screens, an in-flight lookup) " +
                         "must be ignored — no lookup task starts.")
        XCTAssertEqual(repo.findByBarcodeCallCount, 0,
                       "No repository call happens outside the scanning stage.")
    }

    func test_resumeScanning_clearsDedup_allowsSameBarcodeAgain() async {
        let repo = MockIngredientRepository()
        let existing = Ingredient.makeMock(id: "ing-history-1", barcode: "4820000000017")
        repo.findByBarcodeHandler = { _, _ in existing }
        let client = MockFoodSearchClient()
        let vm = makeScanningVM(repo: repo, client: client)

        vm.handleBarcode("4820000000017")
        await vm.lookupTask?.value
        await vm.tearDown()
        vm.stage = .scanning
        vm.handleBarcode("4820000000017")
        await vm.lookupTask?.value

        XCTAssertEqual(repo.findByBarcodeCallCount, 2,
                       "Tearing down (scan-again path resets lastHandled) lets the user rescan the SAME product — " +
                           "the dedup is per scanning session, not forever.")
    }
}
