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
    {"found":true,"cached":true,"source":"varus","barcode":"04820000000055","slug":"varus:buckwheat","name":"Гречка",
     "brand":"Жменька","isLiquid":false,"defaultServingG":80,
     "per100g":{"kcal":343,"protein":13,"fat":3.4,"carbs":71}}
    """

    func test_searchHit_fromNewShop_canBePicked() async throws {
        URLProtocolStub.respond(json: """
        {"query":"гречка","page":0,"count":1,"items":[{"slug":"varus:buckwheat","name":"Гречка","brand":"Жменька",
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

    func test_scan_ingredientFromNewShop_isDetected() async {
        URLProtocolStub.respond(json: productJSON)
        let vm = IngredientScanViewModel(
            uid: "u",
            ownProducts: OwnProducts(foods: []),
            ingredientRepository: MockIngredientRepository(),
            client: makeClient(),
            imageWarmer: MockFoodImageWarmer()
        )
        vm.engine.stage = .scanning

        vm.engine.handleBarcode("4820000000055")
        await vm.engine.lookupTask?.value

        guard case let .detected(ingredient) = vm.engine.stage else { return XCTFail("stage is \(vm.engine.stage)") }
        XCTAssertEqual(ingredient.name, "Гречка")
    }

    func test_sharedRecipe_withUnknownSource_isImported() async throws {
        URLProtocolStub.respond(json: """
        {"v":1,"d":[{"n":"Каша","ing":[{"n":"Гречка","g":100,"p":{"k":343,"p":13,"f":3.4,"c":71},"s":"varus"}],
         "raw":100,"t":{"k":343,"p":13,"f":3.4,"c":71},"p":{"k":343,"p":13,"f":3.4,"c":71}}]}
        """)
        let repository = SharedRecipeRepository(
            client: RecipeShareClient(baseURL: base, session: URLProtocolStub.makeStubbedSession()),
            tokenProvider: { "token" }
        )

        let dishes = try await repository.fetch(token: "t")

        XCTAssertEqual(dishes.first?.ingredients.first?.name, "Гречка")
        XCTAssertEqual(dishes.first?.ingredients.first?.source, .zakaz)
    }
}
