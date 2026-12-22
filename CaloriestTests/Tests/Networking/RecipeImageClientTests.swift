@preconcurrency import Alamofire
import XCTest
@testable import Caloriest

@MainActor
final class RecipeImageClientTests: BaseTestCase {

    private static let baseURL = "https://caloriest-api.comeodore.services"

    // MARK: - Shape: upload

    func test_upload_postsRawJPEGBody_toV1RecipeImage_withBearerAndContentType_expectedFromSpec() async throws {
        URLProtocolStub.reset()
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(Self.baseURL)/v1/recipe-image"))
        let jpegBytes = Data([0xFF, 0xD8, 0xFF, 0xAA, 0xBB, 0xCC])
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 201, url: anyURL),
             Data("{\"id\":\"tok_abc123\",\"url\":\"\(Self.baseURL)/v1/recipe-image/tok_abc123\"}".utf8))
        }
        let client = RecipeImageClient(baseURL: Self.baseURL, session: stubSession)

        let result = try await client.upload(jpegData: jpegBytes, bearer: "test-bearer-xyz")

        let captured = try XCTUnwrap(URLProtocolStub.captured().first, "upload() must fire exactly one HTTP request")
        XCTAssertEqual(
            captured.url?.path, "/v1/recipe-image",
            "Task spec: 'POST /v1/recipe-image raw JPEG body' — the upload path must be exactly '/v1/recipe-image'."
        )
        XCTAssertEqual(captured.httpMethod, "POST", "Task spec: upload is a POST, not PUT/PATCH.")
        XCTAssertEqual(
            captured.value(forHTTPHeaderField: "Authorization"), "Bearer test-bearer-xyz",
            "The exact bearer token passed to upload(jpegData:bearer:) must appear verbatim in the Authorization header."
        )
        XCTAssertEqual(
            captured.value(forHTTPHeaderField: "Content-Type"), "image/jpeg",
            "Task spec: 'raw JPEG body' implies a raw image/jpeg Content-Type, not multipart/form-data."
        )
        XCTAssertEqual(result.id, "tok_abc123", "The decoded UploadedRecipeImage.id must match the response body.")
        XCTAssertEqual(
            result.url, "\(Self.baseURL)/v1/recipe-image/tok_abc123",
            "The decoded UploadedRecipeImage.url must match the response body."
        )
    }

    func test_upload_status200_alsoAccepted_expectedFromSpec() async throws {
        URLProtocolStub.reset()
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(Self.baseURL)/v1/recipe-image"))
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 200, url: anyURL),
             Data("{\"id\":\"x\",\"url\":\"\(Self.baseURL)/v1/recipe-image/x\"}".utf8))
        }
        let client = RecipeImageClient(baseURL: Self.baseURL, session: stubSession)

        let result = try await client.upload(jpegData: Data([1, 2, 3]), bearer: "b")

        XCTAssertEqual(result.id, "x", "Task spec: 'status {id,url}' — 200 is an accepted success status alongside 201.")
    }

    // MARK: - Shape: delete one

    func test_copy_asksForACopyOfAnotherUsersPhoto() async throws {
        for status in [200, 201] {
            URLProtocolStub.respond(status, json: #"{"id":"mine","url":"\#(Self.baseURL)/v1/recipe-image/mine"}"#)
            let client = RecipeImageClient(baseURL: Self.baseURL, session: URLProtocolStub.makeStubbedSession())

            let copy = try await client.copy(id: "theirs", bearer: "token")

            let request = try XCTUnwrap(URLProtocolStub.captured().last)
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.url?.path, "/v1/recipe-image/theirs/copy")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer token")
            XCTAssertEqual(copy.id, "mine")
        }
    }

    func test_delete_sendsDeleteToV1RecipeImageSlashId_decodesDeletedTrue_expectedFromSpec() async throws {
        URLProtocolStub.reset()
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(Self.baseURL)/v1/recipe-image/orphan-42"))
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 200, url: anyURL), Data("{\"deleted\":true}".utf8))
        }
        let client = RecipeImageClient(baseURL: Self.baseURL, session: stubSession)

        let deleted = try await client.delete(id: "orphan-42", bearer: "b")

        let captured = try XCTUnwrap(URLProtocolStub.captured().first)
        XCTAssertEqual(
            captured.url?.path, "/v1/recipe-image/orphan-42",
            "Task spec: 'DELETE {id} → {deleted: Bool}' — the path must append the id with no extra slash."
        )
        XCTAssertEqual(captured.httpMethod, "DELETE", "delete(id:) must issue an HTTP DELETE.")
        XCTAssertTrue(deleted, "A {\"deleted\":true} body must decode to true.")
    }

    func test_delete_decodesDeletedFalse_whenNotOwnedOrMissing_expectedFromSpec() async throws {
        URLProtocolStub.reset()
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(Self.baseURL)/v1/recipe-image/not-mine"))
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 200, url: anyURL), Data("{\"deleted\":false}".utf8))
        }
        let client = RecipeImageClient(baseURL: Self.baseURL, session: stubSession)

        let deleted = try await client.delete(id: "not-mine", bearer: "b")

        XCTAssertFalse(
            deleted,
            "Task spec: DELETE {id} → {deleted: Bool} — a 200 response body of {\"deleted\":false} (id not owned, " +
                "or already gone) must decode to false, not throw. Mutant: any 2xx body is coerced to true."
        )
    }

    // MARK: - Shape: delete all

    func test_deleteAllOwned_sendsDeleteToV1RecipeImageBase_decodesCount_expectedFromSpec() async throws {
        URLProtocolStub.reset()
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(Self.baseURL)/v1/recipe-image"))
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 200, url: anyURL), Data("{\"deleted\":7}".utf8))
        }
        let client = RecipeImageClient(baseURL: Self.baseURL, session: stubSession)

        let count = try await client.deleteAllOwned(bearer: "purge-bearer")

        let captured = try XCTUnwrap(URLProtocolStub.captured().first)
        XCTAssertEqual(
            captured.url?.path, "/v1/recipe-image",
            "Task spec: 'DELETE all → {deleted: Int}' — the no-id form targets the base path, not '/v1/recipe-image/'."
        )
        XCTAssertEqual(captured.httpMethod, "DELETE")
        XCTAssertEqual(count, 7, "The decoded Int must match the response body's deleted count.")
    }

    // MARK: - Status mapping (RecipeImageClient.mapError)

    private func unacceptable(_ code: Int) -> AFError {
        .responseValidationFailed(reason: .unacceptableStatusCode(code: code))
    }

    func test_mapError_status401_returnsUnauthorized_expectedFromSpec() {
        XCTAssertEqual(
            RecipeImageClient.mapError(unacceptable(401)), .unauthorized,
            "Task spec: 'status mapping 401/403→unauthorized'. Mutant: 401 falls to the default .malformed branch."
        )
    }

    func test_mapError_status403_returnsUnauthorized_expectedFromSpec() {
        XCTAssertEqual(
            RecipeImageClient.mapError(unacceptable(403)), .unauthorized,
            "Task spec: 'status mapping 401/403→unauthorized'. Mutant: 403 mapped to .malformed while 401 works, " +
                "revealing the case list dropped 403."
        )
    }

    func test_mapError_status413_returnsTooLarge_expectedFromSpec() {
        XCTAssertEqual(
            RecipeImageClient.mapError(unacceptable(413)), .tooLarge,
            "Task spec: 'status mapping 413→tooLarge'. Mutant: 413 swapped with 415's .unsupportedType."
        )
    }

    func test_mapError_status415_returnsUnsupportedType_expectedFromSpec() {
        XCTAssertEqual(
            RecipeImageClient.mapError(unacceptable(415)), .unsupportedType,
            "Task spec: 'status mapping 415→unsupportedType'. Mutant: 415 swapped with 413's .tooLarge."
        )
    }

    func test_mapError_status429_returnsQuotaExceeded_expectedFromSpec() {
        XCTAssertEqual(
            RecipeImageClient.mapError(unacceptable(429)), .quotaExceeded,
            "Task spec: 'status mapping 429→quotaExceeded'. Mutant: 429 mapped to .malformed, losing the retry-later hint."
        )
    }

    func test_mapError_status500_lowerBoundOfServerRange_returnsServer_expectedFromSpec() {
        XCTAssertEqual(
            RecipeImageClient.mapError(unacceptable(500)), .server,
            "Task spec: 'status mapping 5xx→server', 500 is the inclusive lower bound. Mutant: range starts at 501."
        )
    }

    func test_mapError_status599_upperBoundOfServerRange_returnsServer_expectedFromSpec() {
        XCTAssertEqual(
            RecipeImageClient.mapError(unacceptable(599)), .server,
            "Task spec: 'status mapping 5xx→server', 599 is the inclusive upper bound of the 5xx range. " +
                "Mutant: range ends at 598, dropping the boundary."
        )
    }

    func test_mapError_status600_justAboveServerRange_returnsMalformed_expectedFromSpec() {
        XCTAssertEqual(
            RecipeImageClient.mapError(unacceptable(600)), .malformed,
            "600 is outside HTTP's 5xx space and outside every named bucket in the spec — must fall through to the " +
                "generic .malformed. Mutant: an off-by-one server range (500...600) wrongly swallows this."
        )
    }

    func test_mapError_status402_unmappedClientError_returnsMalformed_expectedFromSpec() {
        XCTAssertEqual(
            RecipeImageClient.mapError(unacceptable(402)), .malformed,
            "402 is not in the spec's named bucket list (401/403/413/415/429/5xx) — must fall through to " +
                ".malformed. Mutant: an overly broad 400...499 range wrongly buckets this as .unauthorized."
        )
    }

    func test_mapError_notConnectedToInternet_returnsOffline_expectedFromSpec() {
        let af = AFError.sessionTaskFailed(error: URLError(.notConnectedToInternet))
        XCTAssertEqual(
            RecipeImageClient.mapError(af), .offline,
            "Task spec 'offline' bucket must include URLError.notConnectedToInternet."
        )
    }

    func test_mapError_timedOut_returnsOffline_expectedFromSpec() {
        let af = AFError.sessionTaskFailed(error: URLError(.timedOut))
        XCTAssertEqual(RecipeImageClient.mapError(af), .offline, "Task spec 'offline' bucket must include URLError.timedOut.")
    }

    func test_mapError_networkConnectionLost_returnsOffline_expectedFromSpec() {
        let af = AFError.sessionTaskFailed(error: URLError(.networkConnectionLost))
        XCTAssertEqual(
            RecipeImageClient.mapError(af), .offline,
            "Task spec 'offline' bucket must include URLError.networkConnectionLost."
        )
    }

    func test_mapError_cannotFindHost_returnsOffline_expectedFromSpec() {
        let af = AFError.sessionTaskFailed(error: URLError(.cannotFindHost))
        XCTAssertEqual(
            RecipeImageClient.mapError(af), .offline,
            "Unlike the sibling FoodSearchClient (which has a dedicated .proxyUnavailable case), " +
                "RecipeImageNetworkError has none — cannotFindHost must still collapse into .offline, not .malformed. " +
                "Mutant: cannotFindHost omitted from the offline set, falling to .malformed."
        )
    }

    func test_mapError_cannotConnectToHost_returnsOffline_expectedFromSpec() {
        let af = AFError.sessionTaskFailed(error: URLError(.cannotConnectToHost))
        XCTAssertEqual(
            RecipeImageClient.mapError(af), .offline,
            "Mutant: cannotConnectToHost omitted from the offline set, falling to .malformed."
        )
    }

    func test_mapError_responseSerializationFailed_returnsMalformed_expectedFromSpec() {
        let af = AFError.responseSerializationFailed(reason: .inputDataNilOrZeroLength)
        XCTAssertEqual(
            RecipeImageClient.mapError(af), .malformed,
            "A non-JSON or empty body must map to .malformed, not crash or silently succeed."
        )
    }

    func test_mapError_nonAFError_returnsMalformed_expectedFromSpec() {
        let generic = NSError(domain: "unrelated", code: -1)
        XCTAssertEqual(
            RecipeImageClient.mapError(generic), .malformed,
            "An error that isn't even an AFError (e.g. a decoding error escaping some other layer) must still map " +
                "to .malformed rather than crash on a forced cast."
        )
    }
}
