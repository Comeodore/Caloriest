@preconcurrency import FirebaseAuth
import XCTest
@testable import Caloriest

@MainActor
final class ProxyFailureTests: BaseTestCase {

    private let base = "https://stub.test"

    override func setUp() {
        super.setUp()
        URLProtocolStub.reset()
    }

    override func tearDown() {
        URLProtocolStub.reset()
        super.tearDown()
    }

    private func makeClient() -> FoodSearchClient {
        FoodSearchClient(baseURL: base, session: URLProtocolStub.makeStubbedSession(), tokenProvider: { "token" })
    }

    private func searchMessage() async -> String? {
        let vm = SearchViewModel(imageWarmer: MockFoodImageWarmer())
        vm.engine.typed = "milk"
        vm.engine.runSearch(client: makeClient())
        await pollUntil { !vm.engine.loading }
        return vm.engine.searchError?.message
    }

    private func scanMessage() async -> String? {
        let vm = ScanViewModel(
            uid: "u",
            foodRepository: MockFoodRepository(),
            client: makeClient(),
            imageWarmer: MockFoodImageWarmer()
        )
        vm.engine.stage = .scanning
        vm.engine.handleBarcode("4820000000055")
        await vm.engine.lookupTask?.value
        guard case let .error(message) = vm.engine.stage else { return nil }
        return message
    }

    private func failure(of request: () async throws -> some Any) async -> ProxyError? {
        do {
            _ = try await request()
            return nil
        } catch {
            return error as? ProxyError
        }
    }

    func test_serverThatNeverAnswers_isGivenUp_asSlow() async {
        URLProtocolStub.neverAnswer()
        let short = Duration.milliseconds(50)
        let client = FoodSearchClient(
            baseURL: base,
            session: URLProtocolStub.makeStubbedSession(),
            limits: .init(search: short, product: short, barcode: short, ai: short),
            tokenProvider: { "token" }
        )

        let search = await failure { try await client.search(query: "milk") }
        let product = await failure { try await client.product(slug: "zakaz:1") }
        let barcode = await failure { try await client.barcode("04820000000017") }
        let estimate = await failure { try await client.aiLookup(query: "milk") }

        XCTAssertEqual([search, product, barcode, estimate], [.slow, .slow, .slow, .slow])
    }

    func test_tokenThatNeverArrives_isGivenUp_too() async {
        let gate = AsyncGate()
        let client = FoodSearchClient(
            baseURL: base,
            session: URLProtocolStub.makeStubbedSession(),
            limits: .init(search: .milliseconds(50)),
            tokenProvider: {
                await gate.wait()
                return nil
            }
        )

        let error = await failure { try await client.search(query: "milk") }

        XCTAssertEqual(error, .slow)
        await gate.open()
    }

    func test_photoUploadThatHangs_endsAfterItsOwnLimit() async {
        URLProtocolStub.neverAnswer()
        let client = RecipeImageClient(
            baseURL: base,
            session: URLProtocolStub.makeStubbedSession(),
            uploadLimit: .milliseconds(50)
        )

        do {
            _ = try await client.upload(jpegData: Data([1]), bearer: "token")
            XCTFail("The upload must not succeed")
        } catch {
            XCTAssertEqual(error as? RecipeImageNetworkError, .offline)
        }
    }

    func test_limits_followTheContract() {
        let limits = FoodSearchClient.Limits()

        XCTAssertEqual(limits.search, .seconds(12))
        XCTAssertEqual(limits.product, .seconds(12))
        XCTAssertEqual(limits.barcode, .seconds(25))
        XCTAssertEqual(limits.ai, .seconds(30))
    }

    func test_expiredToken_isRenewedOnce_andTheRequestRepeated() async throws {
        URLProtocolStub.setHandler { request in
            let url = try XCTUnwrap(request.url)
            let fresh = request.value(forHTTPHeaderField: "Authorization") == "Bearer fresh"
            return (
                URLProtocolStub.makeResponse(statusCode: fresh ? 200 : 401, url: url),
                Data(#"{"items":[]}"#.utf8)
            )
        }
        let session = URLProtocolStub.makeStubbedSession { "fresh" }
        let client = FoodSearchClient(baseURL: base, session: session, tokenProvider: { "old" })

        let hits = try await client.search(query: "milk").items

        XCTAssertEqual(hits, [])
        XCTAssertEqual(
            URLProtocolStub.captured().map { $0.value(forHTTPHeaderField: "Authorization") },
            ["Bearer old", "Bearer fresh"]
        )
    }

    func test_serverThatKeepsRefusing_isAskedTwice_only() async {
        URLProtocolStub.respond(401, json: #"{"error":"unauthorized"}"#)
        let session = URLProtocolStub.makeStubbedSession { "fresh" }
        let client = FoodSearchClient(baseURL: base, session: session, tokenProvider: { "old" })

        let error = await failure { try await client.barcode("04820000000017") }

        XCTAssertEqual(error, .signInAgain)
        XCTAssertEqual(URLProtocolStub.captured().count, 2)
    }

    func test_requestForAFreshSignIn_isNotRepeated() async {
        URLProtocolStub.respond(401, json: #"{"error":"reauth_required"}"#)
        let session = URLProtocolStub.makeStubbedSession { "fresh" }
        let client = FoodSearchClient(baseURL: base, session: session, tokenProvider: { "old" })

        let error = await failure { try await client.search(query: "milk") }

        XCTAssertEqual(error, .signInAgain)
        XCTAssertEqual(URLProtocolStub.captured().count, 1)
    }

    func test_tokenThatCannotBeRenewedWithoutConnection_isOffline() async {
        URLProtocolStub.respond(401, json: #"{"error":"unauthorized"}"#)
        let session = URLProtocolStub.makeStubbedSession { throw URLError(.notConnectedToInternet) }
        let client = FoodSearchClient(baseURL: base, session: session, tokenProvider: { "old" })

        let error = await failure { try await client.search(query: "milk") }

        XCTAssertEqual(error, .offline)
    }

    func test_onlyAnEndedSession_countsAsSignedOut() {
        func authError(_ code: AuthErrorCode) -> NSError {
            NSError(domain: AuthErrorDomain, code: code.rawValue)
        }

        XCTAssertTrue(IDTokenSource.endsSession(authError(.userTokenExpired)))
        XCTAssertTrue(IDTokenSource.endsSession(authError(.userDisabled)))
        XCTAssertFalse(IDTokenSource.endsSession(authError(.networkError)))
        XCTAssertFalse(IDTokenSource.endsSession(NSError(domain: NSURLErrorDomain, code: AuthErrorCode.userDisabled.rawValue)))
    }

    func test_failedEstimate_canBeAskedForAgain() async {
        URLProtocolStub.respond(504, json: #"{"error":"timeout"}"#)
        let vm = SearchViewModel(imageWarmer: MockFoodImageWarmer())
        let client = makeClient()
        vm.engine.typed = "milk"
        vm.engine.runSearch(client: client)
        await pollUntil { !vm.engine.loading }
        vm.engine.runAILookup(client: client)
        await pollUntil { vm.engine.aiState != .loading }
        XCTAssertEqual(vm.engine.aiState, .failed(.slow))

        vm.engine.runAILookup(client: client)

        XCTAssertEqual(vm.engine.aiState, .loading)
        vm.engine.clear()
    }

    func test_noConnection_isNotWaitedFor() {
        XCTAssertFalse(ProxyAPI.session.sessionConfiguration.waitsForConnectivity)
    }

    func test_noConnection_saysOffline() async {
        URLProtocolStub.setHandler { _ in throw URLError(.notConnectedToInternet) }

        let search = await searchMessage()
        let scan = await scanMessage()

        XCTAssertEqual(search, "You're offline. Your own products still work.")
        XCTAssertEqual(scan, search)
    }

    func test_serverThatTakesTooLong_isSlow_notOffline() async {
        URLProtocolStub.setHandler { _ in throw URLError(.timedOut) }
        let timedOut = await searchMessage()
        URLProtocolStub.respond(504, json: #"{"error":"timeout"}"#)
        let gatewayTimeout = await searchMessage()

        XCTAssertEqual(timedOut, "This is taking too long. Try again.")
        XCTAssertEqual(gatewayTimeout, timedOut)
    }

    func test_shopsThatDoNotAnswer_areNamedAsTheCause() async {
        URLProtocolStub.respond(503, json: #"{"error":"sources_unavailable"}"#)

        let search = await searchMessage()
        let scan = await scanMessage()

        XCTAssertEqual(search, "Food sources are unavailable right now. Try again in a few minutes.")
        XCTAssertEqual(scan, search)
    }

    func test_tooManyRequests_namesTheWaitingTime_whenTheServerGivesOne() async {
        URLProtocolStub.respond(429, json: #"{"error":"rate_limited"}"#, headers: ["Retry-After": "30"])
        let withTime = await searchMessage()
        URLProtocolStub.respond(429, json: #"{"error":"rate_limited"}"#)
        let withoutTime = await searchMessage()

        XCTAssertEqual(withTime, "Too many requests. Try again in 30 seconds.")
        XCTAssertEqual(withoutTime, "Too many requests. Try again later.")
    }

    func test_sessionTheServerRefuses_asksToSignInAgain() async {
        URLProtocolStub.respond(401, json: #"{"error":"unauthorized","detail":"x"}"#)

        let message = await searchMessage()

        XCTAssertEqual(message, "Your session has ended. Sign out in Profile, then sign in again.")
    }
}
