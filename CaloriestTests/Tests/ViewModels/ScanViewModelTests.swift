import CaloriestShared
import XCTest
@testable import Caloriest

@MainActor
final class ScanViewModelTests: BaseTestCase {

    private func makeVM(
        repo: MockFoodRepository = MockFoodRepository(),
        client: MockFoodSearchClient = MockFoodSearchClient()
    ) -> ScanViewModel {
        ScanViewModel(uid: "uid-scan", foodRepository: repo, client: client)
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

    func test_handleBarcode_localLibraryHit_detectsWithOwnLibraryProvenance_perSchema7_2_2() async {
        let repo = MockFoodRepository()
        var food = Food.makeMock(name: "Greek Yogurt", barcode: "8410123456789")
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

    func test_handleBarcode_proxyHit_detectsWithRemoteProvenance_perSchema7_2_2() async {
        let repo = MockFoodRepository()
        let client = MockFoodSearchClient()
        client.barcodeHandler = { ean in
            MockFoodSearchClient.makeProduct(
                found: true,
                cached: true,
                source: "tk",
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
        if case let .remote(slug, barcode, source) = selected?.provenance {
            XCTAssertEqual(slug, "mock-product-slug",
                           "CLAUDE.md §7.2.2: .remote provenance carries the slug from the proxy response")
            XCTAssertEqual(barcode, "0009800895007",
                           "CLAUDE.md §7.2.2: .remote provenance carries the scanned EAN as barcode")
            XCTAssertEqual(source, "tk",
                           "ScanViewModel.makeSelectedFood: the proxy's raw source string threads through verbatim " +
                               "into .remote(source:) — it is NOT hardcoded to a fixed value. " +
                               "Catches the source being dropped (nil) or overwritten with a constant.")
        } else {
            XCTFail(
                "CLAUDE.md §7.2.2: proxy hit must carry .remote provenance, got \(String(describing: selected?.provenance))"
            )
        }
        XCTAssertEqual(repo.findByBarcodeCallCount, 1,
                       "CLAUDE.md §7.2.2 step 5: the local lookup is always attempted first before the proxy")
    }

    func test_handleBarcode_proxyHit_zakazSource_threadsIntoRemoteProvenance() async {
        let repo = MockFoodRepository()
        let client = MockFoodSearchClient()
        client.barcodeHandler = { ean in
            MockFoodSearchClient.makeProduct(
                found: true,
                cached: true,
                source: "zakaz",
                barcode: ean,
                slug: "zakaz-product-slug",
                name: "Zakaz Bar",
                kcal: 300
            )
        }
        let vm = makeVM(repo: repo, client: client)

        vm.handleBarcode("4820000000200")
        await vm.lookupTask?.value

        let selected = detectedFood(vm.stage)
        guard case let .remote(_, _, source) = selected?.provenance else {
            return XCTFail("Expected .remote provenance, got \(String(describing: selected?.provenance))")
        }
        XCTAssertEqual(source, "zakaz",
                       "ScanViewModel.makeSelectedFood: a proxy source of 'zakaz' must thread through unchanged — " +
                           "this is the value FoodRepository later resolves to FoodSource.zakaz. " +
                           "Catches the source being coerced to a hardcoded 'tk'/'gemini' constant.")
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

    func test_handleBarcode_proxyReturnsFoundFalse_transitionsToNotFound_perSchema7_2_2() async {
        let repo = MockFoodRepository()
        let client = MockFoodSearchClient()
        client.barcodeHandler = { ean in
            MockFoodSearchClient.makeNotFoundProduct(barcode: ean)
        }
        let vm = makeVM(repo: repo, client: client)

        vm.handleBarcode("0000000000000")
        await vm.lookupTask?.value

        XCTAssertEqual(notFoundBarcode(vm.stage), "0000000000000",
                       "CLAUDE.md §7.2.2: proxy found:false maps to .notFound carrying the scanned barcode. " +
                           "This is the state that offers 'Add Manually' (food-data-source.md §Consequences: honesty rule).")
    }

    func test_handleBarcode_proxyReturnsNil_transitionsToNotFound_perSchema7_2_2() async {
        let repo = MockFoodRepository()
        let client = MockFoodSearchClient()
        client.barcodeHandler = { _ in nil }
        let vm = makeVM(repo: repo, client: client)

        vm.handleBarcode("0001112223334")
        await vm.lookupTask?.value

        XCTAssertEqual(notFoundBarcode(vm.stage), "0001112223334",
                       "CLAUDE.md §7.2.2: HTTP 404 (client returns nil) maps to .notFound. " +
                           "Spec source: 'guard let product, product.found else { transition(to: .notFound(barcode:)) }'")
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
        var food = Food.makeMock(name: "Library Food With Image", barcode: "8410999999999",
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
        var food = Food.makeMock(name: "Food Without ID", barcode: "9999999999999")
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
}
