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

    private func detectedIngredient(_ stage: IngredientScanViewModel.Stage) -> Ingredient? {
        if case let .detected(ingredient) = stage { return ingredient }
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

    func test_handleBarcode_historyHit_transitionsToDetected_proxyNeverCalled_perSpec() async {
        let repo = MockIngredientRepository()
        let existing = Ingredient.makeMock(id: "ing-history-1", name: "Chicken Thigh Raw",
                                           barcode: "04820000000017")
        repo.findByBarcodeHandler = { _, _ in existing }
        let client = MockFoodSearchClient()
        let vm = makeScanningVM(repo: repo, client: client)

        vm.handleBarcode("4820000000017")
        await vm.lookupTask?.value

        XCTAssertEqual(detectedIngredient(vm.stage)?.id, "ing-history-1",
                       "IngredientScanViewModel history-first order: the existing history doc is reused with its id intact. " +
                           "Stage is .detected, not .picked (owner: deliverPick transitions to .detected). " +
                           "Catches .scanning or .notFound being set on a history hit.")
        XCTAssertEqual(repo.findByBarcodeLastBarcode, "04820000000017",
                       "Spec (Domain/BarcodeFormat.gtin14): handleBarcode canonicalizes the scanned 13-digit " +
                           "'4820000000017' to the 14-digit GTIN '04820000000017' BEFORE runLookup calls " +
                           "ingredientRepository.findByBarcode — the history lookup receives the canonical form, " +
                           "not the raw scan.")
        XCTAssertEqual(repo.findByBarcodeLastUid, "uid-scan",
                       "The history lookup is scoped to the signed-in uid's ingredients namespace.")
        XCTAssertEqual(client.barcodeCallCount, 0,
                       "History-first order: a history hit must NEVER reach the proxy /v1/barcode.")
    }

    func test_handleBarcode_historyMiss_callsProxy_andBackfillsBarcode() async {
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
                       "IngredientScanViewModel: the history check always runs first.")
        XCTAssertEqual(client.barcodeCallCount, 1,
                       "IngredientScanViewModel: only a history miss reaches proxy /v1/barcode.")
        XCTAssertEqual(client.barcodeLastEAN, "05900000000011",
                       "Spec (Domain/BarcodeFormat.gtin14): the proxy lookup receives the CANONICAL 14-digit GTIN " +
                           "'05900000000011', since handleBarcode canonicalizes the scanned 13-digit " +
                           "'5900000000011' before runLookup ever calls client.barcode.")
        let detected = detectedIngredient(vm.stage)
        XCTAssertEqual(detected?.name, "Scanned Yoghurt",
                       "The proxy product becomes the detected ingredient.")
        XCTAssertEqual(detected?.barcode, "05900000000011",
                       "CLAUDE.md §7.6 barcode flow: when the proxy payload lacks an echoed barcode, the CANONICAL " +
                           "scanned EAN is backfilled (Domain/BarcodeFormat.gtin14) so the next scan dedupes " +
                           "against history using the same wire-format value the server would have returned.")
    }

    func test_handleBarcode_historyMiss_proxyHit_ingredientSource_resolvesFromProxySource() async {
        let repo = MockIngredientRepository()
        let client = MockFoodSearchClient()
        client.barcodeHandler = { _ in
            MockFoodSearchClient.makeProduct(source: "silpo", slug: "scanned-slug", name: "Scanned Product",
                                             kcal: 100, protein: 5, fat: 3, carbs: 10)
        }
        let vm = makeScanningVM(repo: repo, client: client)

        vm.handleBarcode("4820000000099")
        await vm.lookupTask?.value

        XCTAssertEqual(detectedIngredient(vm.stage)?.source, .silpo,
                       "CLAUDE.md §6 (updated): scan acquisitions resolve FoodSource from the proxy's raw source " +
                           "string ('silpo' here) via FoodSource(rawValue:), not a hardcoded case. " +
                           "Catches the proxy source being ignored in favour of a fixed case.")
    }

    func test_handleBarcode_historyMiss_proxyHit_unparseableSource_transitionsToNotFound_expectedFromSpec() async {
        let repo = MockIngredientRepository()
        let client = MockFoodSearchClient()
        client.barcodeHandler = { _ in
            MockFoodSearchClient.makeProduct(source: "tk", slug: "legacy-scanned-slug", name: "Legacy Scanned Product",
                                             kcal: 100, protein: 5, fat: 3, carbs: 10)
        }
        let vm = makeScanningVM(repo: repo, client: client)

        vm.handleBarcode("4820000000098")
        await vm.lookupTask?.value

        XCTAssertEqual(notFoundBarcode(vm.stage), "04820000000098",
                       "docs/decisions/food-data-source.md rev 2.3: FoodSource dropped case .tk under strict " +
                           "decoding — a proxy source string of the historical value 'tk' no longer resolves to " +
                           "any live case and must fail the pick into the EXISTING miss path (.notFound), never " +
                           "resurrect the removed case or fabricate a default. " +
                           "Spec (Domain/BarcodeFormat.gtin14): .notFound carries the canonicalized 14-digit GTIN " +
                           "'04820000000098'.")
        XCTAssertNil(detectedIngredient(vm.stage),
                     "An unparseable source must never produce a .detected Ingredient.")
    }

    func test_handleBarcode_historyHit_imageURL_passesThroughFromIngredientDoc_perImageWiringSpec() async throws {
        let repo = MockIngredientRepository()
        let existing = Ingredient.makeMock(
            id: "ing-history-image", name: "Imaged Ingredient", barcode: "04820000000020",
            imageURL: "https://caloriest-api.comeodore.services/v1/image/imaged-ingredient"
        )
        repo.findByBarcodeHandler = { _, _ in existing }
        let client = MockFoodSearchClient()
        let vm = makeScanningVM(repo: repo, client: client)

        vm.handleBarcode("4820000000020")
        await vm.lookupTask?.value

        let detected = try XCTUnwrap(detectedIngredient(vm.stage))
        XCTAssertEqual(
            detected.imageURL,
            "https://caloriest-api.comeodore.services/v1/image/imaged-ingredient",
            "Task spec (image wiring): a reused history Ingredient doc's imageURL survives the history-hit path " +
                "unchanged (the doc itself is returned, no remapping needed)."
        )
    }

    func test_handleBarcode_proxyFoundFalse_transitionsToNotFound() async {
        let repo = MockIngredientRepository()
        let client = MockFoodSearchClient()
        client.barcodeHandler = { ean in MockFoodSearchClient.makeNotFoundProduct(barcode: ean) }
        let vm = makeScanningVM(repo: repo, client: client)

        vm.handleBarcode("5901234123457")
        await vm.lookupTask?.value

        XCTAssertEqual(notFoundBarcode(vm.stage), "05901234123457",
                       "CLAUDE.md §7.2.5: found:false is an honest miss — the stage carries the " +
                           "barcode for the not-found screen, never a 0-kcal ingredient. " +
                           "Spec (Domain/BarcodeFormat.gtin14): the scanned 13-digit code is canonicalized to the " +
                           "14-digit GTIN '05901234123457' before .notFound is built.")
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

    func test_handleBarcode_duplicateDetection_isDeduped_singleLookup() async {
        let repo = MockIngredientRepository()
        let existing = Ingredient.makeMock(id: "ing-history-1", barcode: "04820000000017")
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
    }

    func test_handleBarcode_whileNotScanning_isIgnored() {
        let repo = MockIngredientRepository()
        let client = MockFoodSearchClient()
        let vm = IngredientScanViewModel(uid: "uid-scan", ingredientRepository: repo, client: client)

        vm.handleBarcode("4820000000017")

        XCTAssertNil(vm.lookupTask,
                     "IngredientScanViewModel: a barcode delivered outside the .scanning stage (checkingPermission, denied, etc.) " +
                         "must be ignored — guard case .scanning = stage prevents lookup task creation.")
        XCTAssertEqual(repo.findByBarcodeCallCount, 0,
                       "No repository call happens outside the scanning stage.")
    }

    func test_resumeScanning_clearsLastHandled_allowsSameBarcodeAgain() async {
        let repo = MockIngredientRepository()
        let existing = Ingredient.makeMock(id: "ing-history-1", barcode: "04820000000017")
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
                       "tearDown clears lastHandled — after resuming scanning the user can scan the same barcode again.")
    }

    func test_resumeScanning_fromDetected_clearsLastHandledAndTransitionsToScanning() async {
        let repo = MockIngredientRepository()
        repo.findByBarcodeHandler = { _, _ in nil }
        let client = MockFoodSearchClient()
        client.barcodeHandler = { _ in MockFoodSearchClient.makeProduct(slug: "slug", name: "Product") }
        let vm = makeScanningVM(repo: repo, client: client)

        vm.handleBarcode("1234567890123")
        await vm.lookupTask?.value

        XCTAssertNotNil(detectedIngredient(vm.stage), "Pre-condition: stage is .detected after proxy hit")

        await vm.resumeScanning()

        if case .scanning = vm.stage {
        } else if case .unsupported = vm.stage {
        } else {
            XCTFail("resumeScanning must transition to .scanning (or .unsupported on Simulator); got \(String(describing: vm.stage))")
        }

        vm.stage = .scanning
        vm.handleBarcode("1234567890123")
        await vm.lookupTask?.value

        XCTAssertEqual(repo.findByBarcodeCallCount, 2,
                       "resumeScanning clears lastHandled so the same barcode can be rescanned after the user dismisses detected. " +
                           "Catches resumeScanning forgetting to clear lastHandled (without the clear the second handleBarcode " +
                           "is deduped and findByBarcodeCallCount stays at 1).")
    }
}
