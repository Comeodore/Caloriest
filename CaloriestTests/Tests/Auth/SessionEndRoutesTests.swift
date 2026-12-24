@preconcurrency import Alamofire
import os
import XCTest
@testable import Caloriest

@MainActor
final class SessionEndRoutesTests: BaseTestCase {

    private let base = "https://stub.test"
    private let heard = OSAllocatedUnfairLock<[SessionEnd]>(initialState: [])
    private let tokenOnThePhone = OSAllocatedUnfairLock<String?>(initialState: nil)
    private let sessionBefore = "token-of-the-session"
    private let sessionNow = "token-of-the-session-after-it"

    override func setUp() {
        super.setUp()
        URLProtocolStub.reset()
    }

    override func tearDown() {
        URLProtocolStub.reset()
        super.tearDown()
    }

    private var ends: [SessionEnd] {
        heard.withLock { $0 }
    }

    private func makeSession(of currentToken: (@Sendable () -> String?)? = nil) -> Session {
        let heard = heard
        return ProxyAPI.makeSession(protocolClasses: [URLProtocolStub.self], sessionToken: currentToken) { end in
            heard.withLock { $0.append(end) }
        }
    }

    private func makeSessionOfThePhone() -> Session {
        let tokenOnThePhone = tokenOnThePhone
        return makeSession { tokenOnThePhone.withLock { $0 } }
    }

    private func signIn(with token: String?) {
        tokenOnThePhone.withLock { $0 = token }
    }

    private func foodClient(sentWith token: String, over session: Session) -> FoodSearchClient {
        FoodSearchClient(baseURL: base, session: session, tokenProvider: { token })
    }

    private func holdTheAnswer(_ status: Int, json: String) -> DispatchSemaphore {
        let release = DispatchSemaphore(value: 0)
        URLProtocolStub.setHandler { request in
            guard let url = request.url else { throw URLError(.badURL) }
            _ = release.wait(timeout: .now() + 5)
            return (URLProtocolStub.makeResponse(statusCode: status, url: url), Data(json.utf8))
        }
        return release
    }

    private func requestOnItsWay(with token: String) async {
        await pollUntil(timeout: 2) { URLProtocolStub.captured().count == 1 }
        XCTAssertEqual(URLProtocolStub.captured().first?.value(forHTTPHeaderField: "Authorization"), "Bearer \(token)",
                       "The fixture of this test: the request left with the token that was the current one then.")
    }

    private func settle() async {
        try? await Task.sleep(for: .milliseconds(250))
    }

    func test_foodRoute_401SessionEnded_reportsTheEndOfTheSession() async {
        URLProtocolStub.respond(401, json: #"{"code":"session_ended"}"#)
        let food = FoodSearchClient(baseURL: base, session: makeSession(), tokenProvider: { "token" })

        _ = try? await food.search(query: "milk")

        await pollUntil(timeout: 2) { !self.ends.isEmpty }
        XCTAssertEqual(ends, [.endedByServer], "Plan, Taken: one place reads 401 session_ended for the food routes too.")
    }

    func test_foodRoute_401_isNeverRetriedWithAFreshToken() async {
        URLProtocolStub.respond(401, json: #"{"error":"unauthorized"}"#)
        let food = FoodSearchClient(baseURL: base, session: makeSession(), tokenProvider: { "token" })

        _ = try? await food.search(query: "milk")
        await settle()

        XCTAssertEqual(URLProtocolStub.captured().count, 1, "Plan, Taken: 'A 401 is never retried with a fresh token.'")
        XCTAssertEqual(ends, [.endedByServer], "The session's end is reported once.")
    }

    func test_photoRoute_410AccountDeleted_reportsTheAccountIsGone() async {
        URLProtocolStub.respond(410, json: #"{"code":"account_deleted"}"#)
        let images = RecipeImageClient(baseURL: base, session: makeSession())

        _ = try? await images.upload(jpegData: Data([1]), bearer: "token")

        await pollUntil(timeout: 2) { !self.ends.isEmpty }
        XCTAssertEqual(ends, [.accountGone], "Plan, Taken: one place reads 410 account_deleted for the photo routes too.")
    }

    func test_foodRoute_401ReauthRequired_reportsNothing() async {
        URLProtocolStub.respond(401, json: #"{"code":"reauth_required"}"#)
        let food = FoodSearchClient(baseURL: base, session: makeSession(), tokenProvider: { "token" })

        _ = try? await food.search(query: "milk")
        await settle()

        XCTAssertTrue(ends.isEmpty, "Design 6: 401 reauth_required is not the end of the session.")
    }

    func test_foodRoute_honestMissAndServerFailure_reportNothing() async {
        let food = FoodSearchClient(baseURL: base, session: makeSession(), tokenProvider: { "token" })

        URLProtocolStub.respond(404, json: #"{"found":false}"#)
        _ = try? await food.barcode("04006381333931")
        URLProtocolStub.respond(503, json: #"{"error":"unavailable"}"#)
        _ = try? await food.search(query: "milk")
        URLProtocolStub.respond(426, json: #"{"code":"upgrade_required"}"#)
        _ = try? await food.search(query: "milk")
        await settle()

        XCTAssertTrue(ends.isEmpty, "Design 6: only an explicit 401 ends a session, never a miss, a 5xx or a 426.")
    }

    func test_foodRoute_401ToARequestOfTheCurrentSession_reportsTheEndOfTheSession() async {
        signIn(with: sessionNow)
        URLProtocolStub.respond(401, json: #"{"code":"session_ended"}"#)

        _ = try? await foodClient(sentWith: sessionNow, over: makeSessionOfThePhone()).search(query: "milk")

        await pollUntil(timeout: 2) { !self.ends.isEmpty }
        XCTAssertEqual(ends, [.endedByServer], "An answer to a request with the current token reports as before.")
    }

    func test_photoRoute_410ToARequestOfTheCurrentSession_reportsTheAccountIsGone() async {
        signIn(with: sessionNow)
        URLProtocolStub.respond(410, json: #"{"code":"account_deleted"}"#)

        _ = try? await RecipeImageClient(baseURL: base, session: makeSessionOfThePhone())
            .upload(jpegData: Data([1]), bearer: sessionNow)

        await pollUntil(timeout: 2) { !self.ends.isEmpty }
        XCTAssertEqual(ends, [.accountGone], "An answer to a request with the current token reports as before.")
    }

    func test_foodRoute_410ToARequestOfTheSessionBefore_reportsNothing_andThe401OfTheCurrentOneIsStillBelieved() async {
        signIn(with: sessionNow)
        let session = makeSessionOfThePhone()

        URLProtocolStub.respond(410, json: #"{"code":"account_deleted"}"#)
        _ = try? await foodClient(sentWith: sessionBefore, over: session).search(query: "milk")
        URLProtocolStub.respond(401, json: #"{"code":"session_ended"}"#)
        _ = try? await foodClient(sentWith: sessionNow, over: session).search(query: "milk")

        await pollUntil(timeout: 2) { !self.ends.isEmpty }
        await settle()
        XCTAssertEqual(ends, [.endedByServer],
                       "A session end is believed only from a request of the current session: the 410 to the token " +
                           "of the session before reports nothing, the 401 to the current token reports once.")
    }

    func test_foodRoute_401ToARequestOfTheSessionBefore_reportsNothing_andThe410OfTheCurrentOneIsStillBelieved() async {
        signIn(with: sessionNow)
        let session = makeSessionOfThePhone()

        URLProtocolStub.respond(401, json: #"{"code":"session_ended"}"#)
        _ = try? await foodClient(sentWith: sessionBefore, over: session).search(query: "milk")
        URLProtocolStub.respond(410, json: #"{"code":"account_deleted"}"#)
        _ = try? await foodClient(sentWith: sessionNow, over: session).search(query: "milk")

        await pollUntil(timeout: 2) { !self.ends.isEmpty }
        await settle()
        XCTAssertEqual(ends, [.accountGone],
                       "A session end is believed only from a request of the current session: the 401 to the token " +
                           "of the session before reports nothing, the 410 to the current token reports once.")
    }

    func test_photoRoute_401And410ToARequestOfTheSessionBefore_reportNothing() async {
        signIn(with: sessionNow)
        let images = RecipeImageClient(baseURL: base, session: makeSessionOfThePhone())

        URLProtocolStub.respond(401, json: #"{"code":"session_ended"}"#)
        _ = try? await images.upload(jpegData: Data([1]), bearer: sessionBefore)
        URLProtocolStub.respond(410, json: #"{"code":"account_deleted"}"#)
        _ = try? await images.delete(id: "photo-1", bearer: sessionBefore)
        await settle()

        XCTAssertEqual(URLProtocolStub.captured().count, 2, "The fixture of this test: both requests were answered.")
        XCTAssertTrue(ends.isEmpty, "The photo routes too: an answer to the token of the session before reports nothing.")
    }

    func test_foodAndPhotoRoutes_401And410WithoutACurrentSession_reportNothing() async {
        signIn(with: nil)
        let session = makeSessionOfThePhone()

        URLProtocolStub.respond(401, json: #"{"code":"session_ended"}"#)
        _ = try? await foodClient(sentWith: sessionBefore, over: session).search(query: "milk")
        URLProtocolStub.respond(410, json: #"{"code":"account_deleted"}"#)
        _ = try? await foodClient(sentWith: sessionBefore, over: session).search(query: "milk")
        _ = try? await RecipeImageClient(baseURL: base, session: session).upload(jpegData: Data([1]), bearer: sessionBefore)
        await settle()

        XCTAssertEqual(URLProtocolStub.captured().count, 3, "The fixture of this test: the three requests were answered.")
        XCTAssertTrue(ends.isEmpty, "When there is no current token nobody is signed in, so no answer can end a session.")
    }

    func test_foodRoute_slowRequest_answered401AfterANewSignIn_reportsNothing() async {
        signIn(with: sessionBefore)
        let release = holdTheAnswer(401, json: #"{"code":"session_ended"}"#)
        let food = foodClient(sentWith: sessionBefore, over: makeSessionOfThePhone())
        let search = Task { _ = try? await food.search(query: "milk") }
        await requestOnItsWay(with: sessionBefore)

        signIn(with: sessionNow)
        release.signal()
        await search.value
        await settle()

        XCTAssertTrue(ends.isEmpty,
                      "A slow request of the session before is answered 401 after the next sign-in: it must not " +
                          "sign the new session out.")
    }

    func test_photoRoute_slowRequest_answered410AfterANewSignIn_reportsNothing() async {
        signIn(with: sessionBefore)
        let release = holdTheAnswer(410, json: #"{"code":"account_deleted"}"#)
        let images = RecipeImageClient(baseURL: base, session: makeSessionOfThePhone())
        let before = sessionBefore
        let upload = Task { _ = try? await images.upload(jpegData: Data([1]), bearer: before) }
        await requestOnItsWay(with: sessionBefore)

        signIn(with: sessionNow)
        release.signal()
        await upload.value
        await settle()

        XCTAssertTrue(ends.isEmpty,
                      "A slow request of the session before is answered 410 after the next sign-in: it must not " +
                          "erase the copy of the new session.")
    }

    func test_foodRoute_slowRequest_answered401AfterTheSignOut_reportsNothing() async {
        signIn(with: sessionBefore)
        let release = holdTheAnswer(401, json: #"{"code":"session_ended"}"#)
        let food = foodClient(sentWith: sessionBefore, over: makeSessionOfThePhone())
        let search = Task { _ = try? await food.search(query: "milk") }
        await requestOnItsWay(with: sessionBefore)

        signIn(with: nil)
        release.signal()
        await search.value
        await settle()

        XCTAssertTrue(ends.isEmpty, "The answer arrives when there is no current token: it reports nothing.")
    }

    func test_foodRoute_slowRequest_answered401WhileItsSessionIsStillTheCurrentOne_reportsTheEnd() async {
        signIn(with: sessionNow)
        let release = holdTheAnswer(401, json: #"{"code":"session_ended"}"#)
        let food = foodClient(sentWith: sessionNow, over: makeSessionOfThePhone())
        let search = Task { _ = try? await food.search(query: "milk") }
        await requestOnItsWay(with: sessionNow)

        release.signal()
        await search.value

        await pollUntil(timeout: 2) { !self.ends.isEmpty }
        XCTAssertEqual(ends, [.endedByServer], "Slow or not, an answer to a request with the current token reports as before.")
    }
}
