import XCTest
@testable import Caloriest

@MainActor
final class RecipeImageClientTests: BaseTestCase {

    private static let baseURL = "https://caloriest-api.comeodore.services"

    func test_upload_postsRawJPEGBody_withBearerAndContentType() async throws {
        URLProtocolStub.reset()
        let stubSession = URLProtocolStub.makeStubbedSession()
        let anyURL = try XCTUnwrap(URL(string: "\(Self.baseURL)/v1/recipe-image"))
        let jpegBytes = Data([0xFF, 0xD8, 0xFF, 0xAA, 0xBB, 0xCC])
        URLProtocolStub.setHandler { _ in
            (URLProtocolStub.makeResponse(statusCode: 200, url: anyURL),
             Data("{\"id\":\"tok_abc123\",\"url\":\"\(Self.baseURL)/v1/recipe-image/tok_abc123\"}".utf8))
        }
        let client = RecipeImageClient(baseURL: Self.baseURL, session: stubSession)

        let result = try await client.upload(jpegData: jpegBytes, bearer: "test-bearer-xyz")

        let captured = try XCTUnwrap(URLProtocolStub.captured().first, "upload() must fire exactly one HTTP request")
        XCTAssertEqual(
            captured.url?.path, "/v1/recipe-image",
            "The photo goes as POST /v1/recipe-image with a raw JPEG body — the upload path must be exactly " +
                "'/v1/recipe-image'."
        )
        XCTAssertEqual(captured.httpMethod, "POST", "Upload is a POST, not PUT/PATCH.")
        XCTAssertEqual(
            captured.value(forHTTPHeaderField: "Authorization"), "Bearer test-bearer-xyz",
            "The exact bearer token passed to upload(jpegData:bearer:) must appear verbatim in the Authorization header."
        )
        XCTAssertEqual(
            captured.value(forHTTPHeaderField: "Content-Type"), "image/jpeg",
            "A raw JPEG body implies a raw image/jpeg Content-Type, not multipart/form-data."
        )
        XCTAssertEqual(result.id, "tok_abc123", "The decoded UploadedRecipeImage.id must match the response body.")
        XCTAssertEqual(
            result.url, "\(Self.baseURL)/v1/recipe-image/tok_abc123",
            "The decoded UploadedRecipeImage.url must match the response body."
        )
    }

    func test_delete_namesThePhotoInThePath() async throws {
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
            "DELETE {id} → {deleted: Bool} — the path must append the id with no extra slash."
        )
        XCTAssertEqual(captured.httpMethod, "DELETE", "delete(id:) must issue an HTTP DELETE.")
        XCTAssertTrue(deleted, "A {\"deleted\":true} body must decode to true.")
    }

    func test_delete_ofAnythingButAPhotoId_sendsNothing() async throws {
        URLProtocolStub.reset()
        URLProtocolStub.respond(json: #"{"deleted":true}"#)
        let client = RecipeImageClient(baseURL: Self.baseURL, session: URLProtocolStub.makeStubbedSession())

        for id in ["", "..", "a/b", "a%2Fb", "a?b"] {
            let deleted = try await client.delete(id: id, bearer: "b")
            XCTAssertFalse(deleted, id)
        }

        XCTAssertEqual(URLProtocolStub.captured().count, 0)
    }
}
