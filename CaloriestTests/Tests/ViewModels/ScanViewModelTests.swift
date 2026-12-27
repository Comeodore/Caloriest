import XCTest
@testable import Caloriest

@MainActor
final class ScanViewModelTests: BaseTestCase {

    private func makeVM(
        repo: MockFoodRepository = MockFoodRepository(),
        client: MockFoodSearchClient = MockFoodSearchClient()
    ) -> ScanViewModel {
        let vm = ScanViewModel(
            uid: "uid-scan",
            foodRepository: repo,
            client: client,
            imageWarmer: MockFoodImageWarmer(),
            camera: MockScannerCamera()
        )
        vm.engine.stage = .scanning
        return vm
    }

    private func detectedFood(_ stage: BarcodeScanEngine<SelectedFood>.Stage) -> SelectedFood? {
        if case let .detected(food) = stage { return food }
        return nil
    }

    func test_scannedShopProduct_carriesItsSourceAndBarcode() async {
        let repo = MockFoodRepository()
        let client = MockFoodSearchClient()
        client.barcodeHandler = { ean in
            MockFoodSearchClient.makeProduct(
                found: true,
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

        vm.engine.handleBarcode("0009800895007")
        await vm.engine.lookupTask?.value

        let selected = detectedFood(vm.engine.stage)
        XCTAssertEqual(selected?.name, "Mock Bar",
                       "A proxy hit produces a detected SelectedFood")
        XCTAssertEqual(selected?.source, .zakaz,
                       "SelectedFood.source is parsed from the proxy's raw source string at construction — a 'zakaz' " +
                           "barcode hit must carry source == .zakaz. Catches the source being dropped or defaulted " +
                           "to a fixed case.")
        if case let .remote(slug, barcode) = selected?.provenance {
            XCTAssertEqual(slug, "mock-product-slug",
                           ".remote provenance carries the slug from the proxy response")
            XCTAssertEqual(barcode, "00009800895007",
                           "BarcodeFormat.gtin14: the 13-digit scanned EAN '0009800895007' is canonicalized to the " +
                               "14-digit GTIN form BEFORE the delegate's runLookup(barcode:) is invoked — .remote " +
                               "provenance must carry the padded '00009800895007', not the raw scan. Catches " +
                               "canonicalization being skipped or applied after provenance is built.")
        } else {
            XCTFail(
                "Proxy hit must carry .remote provenance, got \(String(describing: selected?.provenance))"
            )
        }
        XCTAssertEqual(repo.findByBarcodeCallCount, 1,
                       "The local lookup is always attempted first before the proxy")
    }

    func test_scannedShopProduct_offersItsServing() throws {
        let product = MockFoodSearchClient.makeProduct(
            source: "zakaz", barcode: "04820000000902", slug: "schweppes-tonic-330-scan", name: "Schweppes Тонік",
            isLiquid: true, defaultServingG: 330, kcal: 34, protein: 0, fat: 0, carbs: 8.4
        )

        let selected = try XCTUnwrap(
            ScanViewModel.makeSelectedFood(barcode: "04820000000902", product: product),
            "A found product with a valid source and complete per100g must produce a SelectedFood."
        )

        XCTAssertEqual(selected.defaultServingG ?? -1, 330, accuracy: 0.001,
                       "ScanViewModel.makeSelectedFood must thread product.defaultServingG straight into " +
                           "SelectedFood.defaultServingG (was hardcoded nil) — scanning a 330ml Schweppes can must " +
                           "prefill the portion picker at 330g instead of the 100g default. Catches the field being " +
                           "dropped back to a hardcoded nil.")
    }
}
