import XCTest
@testable import Caloriest

@MainActor
final class OnlineSearchFlowTests: BaseTestCase {

    private let milkJSON = """
    {"items":[{"slug":"silpo:milk","name":"Milk","brand":"Fresh","barcode":"4820000000017","kcal100":53,"source":"silpo"}],
     "partial":true}
    """

    private let estimateJSON = """
    {"found":true,"source":"gemini","slug":"ai:borsch","name":"Borsch","defaultServingG":300,
     "per100g":{"kcal":58,"protein":3,"fat":2,"carbs":6}}
    """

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

    private func makeEngine(seed: String = "") -> FoodSearchEngine {
        FoodSearchEngine(seed: seed, imageWarmer: MockFoodImageWarmer())
    }

    private func hit() -> FoodSearchHit {
        MockFoodSearchClient.makeHit(slug: "silpo:milk", name: "Milk", kcal100: 53)
    }

    private func pick() async -> RemotePick<SelectedFood> {
        await SearchViewModel(imageWarmer: MockFoodImageWarmer()).selectRemote(hit: hit(), client: makeClient())
    }

    func test_openedWithATypedName_isLoadingFromTheStart_andSearchesOnce() async {
        URLProtocolStub.respond(json: milkJSON)
        let engine = makeEngine(seed: " milk ")

        XCTAssertTrue(engine.searched)
        XCTAssertTrue(engine.loading)
        XCTAssertEqual(engine.typed, "milk")

        engine.runSeededSearch(client: makeClient())
        engine.runSeededSearch(client: makeClient())
        await engine.searchTask?.value

        XCTAssertEqual(engine.results.map(\.name), ["Milk"])
        XCTAssertEqual(URLProtocolStub.captured().count, 1)
    }

    func test_openedWithoutAName_waitsForTheUser() {
        let engine = makeEngine()

        engine.runSeededSearch(client: makeClient())

        XCTAssertFalse(engine.searched)
        XCTAssertNil(engine.searchTask)
    }

    func test_shopThatDidNotAnswer_isReportedNextToTheResults() async {
        URLProtocolStub.respond(json: milkJSON)
        let engine = makeEngine(seed: "milk")

        engine.runSeededSearch(client: makeClient())
        await engine.searchTask?.value

        XCTAssertTrue(engine.partial)
        XCTAssertEqual(engine.results.count, 1)
    }

    func test_nothingFoundWithASilentShop_isNotAnError() async {
        URLProtocolStub.respond(404, json: #"{"items":[],"partial":true}"#)
        let engine = makeEngine(seed: "milk")

        engine.runSeededSearch(client: makeClient())
        await engine.searchTask?.value

        XCTAssertNil(engine.searchError)
        XCTAssertTrue(engine.partial)
        XCTAssertTrue(engine.results.isEmpty)
    }

    func test_tryAgain_repeatsTheSearch_andKeepsTheEstimate() async {
        URLProtocolStub.respond(503, json: #"{"error":"sources_unavailable"}"#)
        let engine = makeEngine(seed: "borsch")
        engine.runSeededSearch(client: makeClient())
        await engine.searchTask?.value
        XCTAssertEqual(engine.searchError, .sourcesUnavailable)
        URLProtocolStub.respond(json: estimateJSON)
        engine.runAILookup(client: makeClient())
        await engine.aiTask?.value
        guard case .loaded = engine.aiState else { return XCTFail("\(engine.aiState)") }

        URLProtocolStub.respond(json: milkJSON)
        engine.typed = "something else"
        engine.retrySearch(client: makeClient())
        await engine.searchTask?.value

        XCTAssertNil(engine.searchError)
        XCTAssertEqual(engine.results.count, 1)
        XCTAssertEqual(URLProtocolStub.captured().last?.url?.query(), "page=0&q=borsch")
        guard case .loaded = engine.aiState else { return XCTFail("\(engine.aiState)") }
    }

    func test_cancelledEstimate_canBeAskedForAgain_andShowsNoError() async {
        URLProtocolStub.neverAnswer()
        let engine = makeEngine(seed: "borsch")
        engine.runAILookup(client: makeClient())
        let lookup = engine.aiTask
        XCTAssertEqual(engine.aiState, .loading)

        engine.cancelAILookup()
        await lookup?.value

        XCTAssertEqual(engine.aiState, .gated)
    }

    func test_pickedProductWithoutNutrition_opensTheFormWithWhatIsKnown() async {
        URLProtocolStub.respond(404, json: """
        {"found":false,"reason":"no_macros","name":null,"brand":"Fresh","barcode":"04820000000017","imageURL":null,"per100g":null}
        """)

        guard case let .incomplete(prefill) = await pick() else { return XCTFail("the name is known") }

        XCTAssertEqual(prefill.name, "Milk")
        XCTAssertEqual(prefill.brand, "Fresh")
        XCTAssertEqual(prefill.barcode, "04820000000017")
        XCTAssertEqual(prefill.per100g?.kcal, 53)
        XCTAssertNil(prefill.per100g?.protein)
    }

    func test_pickWhenAShopDidNotAnswer_offersToTryAgain() async {
        URLProtocolStub.respond(404, json: #"{"found":false,"partial":true}"#)

        guard case let .failed(message) = await pick() else { return XCTFail("a shop did not answer") }

        XCTAssertEqual(message, "One shop didn't answer, so the product may still be there. Try again.")
    }

    func test_pickWithoutConnection_saysSo() async {
        URLProtocolStub.setHandler { _ in throw URLError(.notConnectedToInternet) }

        guard case let .failed(message) = await pick() else { return XCTFail("offline") }

        XCTAssertEqual(message, "You're offline. Your own products still work.")
    }

    func test_ownProduct_isRecognisedByBarcode_thenBySlug() {
        let own = OwnProducts(foods: [
            Food.makeMock(name: "Milk", barcode: "04820000000017", slug: "zakaz:other"),
            Food.makeMock(name: "Bread", barcode: nil, slug: "silpo:bread")
        ])

        XCTAssertEqual(own.match(barcode: "4820000000017", slug: "silpo:milk")?.name, "Milk")
        XCTAssertEqual(own.match(barcode: "4820000000048", slug: "silpo:bread")?.name, "Bread")
        XCTAssertNil(own.match(barcode: nil, slug: "silpo:cheese"))
    }
}
