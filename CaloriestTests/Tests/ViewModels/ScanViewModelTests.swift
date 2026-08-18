import XCTest
@testable import Caloriest

@MainActor
final class ScanViewModelTests: BaseTestCase {

    private func makeVM(
        repo: MockFoodRepository = MockFoodRepository(),
        client: MockFoodSearchClient = MockFoodSearchClient(),
        warmer: MockFoodImageWarmer = MockFoodImageWarmer()
    ) -> ScanViewModel {
        ScanViewModel(uid: "uid-scan", foodRepository: repo, client: client, imageWarmer: warmer)
    }

    private func detectedFood(_ stage: ScanViewModel.Stage) -> SelectedFood? {
        if case let .detected(food) = stage { return food }
        return nil
    }

    private func notFoundBarcode(_ stage: ScanViewModel.Stage) -> String? {
        if case let .notFound(barcode) = stage { return barcode }
        return nil
    }

    private func isError(_ stage: ScanViewModel.Stage) -> Bool {
        if case .error = stage { return true }
        return false
    }

    private func isLooking(_ stage: ScanViewModel.Stage) -> Bool {
        if case .looking = stage { return true }
        return false
    }

    func test_handleBarcode_localLibraryHit_detectsWithOwnLibraryProvenance_perSchema7_2_2() async {
        let repo = MockFoodRepository()
        var food = Food.makeMock(name: "Greek Yogurt", barcode: "08410123456789")
        food.id = "food-local-1"
        repo.findByBarcodeHandler = { _, _ in food }
        let client = MockFoodSearchClient()
        let vm = makeVM(repo: repo, client: client)

        vm.handleBarcode("8410123456789")
        await vm.lookupTask?.value

        let selected = detectedFood(vm.stage)
        XCTAssertEqual(selected?.name, "Greek Yogurt",
                       "CLAUDE.md §7.2.2 step 5: a local foods doc is reused before hitting the proxy")
        if case let .ownLibrary(foodId) = selected?.provenance {
            XCTAssertEqual(foodId, "food-local-1",
                           "CLAUDE.md §7.2.2 step 5: local hit uses .ownLibrary(foodId:) provenance with the existing food doc ID")
        } else {
            XCTFail("CLAUDE.md §7.2.2: expected .ownLibrary provenance, got \(String(describing: selected?.provenance))")
        }
        XCTAssertEqual(client.barcodeCallCount, 0,
                       "CLAUDE.md §7.2.2 step 5: the proxy is not called when the user already has this barcode in their library")
    }

    func test_handleBarcode_proxyHit_detectsWithRemoteProvenanceAndParsedSource_perSchema7_2_2() async {
        let repo = MockFoodRepository()
        let client = MockFoodSearchClient()
        client.barcodeHandler = { ean in
            MockFoodSearchClient.makeProduct(
                found: true,
                cached: true,
                source: "zakaz",
                barcode: ean,
                slug: "mock-product-slug",
                name: "Mock Bar",
                brand: "Brand X",
                kcal: 250,
                protein: 8,
                fat: 10,
                carbs: 35
            )
        }
        let vm = makeVM(repo: repo, client: client)

        vm.handleBarcode("0009800895007")
        await vm.lookupTask?.value

        let selected = detectedFood(vm.stage)
        XCTAssertEqual(selected?.name, "Mock Bar",
                       "CLAUDE.md §7.2.2 step 5: a proxy hit produces a detected SelectedFood")
        XCTAssertEqual(selected?.source, .zakaz,
                       "docs/decisions/food-data-source.md rev 2.3: SelectedFood.source is parsed from the proxy's " +
                           "raw source string at construction — a 'zakaz' barcode hit must carry source == .zakaz. " +
                           "Catches the source being dropped or defaulted to a fixed case.")
        if case let .remote(slug, barcode) = selected?.provenance {
            XCTAssertEqual(slug, "mock-product-slug",
                           "CLAUDE.md §7.2.2: .remote provenance carries the slug from the proxy response")
            XCTAssertEqual(barcode, "00009800895007",
                           "Spec (Domain/BarcodeFormat.gtin14, mirrored by BarcodeScanEngine.handleBarcode): the " +
                               "13-digit scanned EAN '0009800895007' is canonicalized to the 14-digit GTIN form " +
                               "BEFORE the delegate's runLookup(barcode:) is invoked — .remote provenance must " +
                               "carry the padded '00009800895007', not the raw scan. " +
                               "Catches canonicalization being skipped or applied after provenance is built.")
        } else {
            XCTFail(
                "CLAUDE.md §7.2.2: proxy hit must carry .remote provenance, got \(String(describing: selected?.provenance))"
            )
        }
        XCTAssertEqual(repo.findByBarcodeCallCount, 1,
                       "CLAUDE.md §7.2.2 step 5: the local lookup is always attempted first before the proxy")
    }

    func test_handleBarcode_proxyHit_unparseableSource_transitionsToNotFound_perStrictAttributionSpec() async {
        let repo = MockFoodRepository()
        let client = MockFoodSearchClient()
        client.barcodeHandler = { ean in
            MockFoodSearchClient.makeProduct(
                source: "tk",
                barcode: ean,
                slug: "legacy-slug",
                name: "Legacy Bar",
                kcal: 250
            )
        }
        let vm = makeVM(repo: repo, client: client)

        vm.handleBarcode("4820000000098")
        await vm.lookupTask?.value

        XCTAssertEqual(notFoundBarcode(vm.stage), "04820000000098",
                       "docs/decisions/food-data-source.md rev 2.3: an unparseable proxy source string (e.g. the " +
                           "historical 'tk') must fail the pick into the EXISTING miss path — makeSelectedFood " +
                           "returns nil and handleBarcode transitions to .notFound, never a fabricated FoodSource. " +
                           "Catches the source falling back to a default case instead of failing the pick. " +
                           "Spec (Domain/BarcodeFormat.gtin14): .notFound carries the canonicalized 14-digit GTIN " +
                           "'04820000000098', since handleBarcode canonicalizes the scanned '4820000000098' before " +
                           "it ever reaches runLookup/notFound.")
        XCTAssertNil(detectedFood(vm.stage),
                     "An unparseable source must never produce a .detected SelectedFood.")
    }

    func test_handleBarcode_proxyHit_mapsMacros_correctlyFromProxyMacros() async throws {
        let repo = MockFoodRepository()
        let client = MockFoodSearchClient()
        client.barcodeHandler = { ean in
            MockFoodSearchClient.makeProduct(
                found: true,
                barcode: ean,
                slug: "sushky-slug",
                name: "Сушки",
                kcal: 421.0,
                protein: 9.0,
                fat: 5.0,
                carbs: 84.0
            )
        }
        let vm = makeVM(repo: repo, client: client)

        vm.handleBarcode("2999300112866")
        await vm.lookupTask?.value

        let selected = try XCTUnwrap(detectedFood(vm.stage), "Stage must be .detected after a proxy hit")
        XCTAssertEqual(selected.per100g.kcal, 421.0, accuracy: 0.001,
                       "docs/decisions/food-data-source.md §Contract: per100g.kcal maps from ProxyMacros.kcal. " +
                           "Real TK product from ADR UA-specific barcode example.")
        XCTAssertEqual(selected.per100g.p, 9.0, accuracy: 0.001,
                       "docs/decisions/food-data-source.md §Contract: per100g.protein → CachedMacros.p")
        XCTAssertEqual(selected.per100g.f, 5.0, accuracy: 0.001,
                       "docs/decisions/food-data-source.md §Contract: per100g.fat → CachedMacros.f")
        XCTAssertEqual(selected.per100g.c, 84.0, accuracy: 0.001,
                       "docs/decisions/food-data-source.md §Contract: per100g.carbs → CachedMacros.c")
    }

    func test_makeSelectedFood_barcode_incompletePer100g_fatNil_returnsNil_expectedFromSpec() {
        let base = MockFoodSearchClient.makeProduct(
            source: "zakaz", barcode: "04820000000900", slug: "scan-incomplete-fat", name: "Incomplete Fat Product",
            kcal: 90, protein: 4, fat: 2, carbs: 12
        )
        let product = FoodProduct(
            found: base.found, cached: base.cached, source: base.source, barcode: base.barcode,
            slug: base.slug, name: base.name, brand: base.brand, isLiquid: base.isLiquid,
            defaultServingG: base.defaultServingG, servingName: base.servingName, emoji: base.emoji,
            imageURL: base.imageURL,
            per100g: ProxyMacros(kcal: base.per100g.kcal, protein: base.per100g.protein, fat: nil, carbs: base.per100g.carbs)
        )

        let selected = ScanViewModel.makeSelectedFood(barcode: "04820000000900", product: product)

        XCTAssertNil(selected,
                     "CLAUDE.md honest-numbers rule: ProxyMacros.complete requires ALL FOUR per100g fields " +
                         "non-nil — a barcode-scanned product missing fat must be dropped rather than promoted " +
                         "with a fabricated 0g fat. " +
                         "Mutant: a guard that checks kcal/protein/carbs but forgets fat would let this through.")
    }

    func test_makeSelectedFood_barcode_completePer100gIncludingZeros_neverZeroSubstituted_expectedFromSpec() throws {
        let product = MockFoodSearchClient.makeProduct(
            source: "zakaz", barcode: "04820000000901", slug: "scan-zero-macro-product", name: "Zero Macro Scan Product",
            kcal: 41, protein: 0, fat: 0, carbs: 10.1
        )

        let selected = try XCTUnwrap(
            ScanViewModel.makeSelectedFood(barcode: "04820000000901", product: product),
            "CLAUDE.md honest-numbers rule: a complete-but-zero macro set (protein=0, fat=0) is honest data, not " +
                "missing data — makeSelectedFood(barcode:product:) must still return a SelectedFood."
        )

        XCTAssertEqual(selected.per100g.kcal, 41, accuracy: 0.001, "The exact kcal value must survive untouched.")
        XCTAssertEqual(selected.per100g.p, 0, accuracy: 0.001,
                       "The genuine zero protein value must survive untouched — never dropped as if missing.")
        XCTAssertEqual(selected.per100g.f, 0, accuracy: 0.001, "The genuine zero fat value must survive untouched.")
        XCTAssertEqual(selected.per100g.c, 10.1, accuracy: 0.001,
                       "The exact carbs value must survive untouched — catches a field-swap or truncation mutant.")
    }

    func test_makeSelectedFood_barcode_defaultServingG_threadsFromProduct_expectedFromSpec() throws {
        let product = MockFoodSearchClient.makeProduct(
            source: "zakaz", barcode: "04820000000902", slug: "schweppes-tonic-330-scan", name: "Schweppes Тонік",
            isLiquid: true, defaultServingG: 330, kcal: 34, protein: 0, fat: 0, carbs: 8.4
        )

        let selected = try XCTUnwrap(
            ScanViewModel.makeSelectedFood(barcode: "04820000000902", product: product),
            "A found product with a valid source and complete per100g must produce a SelectedFood."
        )

        XCTAssertEqual(selected.defaultServingG ?? -1, 330, accuracy: 0.001,
                       "Task spec §3: ScanViewModel.makeSelectedFood must thread product.defaultServingG straight " +
                           "into SelectedFood.defaultServingG (was hardcoded nil) — scanning a 330ml Schweppes can " +
                           "must prefill the portion picker at 330g instead of the 100g default. " +
                           "Catches the field being dropped back to a hardcoded nil.")
    }

    func test_makeSelectedFood_barcode_nilDefaultServingG_staysNil_expectedFromSpec() throws {
        let product = MockFoodSearchClient.makeProduct(
            source: "zakaz", barcode: "04820000000903", slug: "moloko-950-bottle-scan", name: "Молоко 950мл",
            isLiquid: true, defaultServingG: nil, kcal: 60, protein: 3, fat: 3.2, carbs: 4.7
        )

        let selected = try XCTUnwrap(ScanViewModel.makeSelectedFood(barcode: "04820000000903", product: product))

        XCTAssertNil(selected.defaultServingG,
                     "Task spec §3: a 950ml bottle (multi-serving pack, proxy omits defaultServingG) must thread " +
                         "through as nil at this layer — never a fabricated 100. Catches a substituted non-nil fallback.")
    }

    func test_handleBarcode_proxyReturnsFoundFalse_transitionsToNotFound_perSchema7_2_2() async {
        let repo = MockFoodRepository()
        let client = MockFoodSearchClient()
        client.barcodeHandler = { ean in
            MockFoodSearchClient.makeNotFoundProduct(barcode: ean)
        }
        let vm = makeVM(repo: repo, client: client)

        vm.handleBarcode("0000000000000")
        await vm.lookupTask?.value

        XCTAssertEqual(notFoundBarcode(vm.stage), "00000000000000",
                       "CLAUDE.md §7.2.2: proxy found:false maps to .notFound carrying the scanned barcode. " +
                           "This is the state that offers 'Add Manually' (food-data-source.md §Consequences: honesty rule). " +
                           "Spec (Domain/BarcodeFormat.gtin14): the 13-digit scan is zero-padded to the 14-digit " +
                           "canonical GTIN '00000000000000' before .notFound is built.")
    }

    func test_handleBarcode_proxyReturnsNil_transitionsToNotFound_perSchema7_2_2() async {
        let repo = MockFoodRepository()
        let client = MockFoodSearchClient()
        client.barcodeHandler = { _ in nil }
        let vm = makeVM(repo: repo, client: client)

        vm.handleBarcode("0001112223334")
        await vm.lookupTask?.value

        XCTAssertEqual(notFoundBarcode(vm.stage), "00001112223334",
                       "CLAUDE.md §7.2.2: HTTP 404 (client returns nil) maps to .notFound. " +
                           "Spec source: 'guard let product, product.found else { transition(to: .notFound(barcode:)) }'. " +
                           "Spec (Domain/BarcodeFormat.gtin14): the scanned 13-digit code is canonicalized to the " +
                           "14-digit GTIN '00001112223334' before .notFound is built.")
    }

    func test_handleBarcode_sameBarcodeTwice_looksUpOnlyOnce_perSchema7_2_2_dedup() async {
        let repo = MockFoodRepository()
        let client = MockFoodSearchClient()
        let vm = makeVM(repo: repo, client: client)

        vm.handleBarcode("0123456789012")
        await vm.lookupTask?.value
        vm.handleBarcode("0123456789012")
        await vm.lookupTask?.value

        XCTAssertEqual(repo.findByBarcodeCallCount, 1,
                       "CLAUDE.md §7.2.2 step 4: 'dedup via lastHandled — same barcode looked up only once'. " +
                           "Spec source: 'guard barcode != lastHandled else { return }' in handleBarcode.")
    }

    func test_handleBarcode_differentBarcodesSequentially_lookUpBoth() async {
        let repo = MockFoodRepository()
        let client = MockFoodSearchClient()
        let vm = makeVM(repo: repo, client: client)

        vm.handleBarcode("1111111111111")
        await vm.lookupTask?.value

        vm.handleBarcode("2222222222222")
        await vm.lookupTask?.value

        XCTAssertEqual(repo.findByBarcodeCallCount, 2,
                       "CLAUDE.md §7.2.2: each distinct barcode triggers a new lookup. " +
                           "lastHandled only blocks the identical-barcode re-fire, not sequential different barcodes.")
    }

    func test_handleBarcode_proxyHit_imageURL_passesThroughFromProduct_perImageWiringSpec() async throws {
        let repo = MockFoodRepository()
        let client = MockFoodSearchClient()
        client.barcodeHandler = { ean in
            MockFoodSearchClient.makeProduct(
                barcode: ean,
                slug: "imaged-product",
                name: "Imaged Product",
                imageURL: "https://caloriest-api.comeodore.services/v1/image/imaged-product",
                kcal: 200
            )
        }
        let vm = makeVM(repo: repo, client: client)

        vm.handleBarcode("4820000000300")
        await vm.lookupTask?.value

        let selected = try XCTUnwrap(detectedFood(vm.stage))
        XCTAssertEqual(
            selected.imageURL,
            "https://caloriest-api.comeodore.services/v1/image/imaged-product",
            "Task spec (image wiring): ScanViewModel.makeSelectedFood must pass product.imageURL straight " +
                "through into SelectedFood.imageURL, mirroring emoji. " +
                "Catches: the field being dropped on the barcode-scan path."
        )
    }

    func test_handleBarcode_localLibraryHit_imageURL_passesThroughFromFoodDoc_perImageWiringSpec() async throws {
        let repo = MockFoodRepository()
        var food = Food.makeMock(name: "Library Food With Image", barcode: "08410999999999",
                                 imageURL: "https://caloriest-api.comeodore.services/v1/image/library-food")
        food.id = "food-local-image"
        repo.findByBarcodeHandler = { _, _ in food }
        let client = MockFoodSearchClient()
        let vm = makeVM(repo: repo, client: client)

        vm.handleBarcode("8410999999999")
        await vm.lookupTask?.value

        let selected = try XCTUnwrap(detectedFood(vm.stage))
        XCTAssertEqual(
            selected.imageURL,
            "https://caloriest-api.comeodore.services/v1/image/library-food",
            "Task spec (image wiring): a reused own-library Food doc's imageURL must pass through into the " +
                "detected SelectedFood exactly like emoji. Catches: the local-hit branch dropping imageURL " +
                "while the remote-hit branch keeps it."
        )
    }

    func test_handleBarcode_localHit_withoutId_transitionsToError() async {
        let repo = MockFoodRepository()
        var food = Food.makeMock(name: "Food Without ID", barcode: "09999999999999")
        food.id = nil
        repo.findByBarcodeHandler = { _, _ in food }
        let client = MockFoodSearchClient()
        let vm = makeVM(repo: repo, client: client)

        vm.handleBarcode("9999999999999")
        await vm.lookupTask?.value

        XCTAssertTrue(isError(vm.stage),
                      "CLAUDE.md §7.2.2: a local food doc returned without @DocumentID populated must transition to .error — " +
                          "a nil foodId cannot be used to build a SelectedFood provenance. " +
                          "Spec source: 'guard let foodId = existing.id else { transition(to: .error) }'")
    }

    func test_handleBarcode_proxyHit_withImageURL_warmsExactlyOnceWithThatURLAndDeadline1_0() async throws {
        let repo = MockFoodRepository()
        let client = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        client.barcodeHandler = { ean in
            MockFoodSearchClient.makeProduct(
                barcode: ean,
                slug: "remote-image-product",
                name: "Remote Image Product",
                imageURL: "https://caloriest-api.comeodore.services/v1/image/remote-image-product",
                kcal: 200
            )
        }
        let vm = makeVM(repo: repo, client: client, warmer: warmer)

        vm.handleBarcode("4820000000400")
        await vm.lookupTask?.value

        XCTAssertEqual(warmer.callCount, 1,
                       "Task spec (scan image prewarm) point 1: a remote /v1/barcode hit with a valid imageURL " +
                           "must call warm(...) exactly once. Catches a missing warm call on the remote path.")
        let expectedURL = try XCTUnwrap(URL(string: "https://caloriest-api.comeodore.services/v1/image/remote-image-product"))
        XCTAssertEqual(warmer.lastURLs, [expectedURL],
                       "Task spec (scan image prewarm) point 1: warm must be called with exactly [thatURL] — " +
                           "catches passing an empty/wrong/extra-element array.")
        XCTAssertEqual(warmer.lastDeadline, 1.0,
                       "Owner decision 2026-08-19: the scan detected-card warm deadline is a fixed 1.0s " +
                           "(FoodImageWarmup.detectedCardDeadline, raised from 0.6s). " +
                           "Catches a wrong literal or a dropped deadline parameter.")
        XCTAssertNotNil(detectedFood(vm.stage),
                        "The remote path must still reach .detected after the warm call completes.")
    }

    func test_handleBarcode_localLibraryHit_withImageURL_warmsExactlyOnceWithThatURLAndDeadline1_0() async throws {
        let repo = MockFoodRepository()
        var food = Food.makeMock(name: "Own Library Image Product", barcode: "08410111111111",
                                 imageURL: "https://caloriest-api.comeodore.services/v1/image/own-library-product")
        food.id = "food-own-library-image"
        repo.findByBarcodeHandler = { _, _ in food }
        let client = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        let vm = makeVM(repo: repo, client: client, warmer: warmer)

        vm.handleBarcode("8410111111111")
        await vm.lookupTask?.value

        XCTAssertEqual(warmer.callCount, 1,
                       "Task spec (scan image prewarm) point 1: an own-library findByBarcode hit with a valid " +
                           "imageURL must ALSO call warm(...) exactly once — the contract is symmetric across " +
                           "both resolution paths. Catches the own-library branch skipping the prewarm entirely.")
        let expectedURL = try XCTUnwrap(URL(string: "https://caloriest-api.comeodore.services/v1/image/own-library-product"))
        XCTAssertEqual(warmer.lastURLs, [expectedURL],
                       "Task spec (scan image prewarm) point 1: warm must be called with exactly [thatURL] on the " +
                           "own-library path too.")
        XCTAssertEqual(warmer.lastDeadline, 1.0,
                       "Owner decision 2026-08-19: the scan detected-card warm deadline is a fixed 1.0s on the " +
                           "own-library path too (FoodImageWarmup.detectedCardDeadline, raised from 0.6s).")
        XCTAssertNotNil(detectedFood(vm.stage),
                        "The own-library path must still reach .detected after the warm call completes.")
    }

    func test_handleBarcode_proxyHit_nilImageURL_doesNotCallWarmer_stillTransitionsToDetected() async {
        let repo = MockFoodRepository()
        let client = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        client.barcodeHandler = { ean in
            MockFoodSearchClient.makeProduct(
                barcode: ean, slug: "no-image-product", name: "No Image Product", imageURL: nil, kcal: 150
            )
        }
        let vm = makeVM(repo: repo, client: client, warmer: warmer)

        vm.handleBarcode("4820000000500")
        await vm.lookupTask?.value

        XCTAssertEqual(warmer.callCount, 0,
                       "Task spec (scan image prewarm) point 2: a nil imageURL must NOT trigger a warm call. " +
                           "Catches warm being called unconditionally regardless of imageURL presence.")
        XCTAssertNotNil(detectedFood(vm.stage),
                        "Task spec (scan image prewarm) point 2: the VM must still transition to .detected when " +
                            "there is no image to warm.")
    }

    func test_handleBarcode_proxyHit_whitespaceOnlyImageURL_doesNotCallWarmer_stillTransitionsToDetected() async {
        let repo = MockFoodRepository()
        let client = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        client.barcodeHandler = { ean in
            MockFoodSearchClient.makeProduct(
                barcode: ean, slug: "blank-image-product", name: "Blank Image Product", imageURL: "   ", kcal: 150
            )
        }
        let vm = makeVM(repo: repo, client: client, warmer: warmer)

        vm.handleBarcode("4820000000600")
        await vm.lookupTask?.value

        XCTAssertEqual(warmer.callCount, 0,
                       "Task spec (scan image prewarm) point 2: a whitespace-only imageURL must NOT trigger a " +
                           "warm call after trimming. Catches a missing trimmingCharacters(in: .whitespacesAndNewlines) " +
                           "before the emptiness check.")
        XCTAssertNotNil(detectedFood(vm.stage),
                        "Task spec (scan image prewarm) point 2: whitespace-only imageURL must still reach .detected.")
    }

    func test_handleBarcode_localLibraryHit_emptyImageURL_doesNotCallWarmer_stillTransitionsToDetected() async {
        let repo = MockFoodRepository()
        var food = Food.makeMock(name: "Empty Image Own Library Food", barcode: "08410222222222", imageURL: "")
        food.id = "food-empty-image"
        repo.findByBarcodeHandler = { _, _ in food }
        let client = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        let vm = makeVM(repo: repo, client: client, warmer: warmer)

        vm.handleBarcode("8410222222222")
        await vm.lookupTask?.value

        XCTAssertEqual(warmer.callCount, 0,
                       "Task spec (scan image prewarm) point 2: an empty-string imageURL on the own-library path " +
                           "must NOT trigger a warm call. Catches the own-library branch treating an empty string " +
                           "as a truthy URL.")
        XCTAssertNotNil(detectedFood(vm.stage),
                        "Task spec (scan image prewarm) point 2: empty imageURL on the own-library path must still " +
                            "reach .detected.")
    }

    func test_handleBarcode_proxyHit_withImage_stageStaysLookingUntilWarmerResolves_thenDetected() async {
        let repo = MockFoodRepository()
        let client = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        let entryGate = AsyncGate()
        let releaseGate = AsyncGate()
        warmer.warmHandler = { _, _ in
            await entryGate.open()
            await releaseGate.wait()
        }
        client.barcodeHandler = { ean in
            MockFoodSearchClient.makeProduct(
                barcode: ean, slug: "gated-remote-product", name: "Gated Remote Product",
                imageURL: "https://x.test/gated-remote.jpg", kcal: 100
            )
        }
        let vm = makeVM(repo: repo, client: client, warmer: warmer)

        vm.handleBarcode("4820000000700")
        await entryGate.wait()

        XCTAssertTrue(isLooking(vm.stage),
                      "Task spec (scan image prewarm) point 3: while warm(...) is still pending, the stage must " +
                          "stay .looking — NOT .detected. Catches transitioning to .detected before awaiting warm.")
        XCTAssertNil(detectedFood(vm.stage),
                     "Task spec (scan image prewarm) point 3: no SelectedFood is exposed before warm resolves.")

        await releaseGate.open()
        await vm.lookupTask?.value

        XCTAssertNotNil(detectedFood(vm.stage),
                        "Task spec (scan image prewarm) point 3: once warm(...) resolves, the stage DOES advance " +
                            "to .detected.")
    }

    func test_handleBarcode_localLibraryHit_withImage_stageStaysLookingUntilWarmerResolves_thenDetected() async {
        let repo = MockFoodRepository()
        var food = Food.makeMock(name: "Gated Own Library Food", barcode: "08410333333333",
                                 imageURL: "https://x.test/gated-own-library.jpg")
        food.id = "food-gated-own-library"
        repo.findByBarcodeHandler = { _, _ in food }
        let client = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        let entryGate = AsyncGate()
        let releaseGate = AsyncGate()
        warmer.warmHandler = { _, _ in
            await entryGate.open()
            await releaseGate.wait()
        }
        let vm = makeVM(repo: repo, client: client, warmer: warmer)

        vm.handleBarcode("8410333333333")
        await entryGate.wait()

        XCTAssertTrue(isLooking(vm.stage),
                      "Task spec (scan image prewarm) point 3: the own-library path must ALSO stay .looking while " +
                          "warm(...) is pending — the ordering guarantee is not remote-only. Catches the " +
                          "own-library branch calling transition(to: .detected) before/without awaiting warm.")

        await releaseGate.open()
        await vm.lookupTask?.value

        XCTAssertNotNil(detectedFood(vm.stage),
                        "Task spec (scan image prewarm) point 3: once warm(...) resolves, the own-library path " +
                            "advances to .detected too.")
    }

    func test_handleBarcode_tearDownWhileWarmerPending_neverTransitionsToDetected() async {
        let repo = MockFoodRepository()
        let client = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        let entryGate = AsyncGate()
        let releaseGate = AsyncGate()
        warmer.warmHandler = { _, _ in
            await entryGate.open()
            await releaseGate.wait()
        }
        client.barcodeHandler = { ean in
            MockFoodSearchClient.makeProduct(
                barcode: ean, slug: "cancelled-product", name: "Cancelled Product",
                imageURL: "https://x.test/cancelled.jpg", kcal: 100
            )
        }
        let vm = makeVM(repo: repo, client: client, warmer: warmer)

        vm.handleBarcode("4820000000800")
        await entryGate.wait()

        await vm.tearDown()
        await releaseGate.open()
        try? await Task.sleep(for: .milliseconds(150))

        XCTAssertNil(detectedFood(vm.stage),
                     "Task spec (scan image prewarm) point 4: cancelling the lookup task via tearDown() while " +
                         "warm(...) is still in flight must prevent the .detected transition once warm resolves. " +
                         "Catches a missing Task.isCancelled guard after the warm await.")
    }
}
