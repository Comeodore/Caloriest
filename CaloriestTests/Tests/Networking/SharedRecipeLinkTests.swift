import XCTest
@testable import Caloriest

@MainActor
final class SharedRecipeLinkTests: BaseTestCase {

    private let base = "https://stub.test"
    private let emptyInvitation = #"{"recipes":[]}"#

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
            tokenProvider: { "token" },
            sync: { nil }
        )
    }

    private func openLink() async throws -> ShareImportCoordinator {
        let coordinator = ShareImportCoordinator(repository: makeRepository())
        let link = try XCTUnwrap(RecipeShareLinkBuilder.universalLink(token: "AbCdEfGhIjKlMnOpQrStUv"))
        coordinator.handleIncoming(url: link)
        await pollUntil { coordinator.state != .loading }
        return coordinator
    }

    func test_requests_useTheRoutesOfTheInvitation() async throws {
        URLProtocolStub.setHandler { request in
            let url = try XCTUnwrap(request.url)
            let isInvite = url.path() == "/v1/recipe-invite"
            let json = isInvite ? #"{"token":"t"}"# : #"{"recipes":[],"recipeIds":[]}"#
            return (URLProtocolStub.makeResponse(statusCode: 200, url: url), Data(json.utf8))
        }
        let repository = makeRepository()

        let link = try await repository.invite(to: [.makeMock()])
        _ = try await repository.invitation(token: "t")
        try await repository.accept(token: "t")

        XCTAssertEqual(link, RecipeShareLinkBuilder.universalLink(token: "t"))
        let requests = URLProtocolStub.captured()
        XCTAssertEqual(requests.map { "\($0.httpMethod ?? "") \($0.url?.path() ?? "")" }, [
            "POST /v1/recipe-invite", "GET /v1/recipe-invite/t", "POST /v1/recipe-invite/t/accept"
        ])
        XCTAssertEqual(Set(requests.map { $0.value(forHTTPHeaderField: "Authorization") }), ["Bearer token"])
    }

    func test_eachReasonAgainstALink_isNamed_andOnlyADeadLinkOffersNoRetry() async throws {
        let cases: [(status: Int, body: String, expected: SharedRecipeError, retry: Bool)] = [
            (404, #"{"code":"not_found"}"#, .notFound, false),
            (503, "{}", .request(.unreachable), true),
            (504, "{}", .request(.slow), true),
            (200, "{}", .request(.malformed), true)
        ]

        for example in cases {
            URLProtocolStub.respond(example.status, json: example.body)
            let coordinator = try await openLink()

            XCTAssertEqual(coordinator.state, .failed(example.expected))
            XCTAssertEqual(example.expected.canBeTriedAgain, example.retry, "\(example.expected)")
        }
    }

    func test_offlineLink_isCalledOffline_andCanBeRetried() async throws {
        URLProtocolStub.setHandler { _ in throw URLError(.notConnectedToInternet) }
        let coordinator = try await openLink()
        XCTAssertEqual(coordinator.state, .failed(.request(.offline)))

        URLProtocolStub.respond(json: emptyInvitation)
        coordinator.retry()
        await pollUntil { coordinator.state != .loading }

        XCTAssertEqual(coordinator.state, .pending(SharedRecipes(offers: [])))
    }

    func test_linkThatNeverAnswers_endsAsSlow() async {
        URLProtocolStub.neverAnswer()
        let client = RecipeShareClient(
            baseURL: base,
            session: URLProtocolStub.makeStubbedSession(),
            limit: .milliseconds(50)
        )

        do {
            _ = try await client.invitation(token: "t", bearer: "token")
            XCTFail("nothing answered")
        } catch {
            XCTAssertEqual(error as? ProxyError, .slow)
        }
    }
}
