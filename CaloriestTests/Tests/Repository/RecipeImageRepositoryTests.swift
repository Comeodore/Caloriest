import XCTest
@testable import Caloriest

@MainActor
final class RecipeImageRepositoryTests: BaseTestCase {

    private func makeRepo(
        client: MockRecipeImageClient,
        tokenProvider: @escaping @Sendable () async throws -> String?
    ) -> RecipeImageRepository {
        RecipeImageRepository(client: client, tokenProvider: tokenProvider)
    }

    func test_upload_sendsThePhotoWithTheToken() async throws {
        let client = MockRecipeImageClient()
        let repo = makeRepo(client: client) { "the-real-bearer" }
        let payload = Data([0xFF, 0xD8, 0xFF, 0x01, 0x02])

        let uploaded = try await repo.upload(jpegData: payload)

        XCTAssertEqual(client.uploadCallCount, 1, "A successful upload calls the client exactly once.")
        XCTAssertEqual(
            client.uploadLastBearer, "the-real-bearer",
            "The token returned by tokenProvider() must be forwarded verbatim as the bearer."
        )
        XCTAssertEqual(
            client.uploadLastDataSize, payload.count,
            "The exact JPEG payload handed to upload(jpegData:) must reach the client unmodified."
        )
        XCTAssertEqual(uploaded.id, "mock-id", "The client's UploadedRecipeImage must be returned as-is on success.")
    }

    func test_delete_sendsTheIdOfThePhotoWithTheToken() async {
        let client = MockRecipeImageClient()
        let repo = makeRepo(client: client) { "cleanup-bearer" }

        await repo.delete(id: "orphan-id")

        XCTAssertEqual(client.deleteCallCount, 1, "delete(id:) is a best-effort fire — it calls the client exactly once.")
        XCTAssertEqual(client.deleteLastId, "orphan-id", "The exact id passed in must reach the client unmodified.")
        XCTAssertEqual(client.deleteLastBearer, "cleanup-bearer", "The fetched token must be forwarded as the bearer.")
    }
}
