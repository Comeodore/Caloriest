import XCTest
@testable import Caloriest

@MainActor
final class AccountClientTests: BaseTestCase {

    override func setUp() {
        super.setUp()
        URLProtocolStub.reset()
    }

    override func tearDown() {
        URLProtocolStub.reset()
        super.tearDown()
    }

    private func answer(_ status: Int, _ json: String) async throws -> AccountClient.Answer {
        URLProtocolStub.respond(status, json: json)
        return try await AccountClient(baseURL: "https://stub.test", session: URLProtocolStub.makeStubbedSession())
            .erase(bearer: "fresh")
    }

    func test_request_asksToDeleteTheAccount_withTheToken() async throws {
        _ = try await answer(200, #"{"deleted":true}"#)

        let request = try XCTUnwrap(URLProtocolStub.captured().first)
        XCTAssertEqual(request.httpMethod, "DELETE")
        XCTAssertEqual(request.url?.absoluteString, "https://stub.test/v1/account")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer fresh")
    }

    func test_onlyAConfirmedDeletion_countsAsErased() async throws {
        let done = try await answer(200, #"{"deleted":true}"#)
        let notDone = try await answer(200, #"{"deleted":false}"#)
        let partly = try await answer(503, #"{"error":"deletion_incomplete"}"#)

        XCTAssertEqual([done, notDone, partly], [.erased, .incomplete, .incomplete])
    }

    func test_serverWithoutThisFunction_isRecognised() async throws {
        let missing = try await answer(404, "")
        let notAllowed = try await answer(405, "")
        let broken = try await answer(500, #"{"error":"internal"}"#)

        XCTAssertEqual([missing, notAllowed, broken], [.unsupported, .unsupported, .unsupported])
    }

    func test_noAnswer_isAnError() async {
        URLProtocolStub.setHandler { _ in throw URLError(.notConnectedToInternet) }
        let client = AccountClient(baseURL: "https://stub.test", session: URLProtocolStub.makeStubbedSession())

        do {
            _ = try await client.erase(bearer: "fresh")
            XCTFail("Nobody confirmed the deletion")
        } catch {
            XCTAssertEqual(error as? ProxyError, .offline)
        }
    }
}
