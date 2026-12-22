import XCTest
@testable import Caloriest

@MainActor
final class SharedRecipeLinkTests: BaseTestCase {

    private let base = "https://stub.test"

    override func setUp() {
        super.setUp()
        URLProtocolStub.reset()
    }

    override func tearDown() {
        URLProtocolStub.reset()
        super.tearDown()
    }

    private func makeRepository() -> SharedRecipeRepository {
        SharedRecipeRepository(
            client: RecipeShareClient(baseURL: base, session: URLProtocolStub.makeStubbedSession()),
            tokenProvider: { "token" }
        )
    }

    private func openLink() async throws -> ShareImportCoordinator {
        let coordinator = ShareImportCoordinator(repository: makeRepository())
        let link = try XCTUnwrap(RecipeShareLinkBuilder.universalLink(token: "t"))
        coordinator.handleIncoming(url: link)
        await pollUntil { coordinator.state != .loading }
        return coordinator
    }

    private func failure(of request: () async throws -> some Any) async -> Error? {
        do {
            _ = try await request()
            return nil
        } catch {
            return error
        }
    }

    private func recipeJSON(kcal: String = "343", p: String = "13", f: String = "3.4", c: String = "71", version: Int = 1) -> String {
        """
        {"v":\(version),"d":[{"n":"Каша","ing":[{"n":"Гречка","g":100,"p":{"k":\(kcal),"p":\(p),"f":\(f),"c":\(c)}}],
         "raw":100,"t":{"k":343,"p":13,"f":3.4,"c":71},"p":{"k":343,"p":13,"f":3.4,"c":71}}]}
        """
    }

    private func isAccepted(_ json: String) async -> Bool {
        URLProtocolStub.respond(json: json)
        return await (try? makeRepository().fetch(token: "t")) != nil
    }

    func test_recipeWithImpossibleNumbers_isRefused() async {
        let absurdKcal = await isAccepted(recipeJSON(kcal: "1e300"))
        let tooManyKcal = await isAccepted(recipeJSON(kcal: "950", p: "0", f: "100", c: "0"))
        let tooMuchProtein = await isAccepted(recipeJSON(kcal: "400", p: "120", f: "0", c: "0"))
        let sumOver100 = await isAccepted(recipeJSON(kcal: "700", p: "60", f: "40", c: "60"))

        XCTAssertFalse(absurdKcal)
        XCTAssertFalse(tooManyKcal)
        XCTAssertFalse(tooMuchProtein)
        XCTAssertFalse(sumOver100)
    }

    func test_recipeWithRealNumbers_isAccepted() async {
        let oil = await isAccepted(recipeJSON(kcal: "900", p: "0", f: "100", c: "0"))
        let sugar = await isAccepted(recipeJSON(kcal: "400", p: "0", f: "0", c: "100"))
        let roundedLabel = await isAccepted(recipeJSON(kcal: "380", p: "9", f: "1.5", c: "91.5"))
        let water = await isAccepted(recipeJSON(kcal: "0", p: "0", f: "0", c: "0"))

        XCTAssertTrue(oil)
        XCTAssertTrue(sugar)
        XCTAssertTrue(roundedLabel)
        XCTAssertTrue(water)
    }

    func test_eachReasonAgainstAnImport_isNamed_andOnlyConnectionProblemsOfferRetry() async throws {
        let cases: [(status: Int, body: String, expected: SharedRecipeError, retry: Bool)] = [
            (404, #"{"error":"not_found"}"#, .notFound, false),
            (410, #"{"error":"expired"}"#, .expired, false),
            (503, "{}", .request(.unreachable), true),
            (504, "{}", .request(.slow), true),
            (200, recipeJSON(version: 2), .newerVersion, false),
            (200, recipeJSON(kcal: "-5"), .invalidPayload, false)
        ]

        for example in cases {
            URLProtocolStub.respond(example.status, json: example.body)
            let coordinator = try await openLink()

            XCTAssertEqual(coordinator.state, .failed(example.expected))
            XCTAssertEqual(coordinator.isRetryable, example.retry, "\(example.expected)")
        }
    }

    func test_offlineImport_isCalledOffline_andCanBeRetried() async throws {
        URLProtocolStub.setHandler { _ in throw URLError(.notConnectedToInternet) }
        let coordinator = try await openLink()
        XCTAssertEqual(coordinator.state, .failed(.request(.offline)))

        URLProtocolStub.respond(json: recipeJSON())
        coordinator.retry()
        await pollUntil { coordinator.state != .loading }

        guard case let .pending(dishes) = coordinator.state else { return XCTFail("state is \(coordinator.state)") }
        XCTAssertEqual(dishes.map(\.name), ["Каша"])
    }

    func test_importThatNeverAnswers_endsAsSlow() async {
        URLProtocolStub.neverAnswer()
        let client = RecipeShareClient(
            baseURL: base,
            session: URLProtocolStub.makeStubbedSession(),
            limit: .milliseconds(50)
        )

        let error = await failure { try await client.fetch(token: "t") }

        XCTAssertEqual(error as? ProxyError, .slow)
    }

    func test_eachReasonAgainstPublishing_isNamed() async {
        let cases: [(status: Int, body: String, expected: SharedRecipeError)] = [
            (400, #"{"error":"invalid_payload"}"#, .invalidPayload),
            (401, #"{"error":"unauthorized"}"#, .request(.signInAgain)),
            (413, #"{"error":"payload_too_large"}"#, .tooLarge),
            (500, "{}", .request(.unreachable))
        ]

        for example in cases {
            URLProtocolStub.respond(example.status, json: example.body)
            let error = await failure { try await makeRepository().publish(dishes: [.makeMock(name: "Soup")], uid: "u") }

            XCTAssertEqual(error as? SharedRecipeError, example.expected)
        }
    }

    func test_recipeTheOtherPhoneWouldRefuse_isNotPublished() async {
        URLProtocolStub.respond(json: #"{"token":"t"}"#)
        let ingredient = DishIngredient.makeMock(
            name: "Oil",
            grams: 100,
            per100g: CachedMacros(kcal: 9000, p: 0, f: 100, c: 0)
        )

        let error = await failure {
            try await makeRepository().publish(dishes: [.makeMock(name: "Soup", ingredients: [ingredient])], uid: "u")
        }

        XCTAssertEqual(error as? SharedRecipeError, .invalidPayload)
        XCTAssertEqual(URLProtocolStub.captured().count, 0)
    }
}
