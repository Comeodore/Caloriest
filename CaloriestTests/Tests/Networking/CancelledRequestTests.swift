import XCTest
@testable import Caloriest

@MainActor
final class CancelledRequestTests: BaseTestCase {

    private let base = "https://stub.test"

    override func setUp() {
        super.setUp()
        URLProtocolStub.reset()
        URLProtocolStub.neverAnswer()
    }

    override func tearDown() {
        URLProtocolStub.reset()
        super.tearDown()
    }

    private func makeClient() -> FoodSearchClient {
        FoodSearchClient(baseURL: base, session: URLProtocolStub.makeStubbedSession(), tokenProvider: { "token" })
    }

    private func makeEngine() -> FoodSearchEngine {
        FoodSearchEngine(imageWarmer: MockFoodImageWarmer())
    }

    private func errorAfterCancelling(_ work: @escaping @MainActor () async throws -> Void) async -> Error? {
        let sent = URLProtocolStub.captured().count
        let task = Task { @MainActor in try await work() }
        await pollUntil { URLProtocolStub.captured().count > sent }
        task.cancel()
        guard case let .failure(error) = await task.result else { return nil }
        return error
    }

    func test_cancelledRequest_isReportedAsCancellation_byEveryClient() async {
        let session = URLProtocolStub.makeStubbedSession()
        let food = makeClient()
        let images = RecipeImageClient(baseURL: base, session: session)
        let shares = RecipeShareClient(baseURL: base, session: session)
        let requests: [(String, @MainActor () async throws -> Void)] = [
            ("search", { _ = try await food.search(query: "milk") }),
            ("product", { _ = try await food.product(slug: "zakaz:1") }),
            ("barcode", { _ = try await food.barcode("04820000000017") }),
            ("ai", { _ = try await food.aiLookup(query: "milk") }),
            ("upload", { _ = try await images.upload(jpegData: Data([1]), bearer: "token") }),
            ("publish", { _ = try await shares.publish(envelope: RecipeShareEnvelope(d: []), bearer: "token") }),
            ("import", { _ = try await shares.fetch(token: "t") })
        ]

        for (name, request) in requests {
            let error = await errorAfterCancelling(request)
            XCTAssertTrue(error is CancellationError, "\(name): \(String(describing: error))")
        }
    }

    private func waitForRequest(about query: String? = nil, path: String = "/v1/search") async {
        await pollUntil {
            URLProtocolStub.captured().contains { request in
                guard request.url?.path() == path else { return false }
                return query.map { request.url?.query()?.contains($0) == true } ?? true
            }
        }
    }

    func test_newSearch_doesNotShowTheErrorOfTheCancelledOne() async {
        let engine = makeEngine()
        let client = makeClient()
        engine.typed = "milk"
        engine.runSearch(client: client)
        let first = engine.searchTask
        await waitForRequest(about: "milk")

        engine.typed = "bread"
        engine.runSearch(client: client)
        await first?.value

        XCTAssertEqual(engine.committedQuery, "bread")
        XCTAssertTrue(engine.loading)
        XCTAssertNil(engine.searchError)
    }

    func test_clearingTheField_leavesNoErrorBehind() async {
        let engine = makeEngine()
        engine.typed = "cheese"
        engine.runSearch(client: makeClient())
        let search = engine.searchTask
        await waitForRequest(about: "cheese")

        engine.clear()
        await search?.value

        XCTAssertFalse(engine.searched)
        XCTAssertNil(engine.searchError)
    }

    func test_cancelledEstimate_showsNoError() async {
        let engine = makeEngine()
        let client = makeClient()
        engine.typed = "borsch"
        engine.runSearch(client: client)
        engine.runAILookup(client: client)
        let lookup = engine.aiTask
        await waitForRequest(about: "borsch", path: "/v1/ai")

        engine.clear()
        await lookup?.value

        XCTAssertEqual(engine.aiState, .idle)
    }

    func test_closingTheShareSheet_isNotAFailure() async {
        let repository = SharedRecipeRepository(
            client: RecipeShareClient(baseURL: base, session: URLProtocolStub.makeStubbedSession()),
            tokenProvider: { "token" }
        )
        let vm = RecipeShareViewModel(dishes: [Dish.makeMock(name: "Soup")], repository: repository)
        let publishing = Task { await vm.publish(uid: "u") }
        await waitForRequest(path: "/v1/recipe-share")

        publishing.cancel()
        await publishing.value

        XCTAssertEqual(vm.phase, .publishing)
    }
}
