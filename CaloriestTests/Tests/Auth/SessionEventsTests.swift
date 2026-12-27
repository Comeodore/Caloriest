import XCTest
@testable import Caloriest

@MainActor
final class SessionEventsTests: BaseTestCase {

    private func end(_ status: Int, _ json: String?) -> SessionEnd? {
        SessionEvents.end(status: status, body: json.map { Data($0.utf8) })
    }

    func test_401ReauthRequired_doesNotEndTheSession_inEitherShape() {
        XCTAssertNil(end(401, #"{"code":"reauth_required"}"#),
                     "401 reauth_required is not the end of the session; it asks for Apple's sheet.")
        XCTAssertNil(end(401, #"{"error":"reauth_required"}"#),
                     "The same answer in the other error shape is not the end of the session either.")
    }

    func test_otherAnswers_meanNothingForTheSession() {
        XCTAssertNil(end(200, #"{"revision":7}"#), "A success is no end of a session.")
        XCTAssertNil(end(404, #"{"found":false}"#), "An honest miss is no end of a session.")
        XCTAssertNil(end(426, #"{"code":"app_too_old","oldest":3}"#), "426 is a standstill, not a sign-out.")
        XCTAssertNil(end(503, #"{"code":"unavailable"}"#), "Only an explicit 401 ends a session, never a 5xx.")
        XCTAssertNil(end(503, nil), "A 5xx without a body is no end of a session.")
        XCTAssertNil(end(500, #"{"code":"session_ended"}"#), "The words of a 401 under another status end nothing.")
    }
}
