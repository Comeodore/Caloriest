import XCTest
@testable import Caloriest

@MainActor
final class UnknownSourceTests: BaseTestCase {

    private let base = "https://stub.test"

    override func tearDown() {
        URLProtocolStub.reset()
        super.tearDown()
    }

    private func makeClient() -> FoodSearchClient {
        FoodSearchClient(baseURL: base, session: URLProtocolStub.makeStubbedSession(), tokenProvider: { "token" })
    }

    private let productJSON = """
    {"found":true,"source":"varus","barcode":"04820000000055","slug":"varus:buckwheat","name":"Гречка",
     "brand":"Жменька","isLiquid":false,"defaultServingG":null,
     "per100g":{"kcal":343,"protein":13,"fat":3.4,"carbs":71}}
    """

    func test_searchHit_fromNewShop_canBePicked() async throws {
        URLProtocolStub.respond(json: """
        {"items":[{"slug":"varus:buckwheat","name":"Гречка","brand":"Жменька",
         "kcal100":343,"protein100":13,"fat100":3.4,"carbs100":71,"isLiquid":false,"source":"varus"}]}
        """)

        let hits = try await makeClient().search(query: "гречка").items
        let food = try XCTUnwrap(SearchViewModel.makeInstantSelectedFood(hit: XCTUnwrap(hits.first)))

        XCTAssertEqual(food.name, "Гречка")
        XCTAssertEqual(food.source, .zakaz)
        XCTAssertEqual(food.provenance, .remote(slug: "varus:buckwheat", barcode: nil))
    }

    func test_scan_productFromNewShop_isDetected() async {
        URLProtocolStub.respond(json: productJSON)
        let vm = ScanViewModel(
            uid: "u",
            foodRepository: MockFoodRepository(),
            client: makeClient(),
            imageWarmer: MockFoodImageWarmer()
        )
        vm.engine.stage = .scanning

        vm.engine.handleBarcode("4820000000055")
        await vm.engine.lookupTask?.value

        guard case let .detected(food) = vm.engine.stage else { return XCTFail("stage is \(vm.engine.stage)") }
        XCTAssertEqual(food.provenance, .remote(slug: "varus:buckwheat", barcode: "04820000000055"))
    }
}
