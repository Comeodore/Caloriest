import XCTest
@testable import Caloriest

@MainActor
final class IngredientScanViewModelTests: BaseTestCase {

    private func makeScanningVM(
        ownProducts: [Food] = [],
        repo: MockIngredientRepository = MockIngredientRepository(),
        client: MockFoodSearchClient = MockFoodSearchClient(),
        warmer: MockFoodImageWarmer = MockFoodImageWarmer()
    ) -> IngredientScanViewModel {
        let vm = IngredientScanViewModel(
            uid: "uid-scan",
            ownProducts: OwnProducts(foods: ownProducts),
            ingredientRepository: repo,
            client: client,
            imageWarmer: warmer
        )
        vm.engine.stage = .scanning
        return vm
    }

    private func isLooking(_ stage: BarcodeScanEngine<Ingredient>.Stage) -> Bool {
        if case .looking = stage { return true }
        return false
    }

    private func detectedIngredient(_ stage: BarcodeScanEngine<Ingredient>.Stage) -> Ingredient? {
        if case let .detected(ingredient) = stage { return ingredient }
        return nil
    }

    private func notFoundBarcode(_ stage: BarcodeScanEngine<Ingredient>.Stage) -> String? {
        if case let .notFound(barcode) = stage { return barcode }
        return nil
    }

    private func errorMessage(_ stage: BarcodeScanEngine<Ingredient>.Stage) -> String? {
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

        vm.engine.handleBarcode("4820000000017")
        await vm.engine.lookupTask?.value

        XCTAssertEqual(detectedIngredient(vm.engine.stage)?.id, "ing-history-1",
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

        vm.engine.handleBarcode("5900000000011")
        await vm.engine.lookupTask?.value

        XCTAssertEqual(repo.findByBarcodeCallCount, 1,
                       "IngredientScanViewModel: the history check always runs first.")
        XCTAssertEqual(client.barcodeCallCount, 1,
                       "IngredientScanViewModel: only a history miss reaches proxy /v1/barcode.")
        XCTAssertEqual(client.barcodeLastEAN, "05900000000011",
                       "Spec (Domain/BarcodeFormat.gtin14): the proxy lookup receives the CANONICAL 14-digit GTIN " +
                           "'05900000000011', since handleBarcode canonicalizes the scanned 13-digit " +
                           "'5900000000011' before runLookup ever calls client.barcode.")
        let detected = detectedIngredient(vm.engine.stage)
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

        vm.engine.handleBarcode("4820000000099")
        await vm.engine.lookupTask?.value

        XCTAssertEqual(detectedIngredient(vm.engine.stage)?.source, .silpo,
                       "CLAUDE.md §6 (updated): scan acquisitions resolve FoodSource from the proxy's raw source " +
                           "string ('silpo' here) via FoodSource(rawValue:), not a hardcoded case. " +
                           "Catches the proxy source being ignored in favour of a fixed case.")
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

        vm.engine.handleBarcode("4820000000020")
        await vm.engine.lookupTask?.value

        let detected = try XCTUnwrap(detectedIngredient(vm.engine.stage))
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

        vm.engine.handleBarcode("5901234123457")
        await vm.engine.lookupTask?.value

        XCTAssertEqual(notFoundBarcode(vm.engine.stage), "05901234123457",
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

        vm.engine.handleBarcode("4820000000017")
        await vm.engine.lookupTask?.value

        XCTAssertEqual(errorMessage(vm.engine.stage), "Couldn't read your products. Try again.",
                       "A failed history read surfaces the error stage instead of silently falling through to the proxy.")
        XCTAssertEqual(client.barcodeCallCount, 0,
                       "A history-read failure must not mask itself by continuing to the proxy.")
    }

    func test_handleBarcode_proxyThrowsProxyError_transitionsToErrorWithMessage() async {
        let repo = MockIngredientRepository()
        let client = MockFoodSearchClient()
        client.barcodeHandler = { _ in throw ProxyError.unreachable }
        let vm = makeScanningVM(repo: repo, client: client)

        vm.engine.handleBarcode("4820000000017")
        await vm.engine.lookupTask?.value

        XCTAssertEqual(errorMessage(vm.engine.stage), ProxyError.unreachable.message,
                       "CLAUDE.md §7.2.5: a proxy failure surfaces its user-facing description on the error stage.")
    }

    func test_handleBarcode_duplicateDetection_isDeduped_singleLookup() async {
        let repo = MockIngredientRepository()
        let existing = Ingredient.makeMock(id: "ing-history-1", barcode: "04820000000017")
        repo.findByBarcodeHandler = { _, _ in existing }
        let client = MockFoodSearchClient()
        let vm = makeScanningVM(repo: repo, client: client)

        vm.engine.handleBarcode("4820000000017")
        await vm.engine.lookupTask?.value
        vm.engine.stage = .scanning
        vm.engine.handleBarcode("4820000000017")
        await vm.engine.lookupTask?.value

        XCTAssertEqual(repo.findByBarcodeCallCount, 1,
                       "CLAUDE.md §7.2.2 (pattern reused): the delegate fires repeatedly for the same code — " +
                           "lastHandled dedupes, so the same EAN never triggers a second lookup.")
    }

    func test_handleBarcode_whileNotScanning_isIgnored() {
        let repo = MockIngredientRepository()
        let client = MockFoodSearchClient()
        let vm = IngredientScanViewModel(
            uid: "uid-scan",
            ownProducts: OwnProducts(foods: []),
            ingredientRepository: repo,
            client: client
        )

        vm.engine.handleBarcode("4820000000017")

        XCTAssertNil(vm.engine.lookupTask,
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

        vm.engine.handleBarcode("4820000000017")
        await vm.engine.lookupTask?.value
        await vm.engine.tearDown()
        vm.engine.stage = .scanning
        vm.engine.handleBarcode("4820000000017")
        await vm.engine.lookupTask?.value

        XCTAssertEqual(repo.findByBarcodeCallCount, 2,
                       "tearDown clears lastHandled — after resuming scanning the user can scan the same barcode again.")
    }

    func test_resumeScanning_fromDetected_clearsLastHandledAndTransitionsToScanning() async {
        let repo = MockIngredientRepository()
        repo.findByBarcodeHandler = { _, _ in nil }
        let client = MockFoodSearchClient()
        client.barcodeHandler = { _ in MockFoodSearchClient.makeProduct(slug: "slug", name: "Product") }
        let vm = makeScanningVM(repo: repo, client: client)

        vm.engine.handleBarcode("1234567890123")
        await vm.engine.lookupTask?.value

        XCTAssertNotNil(detectedIngredient(vm.engine.stage), "Pre-condition: stage is .detected after proxy hit")

        await vm.engine.resumeScanning()

        if case .scanning = vm.engine.stage {
        } else if case .unsupported = vm.engine.stage {
        } else {
            XCTFail("resumeScanning must transition to .scanning (or .unsupported on Simulator); got \(String(describing: vm.engine.stage))")
        }

        vm.engine.stage = .scanning
        vm.engine.handleBarcode("1234567890123")
        await vm.engine.lookupTask?.value

        XCTAssertEqual(repo.findByBarcodeCallCount, 2,
                       "resumeScanning clears lastHandled so the same barcode can be rescanned after the user dismisses detected. " +
                           "Catches resumeScanning forgetting to clear lastHandled (without the clear the second handleBarcode " +
                           "is deduped and findByBarcodeCallCount stays at 1).")
    }

    func test_handleBarcode_historyHit_withImageURL_warmsExactlyOnceWithThatURLAndDeadline1_0() async throws {
        let repo = MockIngredientRepository()
        let existing = Ingredient.makeMock(
            id: "ing-warm-history", name: "Warmed History Ingredient", barcode: "04820000000030",
            imageURL: "https://caloriest-api.comeodore.services/v1/image/warmed-history-ingredient"
        )
        repo.findByBarcodeHandler = { _, _ in existing }
        let client = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        let vm = makeScanningVM(repo: repo, client: client, warmer: warmer)

        vm.engine.handleBarcode("4820000000030")
        await vm.engine.lookupTask?.value

        XCTAssertEqual(warmer.callCount, 1,
                       "Owner decision 2026-08-19 (FoodImageWarmup.detectedCardDeadline): a history hit with a " +
                           "valid imageURL must call warm(...) exactly once via deliverPick. " +
                           "Catches a missing warm call on the history-hit path.")
        let expectedURL = try XCTUnwrap(
            URL(string: "https://caloriest-api.comeodore.services/v1/image/warmed-history-ingredient")
        )
        XCTAssertEqual(warmer.lastURLs, [expectedURL],
                       "warm must be called with exactly [thatURL] — catches passing an empty/wrong/extra-element array.")
        XCTAssertEqual(warmer.lastDeadline, 1.0,
                       "Owner decision 2026-08-19: the scan detected-card warm deadline is a fixed 1.0s " +
                           "(FoodImageWarmup.detectedCardDeadline, raised from 0.6s) — deliverPick relies on the " +
                           "convenience warm(imageURL:deadline:) default. Catches a wrong literal or a dropped deadline.")
        XCTAssertNotNil(detectedIngredient(vm.engine.stage),
                        "The history-hit path must still reach .detected after the warm call completes.")
    }

    func test_handleBarcode_historyMiss_proxyHit_withImageURL_warmsExactlyOnceWithThatURLAndDeadline1_0() async throws {
        let repo = MockIngredientRepository()
        let client = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        client.barcodeHandler = { ean in
            MockFoodSearchClient.makeProduct(
                barcode: ean, slug: "warmed-proxy-ingredient", name: "Warmed Proxy Ingredient",
                imageURL: "https://caloriest-api.comeodore.services/v1/image/warmed-proxy-ingredient",
                kcal: 150, protein: 6, fat: 4, carbs: 18
            )
        }
        let vm = makeScanningVM(repo: repo, client: client, warmer: warmer)

        vm.engine.handleBarcode("4820000000031")
        await vm.engine.lookupTask?.value

        XCTAssertEqual(warmer.callCount, 1,
                       "Owner decision 2026-08-19 (FoodImageWarmup.detectedCardDeadline): a proxy hit with a valid " +
                           "imageURL must ALSO call warm(...) exactly once via deliverPick — the contract is " +
                           "symmetric across both resolution paths. Catches the proxy-hit branch skipping the prewarm.")
        let expectedURL = try XCTUnwrap(
            URL(string: "https://caloriest-api.comeodore.services/v1/image/warmed-proxy-ingredient")
        )
        XCTAssertEqual(warmer.lastURLs, [expectedURL],
                       "warm must be called with exactly [thatURL] on the proxy-hit path too.")
        XCTAssertEqual(warmer.lastDeadline, 1.0,
                       "Owner decision 2026-08-19: deadline is a fixed 1.0s on the proxy-hit path too.")
        XCTAssertNotNil(detectedIngredient(vm.engine.stage),
                        "The proxy-hit path must still reach .detected after the warm call completes.")
    }

    func test_handleBarcode_historyHit_nilImageURL_doesNotCallWarmer_stillTransitionsToDetected() async {
        let repo = MockIngredientRepository()
        let existing = Ingredient.makeMock(id: "ing-no-image", name: "No Image Ingredient", barcode: "04820000000032")
        repo.findByBarcodeHandler = { _, _ in existing }
        let client = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        let vm = makeScanningVM(repo: repo, client: client, warmer: warmer)

        vm.engine.handleBarcode("4820000000032")
        await vm.engine.lookupTask?.value

        XCTAssertEqual(warmer.callCount, 0,
                       "FoodImageWarming.warm(imageURL:) guards on a nil/empty URL before ever calling " +
                           "warm(urls:deadline:) — a history hit with no imageURL must NOT trigger a warm call. " +
                           "Catches warm being invoked unconditionally regardless of imageURL presence.")
        XCTAssertNotNil(detectedIngredient(vm.engine.stage),
                        "The VM must still transition to .detected when there is no image to warm.")
    }

    func test_handleBarcode_withImage_stageStaysLookingUntilWarmerResolves_thenDetected() async {
        let repo = MockIngredientRepository()
        let existing = Ingredient.makeMock(
            id: "ing-gated", name: "Gated Ingredient", barcode: "04820000000033",
            imageURL: "https://x.test/gated-ingredient.jpg"
        )
        repo.findByBarcodeHandler = { _, _ in existing }
        let client = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        let entryGate = AsyncGate()
        let releaseGate = AsyncGate()
        warmer.warmHandler = { _, _ in
            await entryGate.open()
            await releaseGate.wait()
        }
        let vm = makeScanningVM(repo: repo, client: client, warmer: warmer)

        vm.engine.handleBarcode("4820000000033")
        await entryGate.wait()

        XCTAssertTrue(isLooking(vm.engine.stage),
                      "While warm(...) is still pending inside deliverPick, the stage must stay .looking — NOT " +
                          ".detected. Catches transitioning to .detected before awaiting warm.")
        XCTAssertNil(detectedIngredient(vm.engine.stage),
                     "No detected Ingredient is exposed before warm resolves.")

        await releaseGate.open()
        await vm.engine.lookupTask?.value

        XCTAssertNotNil(detectedIngredient(vm.engine.stage),
                        "Once warm(...) resolves, the stage advances to .detected.")
    }

    func test_handleBarcode_tearDownWhileWarmerPending_neverTransitionsToDetected() async {
        let repo = MockIngredientRepository()
        let existing = Ingredient.makeMock(
            id: "ing-cancelled", name: "Cancelled Ingredient", barcode: "04820000000034",
            imageURL: "https://x.test/cancelled-ingredient.jpg"
        )
        repo.findByBarcodeHandler = { _, _ in existing }
        let client = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        let entryGate = AsyncGate()
        let releaseGate = AsyncGate()
        warmer.warmHandler = { _, _ in
            await entryGate.open()
            await releaseGate.wait()
        }
        let vm = makeScanningVM(repo: repo, client: client, warmer: warmer)

        vm.engine.handleBarcode("4820000000034")
        await entryGate.wait()

        await vm.engine.tearDown()
        await releaseGate.open()
        try? await Task.sleep(for: .milliseconds(150))

        XCTAssertNil(detectedIngredient(vm.engine.stage),
                     "Cancelling the lookup task via tearDown() while warm(...) is still in flight must prevent " +
                         "the .detected transition once warm resolves. Catches a missing Task.isCancelled guard " +
                         "after the warm await in deliverPick.")
    }
}
