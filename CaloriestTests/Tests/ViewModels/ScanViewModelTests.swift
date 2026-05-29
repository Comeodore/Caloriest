import CaloriestShared
import XCTest
@testable import Caloriest

@MainActor
final class ScanViewModelTests: BaseTestCase {

    private func makeVM(
        repo: MockFoodRepository = MockFoodRepository(),
        client: MockOpenFoodFactsClient = MockOpenFoodFactsClient()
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
        let client = MockOpenFoodFactsClient()
        let vm = makeVM(repo: repo, client: client)

        vm.handleBarcode("8410123456789")
        await vm.lookupTask?.value

        let selected = detectedFood(vm.stage)
        XCTAssertEqual(selected?.name, "Greek Yogurt",
                       "CLAUDE.md §7.2.2 step 5: a local foods doc is reused before hitting OFF")
        XCTAssertEqual(selected?.provenance, .ownLibrary(foodId: "food-local-1"),
                       "CLAUDE.md §7.2.2 step 5: local hit logs against the existing foodId (ownLibrary provenance)")
        XCTAssertEqual(client.productCallCount, 0,
                       "CLAUDE.md §7.2.2 step 5: OFF is not called when the user already has this barcode")
    }

    func test_handleBarcode_offHitWithKcal_detectsWithOpenFoodFactsProvenance_perSchema7_2_2() async throws {
        let repo = MockFoodRepository()
        let client = MockOpenFoodFactsClient()
        let product = try MockOpenFoodFactsClient.makeProduct(code: "0009800895007", name: "Mock Bar", kcal: 250)
        client.productHandler = { code in try MockOpenFoodFactsClient.productResponse(product, code: code) }
        let vm = makeVM(repo: repo, client: client)

        vm.handleBarcode("0009800895007")
        await vm.lookupTask?.value

        let selected = detectedFood(vm.stage)
        XCTAssertEqual(selected?.name, "Mock Bar",
                       "CLAUDE.md §7.2.2 step 5: an OFF miss locally then a valid OFF hit produces a detected SelectedFood")
        if case let .openFoodFacts(barcode, _) = selected?.provenance {
            XCTAssertEqual(barcode, "0009800895007",
                           "CLAUDE.md §7.2.2 step 5: OFF hit carries openFoodFacts provenance with the scanned barcode")
        } else {
            XCTFail(
                "CLAUDE.md §7.2.2 step 5: an OFF hit must carry openFoodFacts provenance, got \(String(describing: selected?.provenance))"
            )
        }
        XCTAssertEqual(repo.findByBarcodeCallCount, 1,
                       "CLAUDE.md §7.2.2 step 5: the local lookup is always attempted first")
    }

    func test_handleBarcode_offReturnsStatusZero_transitionsToNotFound_perSchema7_2_2() async {
        let repo = MockFoodRepository()
        let client = MockOpenFoodFactsClient()
        let vm = makeVM(repo: repo, client: client)

        vm.handleBarcode("0000000000000")
        await vm.lookupTask?.value

        XCTAssertEqual(notFoundBarcode(vm.stage), "0000000000000",
                       "CLAUDE.md §7.2.2: OFF status:0 maps to .notFound carrying the scanned barcode " +
                           "(the state that offers Add Manually)")
    }

    func test_handleBarcode_offHitWithoutKcal_transitionsToError_perSchema7_2_5() async {
        let repo = MockFoodRepository()
        let client = MockOpenFoodFactsClient()
        client.productHandler = { code in
            let json = Data("""
            {"code":"\(code)","status":1,"status_verbose":"found","product":{"code":"\(
                code
            )","product_name":"No Kcal","nutriments":{"proteins_100g":5}}}
            """.utf8)
            return try JSONDecoder().decode(OFFProductResponse.self, from: json)
        }
        let vm = makeVM(repo: repo, client: client)

        vm.handleBarcode("0001112223334")
        await vm.lookupTask?.value

        XCTAssertTrue(isError(vm.stage),
                      "CLAUDE.md §7.2.5: 'Reject any hit that lacks energy-kcal_100g' — a kcal-less OFF product " +
                          "must not become a detected row; it transitions to .error")
    }

    func test_handleBarcode_sameBarcodeTwice_looksUpOnlyOnce_perSchema7_2_2_dedup() async {
        let repo = MockFoodRepository()
        let client = MockOpenFoodFactsClient()
        let vm = makeVM(repo: repo, client: client)

        vm.handleBarcode("0123456789012")
        await vm.lookupTask?.value
        vm.handleBarcode("0123456789012")
        await vm.lookupTask?.value

        XCTAssertEqual(repo.findByBarcodeCallCount, 1,
                       "CLAUDE.md §7.2.2 step 4: the same barcode is de-duplicated and looked up once")
    }
}
