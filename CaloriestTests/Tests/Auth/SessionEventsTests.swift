import XCTest
@testable import Caloriest

@MainActor
final class SessionEventsTests: BaseTestCase {

    private func end(_ status: Int, _ json: String?) -> SessionEnd? {
        SessionEvents.end(status: status, body: json.map { Data($0.utf8) })
    }

    func test_401SessionEnded_endsTheSession() {
        XCTAssertEqual(end(401, #"{"code":"session_ended"}"#), .endedByServer,
                       "AC-15: after a sign-in on a second phone the first one hears 401 session_ended and shows Welcome.")
    }

    func test_401InvalidToken_endsTheSession() {
        XCTAssertEqual(end(401, #"{"code":"invalid_token"}"#), .endedByServer,
                       "A token the server does not know is a session that ended.")
    }

    func test_401MissingToken_endsTheSession() {
        XCTAssertEqual(end(401, #"{"code":"missing_token"}"#), .endedByServer,
                       "A request the server saw without a token is a session that ended.")
    }

    func test_401Unauthorized_inTheFoodRoutesShape_endsTheSession() {
        XCTAssertEqual(end(401, #"{"error":"unauthorized"}"#), .endedByServer,
                       "Plan, Taken: one place reads 401 in both error shapes ({\"code\"} and {\"error\"}).")
    }

    func test_401ReauthRequired_doesNotEndTheSession_inEitherShape() {
        XCTAssertNil(end(401, #"{"code":"reauth_required"}"#),
                     "Design 6: 401 reauth_required is not the end of the session; it asks for Apple's sheet (AC-20).")
        XCTAssertNil(end(401, #"{"error":"reauth_required"}"#),
                     "The same answer in the other error shape is not the end of the session either.")
    }

    func test_410AccountDeleted_meansTheAccountIsGone() {
        XCTAssertEqual(end(410, #"{"code":"account_deleted"}"#), .accountGone,
                       "AC-16: after an account was replaced or deleted (410) the phone erases its copy.")
    }

    func test_otherAnswers_meanNothingForTheSession() {
        XCTAssertNil(end(200, #"{"revision":7}"#), "A success is no end of a session.")
        XCTAssertNil(end(404, #"{"found":false}"#), "An honest miss is no end of a session.")
        XCTAssertNil(end(426, #"{"code":"upgrade_required","oldest":3}"#), "426 is a standstill (AC-17), not a sign-out.")
        XCTAssertNil(end(503, #"{"code":"unavailable"}"#), "Design 6: only an explicit 401 ends a session, never a 5xx.")
        XCTAssertNil(end(503, nil), "A 5xx without a body is no end of a session.")
        XCTAssertNil(end(500, #"{"code":"session_ended"}"#), "The words of a 401 under another status end nothing.")
    }

    func test_noticeOfASessionTheServerEnded() {
        XCTAssertEqual(SessionEnd.endedByServer.notice,
                       "You were signed out. Your diary on this phone is kept: sign in again to continue.",
                       "AC-15, word for word.")
    }

    func test_noticeOfAnAccountThatIsGone() {
        XCTAssertEqual(SessionEnd.accountGone.notice, "Your account was replaced or deleted, sign in again.", "AC-16, word for word.")
    }
}
