import XCTest
@testable import Caloriest

@MainActor
final class ScanFlowTests: BaseTestCase {

    private let milk = "4820000000017"
    private let bread = "4820000000048"

    override func setUp() {
        super.setUp()
        URLProtocolStub.reset()
    }

    override func tearDown() {
        URLProtocolStub.reset()
        super.tearDown()
    }

    private func makeClient() -> FoodSearchClient {
        FoodSearchClient(
            baseURL: "https://stub.test",
            session: URLProtocolStub.makeStubbedSession(),
            tokenProvider: { "token" }
        )
    }

    private func makeScan() -> ScanViewModel {
        let vm = ScanViewModel(
            uid: "u",
            foodRepository: MockFoodRepository(),
            client: makeClient(),
            imageWarmer: MockFoodImageWarmer(),
            camera: MockScannerCamera()
        )
        vm.engine.stage = .scanning
        return vm
    }

    private func makeIngredientScan() -> IngredientScanViewModel {
        let vm = IngredientScanViewModel(
            uid: "u",
            ownProducts: OwnProducts(foods: []),
            ingredientRepository: MockIngredientRepository(),
            client: makeClient(),
            imageWarmer: MockFoodImageWarmer(),
            camera: MockScannerCamera()
        )
        vm.engine.stage = .scanning
        return vm
    }

    private let foundJSON = """
    {"found":true,"source":"zakaz","slug":"zakaz:milk","name":"Milk","barcode":"04820000000017",
     "per100g":{"kcal":53,"protein":3,"fat":2.6,"carbs":4.7}}
    """

    private let withoutNutritionJSON = """
    {"found":false,"reason":"no_macros","barcode":null,"name":"Limofresh","brand":"Fresh","imageURL":null,
     "per100g":{"kcal":31,"protein":null,"fat":null,"carbs":7.6}}
    """

    func test_foundProduct_isNotReplacedByAnotherBarcodeInView() async {
        URLProtocolStub.respond(json: foundJSON)
        let vm = makeScan()
        vm.engine.handleBarcode(milk)
        await vm.engine.lookupTask?.value

        vm.engine.handleBarcode(bread)
        await vm.engine.lookupTask?.value

        guard case let .detected(food) = vm.engine.stage else { return XCTFail("stage is \(vm.engine.stage)") }
        XCTAssertEqual(food.name, "Milk")
        XCTAssertEqual(URLProtocolStub.captured().count, 1)
    }

    func test_productWithoutNutrition_isNotCalledNotFound() async {
        URLProtocolStub.respond(404, json: withoutNutritionJSON)
        let product = makeScan()
        let ingredient = makeIngredientScan()

        product.engine.handleBarcode(milk)
        await product.engine.lookupTask?.value
        ingredient.engine.handleBarcode(milk)
        await ingredient.engine.lookupTask?.value

        let expected = ProductPrefill(
            name: "Limofresh",
            brand: "Fresh",
            barcode: "04820000000017",
            per100g: ProxyMacros(kcal: 31, protein: nil, fat: nil, carbs: 7.6)
        )
        guard case let .incomplete(prefill) = product.engine.stage else { return XCTFail("\(product.engine.stage)") }
        XCTAssertEqual(prefill, expected)
        guard case let .incomplete(prefill) = ingredient.engine.stage else { return XCTFail("\(ingredient.engine.stage)") }
        XCTAssertEqual(prefill, expected)
    }

    func test_foundProductWithoutAllNutrition_opensTheFormToo() async {
        URLProtocolStub.respond(json: """
        {"found":true,"source":"off","slug":"off:1","name":"Limofresh","per100g":{"kcal":31,"protein":null,"fat":null,"carbs":7.6}}
        """)
        let vm = makeScan()

        vm.engine.handleBarcode(milk)
        await vm.engine.lookupTask?.value

        guard case let .incomplete(prefill) = vm.engine.stage else { return XCTFail("\(vm.engine.stage)") }
        XCTAssertEqual(prefill.name, "Limofresh")
        XCTAssertEqual(prefill.barcode, "04820000000017")
        XCTAssertEqual(prefill.per100g?.kcal, 31)
        XCTAssertNil(prefill.per100g?.protein)
    }

    func test_shopThatDidNotAnswer_isNotCalledNotFound() async {
        URLProtocolStub.respond(404, json: #"{"found":false,"partial":true,"barcode":"04820000000017"}"#)
        let product = makeScan()
        let ingredient = makeIngredientScan()

        product.engine.handleBarcode(milk)
        await product.engine.lookupTask?.value
        ingredient.engine.handleBarcode(milk)
        await ingredient.engine.lookupTask?.value

        guard case .error = product.engine.stage else { return XCTFail("\(product.engine.stage)") }
        guard case .error = ingredient.engine.stage else { return XCTFail("\(ingredient.engine.stage)") }
    }

    func test_tryAgain_looksUpTheSameBarcode() async {
        URLProtocolStub.respond(503, json: #"{"error":"sources_unavailable"}"#)
        let vm = makeScan()
        vm.engine.handleBarcode(milk)
        await vm.engine.lookupTask?.value
        guard case .error = vm.engine.stage else { return XCTFail("\(vm.engine.stage)") }

        URLProtocolStub.respond(json: foundJSON)
        await vm.engine.retry()
        await vm.engine.lookupTask?.value

        guard case .detected = vm.engine.stage else { return XCTFail("\(vm.engine.stage)") }
        XCTAssertEqual(URLProtocolStub.captured().last?.url?.path(), "/v1/barcode/04820000000017")
    }

    func test_codeThatCannotBeAProductCode_isNotFound_withoutARequest() async {
        URLProtocolStub.respond(json: foundJSON)
        let codes = ["", "..", "a/b", "a%2Fb", "4820000000017?a", "4820000000017#a", "a b", "a_b", "Ж1", String(repeating: "7", count: 65)]
        for code in codes {
            let product = makeScan()
            let ingredient = makeIngredientScan()

            product.engine.handleBarcode(code)
            await product.engine.lookupTask?.value
            ingredient.engine.handleBarcode(code)
            await ingredient.engine.lookupTask?.value

            guard case .notFound = product.engine.stage else { return XCTFail("\(code): \(product.engine.stage)") }
            guard case .notFound = ingredient.engine.stage else { return XCTFail("\(code): \(ingredient.engine.stage)") }
        }
        XCTAssertEqual(URLProtocolStub.captured().count, 0, "A product code has 1 to 64 letters, digits and hyphens.")
    }

    func test_missingProduct_keepsTheBarcodeForTheForm() async {
        URLProtocolStub.respond(404, json: #"{"found":false,"barcode":"04820000000017"}"#)
        let vm = makeScan()

        vm.engine.handleBarcode(milk)
        await vm.engine.lookupTask?.value

        guard case .notFound = vm.engine.stage else { return XCTFail("\(vm.engine.stage)") }
        XCTAssertEqual(vm.engine.barcode, "04820000000017")
    }
}
