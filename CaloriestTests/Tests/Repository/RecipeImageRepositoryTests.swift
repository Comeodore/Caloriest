import XCTest
@testable import Caloriest

@MainActor
final class RecipeImageRepositoryTests: BaseTestCase {

    private func makeRepo(
        client: MockRecipeImageClient,
        tokenProvider: @escaping @Sendable () async throws -> String? = { "stub-bearer" }
    ) -> RecipeImageRepository {
        RecipeImageRepository(client: client, tokenProvider: tokenProvider)
    }

    func test_upload_tokenProviderReturnsNil_throwsUnauthenticated_expectedFromSpec() async {
        let client = MockRecipeImageClient()
        let repo = makeRepo(client: client) { nil }

        do {
            _ = try await repo.upload(jpegData: Data([1, 2, 3]))
            XCTFail("Repository spec: a nil ID token means no signed-in user — upload must throw, never proceed.")
        } catch {
            XCTAssertEqual(
                error as? RecipeImageError,
                .unauthenticated,
                "RecipeImageRepository.idToken(): a nil token from tokenProvider() must surface " +
                    ".unauthenticated. Mutant: nil token silently treated as an empty bearer string and forwarded " +
                    "to the client, leaking an 'Authorization: Bearer ' header."
            )
        }
        XCTAssertEqual(
            client.uploadCallCount, 0,
            "A missing token must short-circuit before the client is ever called."
        )
    }

    func test_upload_tokenProviderThrows_throwsOffline_expectedFromSpec() async {
        let client = MockRecipeImageClient()
        let repo = makeRepo(client: client) { throw URLError(.notConnectedToInternet) }

        do {
            _ = try await repo.upload(jpegData: Data([1, 2, 3]))
            XCTFail("A throwing tokenProvider must propagate as a repository-level error.")
        } catch {
            XCTAssertEqual(
                error as? RecipeImageError,
                .offline,
                "RecipeImageRepository.idToken(): any tokenProvider failure (Firebase Auth token refresh, keychain, " +
                    "etc.) maps to .offline, mirroring the FoodSearchClient bearer-token contract. " +
                    "Mutant: the thrown error is force-cast or rethrown raw, crashing or leaking an FirebaseAuth type."
            )
        }
        XCTAssertEqual(client.uploadCallCount, 0, "A failed token fetch must never reach the network client.")
    }

    func test_upload_success_passesBearerAndDataThroughToClient_expectedFromSpec() async throws {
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

    func test_upload_clientUnauthorized_mapsToUnauthenticated_expectedFromSpec() async {
        let client = MockRecipeImageClient()
        client.uploadHandler = { _, _ in throw RecipeImageNetworkError.unauthorized }
        let repo = makeRepo(client: client)

        do {
            _ = try await repo.upload(jpegData: Data([1]))
            XCTFail("A network 401/403 must surface as a repository error.")
        } catch {
            XCTAssertEqual(
                error as? RecipeImageError, .unauthenticated,
                "RecipeImageRepository.map: .unauthorized (network, 401/403) → .unauthenticated (repo). " +
                    "Mutant: mapped to .malformed, hiding an expired-token condition the caller could retry after re-auth."
            )
        }
    }

    func test_upload_clientTooLarge_mapsToTooLarge_expectedFromSpec() async {
        let client = MockRecipeImageClient()
        client.uploadHandler = { _, _ in throw RecipeImageNetworkError.tooLarge }
        let repo = makeRepo(client: client)

        do {
            _ = try await repo.upload(jpegData: Data([1]))
            XCTFail("A network 413 must surface as a repository error.")
        } catch {
            XCTAssertEqual(
                error as? RecipeImageError, .tooLarge,
                "RecipeImageRepository.map: .tooLarge (413) → .tooLarge. " +
                    "Mutant: swapped with .unsupportedType, showing the wrong caption to the user."
            )
        }
    }

    func test_upload_clientUnsupportedType_mapsToUnsupportedType_expectedFromSpec() async {
        let client = MockRecipeImageClient()
        client.uploadHandler = { _, _ in throw RecipeImageNetworkError.unsupportedType }
        let repo = makeRepo(client: client)

        do {
            _ = try await repo.upload(jpegData: Data([1]))
            XCTFail("A network 415 must surface as a repository error.")
        } catch {
            XCTAssertEqual(
                error as? RecipeImageError, .unsupportedType,
                "RecipeImageRepository.map: .unsupportedType (415) → .unsupportedType. " +
                    "Mutant: swapped with .tooLarge."
            )
        }
    }

    func test_upload_clientQuotaExceeded_mapsToQuotaExceeded_expectedFromSpec() async {
        let client = MockRecipeImageClient()
        client.uploadHandler = { _, _ in throw RecipeImageNetworkError.quotaExceeded }
        let repo = makeRepo(client: client)

        do {
            _ = try await repo.upload(jpegData: Data([1]))
            XCTFail("A network 429 must surface as a repository error.")
        } catch {
            XCTAssertEqual(
                error as? RecipeImageError, .quotaExceeded,
                "RecipeImageRepository.map: .quotaExceeded (429) → .quotaExceeded. " +
                    "Mutant: mapped to .malformed, losing the 'try again later' distinction."
            )
        }
    }

    func test_upload_clientServer_mapsToMalformed_expectedFromSpec() async {
        let client = MockRecipeImageClient()
        client.uploadHandler = { _, _ in throw RecipeImageNetworkError.server }
        let repo = makeRepo(client: client)

        do {
            _ = try await repo.upload(jpegData: Data([1]))
            XCTFail("A network 5xx must surface as a repository error.")
        } catch {
            XCTAssertEqual(
                error as? RecipeImageError, .malformed,
                "RecipeImageRepository.map: RecipeImageError has no dedicated 'server' case — .server (5xx) and " +
                    ".malformed both collapse to the repo-level .malformed. " +
                    "Mutant: .server accidentally mapped to .offline, offering a misleading retry-when-back-online path."
            )
        }
    }

    func test_upload_clientOffline_mapsToOffline_expectedFromSpec() async {
        let client = MockRecipeImageClient()
        client.uploadHandler = { _, _ in throw RecipeImageNetworkError.offline }
        let repo = makeRepo(client: client)

        do {
            _ = try await repo.upload(jpegData: Data([1]))
            XCTFail("A network offline condition must surface as a repository error.")
        } catch {
            XCTAssertEqual(
                error as? RecipeImageError, .offline,
                "RecipeImageRepository.map: .offline → .offline, the only identity mapping. " +
                    "Mutant: dropped into the default branch and mapped to .malformed."
            )
        }
    }

    func test_delete_tokenProviderFails_neverCallsClient_swallowsError_expectedFromSpec() async {
        let client = MockRecipeImageClient()
        let repo = makeRepo(client: client) { throw URLError(.notConnectedToInternet) }

        await repo.delete(id: "some-id")

        XCTAssertEqual(
            client.deleteCallCount, 0,
            "RecipeImageRepository.delete(id:) never reaches the network client without a token."
        )
    }

    func test_delete_success_forwardsIdAndBearer_expectedFromSpec() async {
        let client = MockRecipeImageClient()
        let repo = makeRepo(client: client) { "cleanup-bearer" }

        await repo.delete(id: "orphan-id")

        XCTAssertEqual(client.deleteCallCount, 1, "delete(id:) is a best-effort fire — it calls the client exactly once.")
        XCTAssertEqual(client.deleteLastId, "orphan-id", "The exact id passed in must reach the client unmodified.")
        XCTAssertEqual(client.deleteLastBearer, "cleanup-bearer", "The fetched token must be forwarded as the bearer.")
    }

    func test_delete_clientThrows_doesNotPropagate_expectedFromSpec() async {
        let client = MockRecipeImageClient()
        client.deleteHandler = { _, _ in throw RecipeImageNetworkError.server }
        let repo = makeRepo(client: client)

        await repo.delete(id: "any-id")

        XCTAssertEqual(
            client.deleteCallCount, 1,
            "delete(id:) is 'best-effort (.error log)' per CLAUDE.md portion-metadata convention mirrored here — " +
                "a client-side throw must be logged and swallowed, never crash the caller or propagate."
        )
    }

    func test_deleteAllOwned_success_returnsTrue_expectedFromSpec() async {
        let client = MockRecipeImageClient()
        client.deleteAllOwnedHandler = { _ in 7 }
        let repo = makeRepo(client: client) { "purge-bearer" }

        let result = await repo.deleteAllOwned(uid: "uid-purge")

        XCTAssertTrue(result, "A successful deleteAllOwned network call must report true regardless of the deleted count.")
        XCTAssertEqual(client.deleteAllOwnedLastBearer, "purge-bearer", "The purge must be authenticated with the fetched token.")
    }

    func test_deleteAllOwned_clientThrows_returnsFalse_expectedFromSpec() async {
        let client = MockRecipeImageClient()
        client.deleteAllOwnedHandler = { _ in throw RecipeImageNetworkError.server }
        let repo = makeRepo(client: client)

        let result = await repo.deleteAllOwned(uid: "uid-purge")

        XCTAssertFalse(
            result, "ProfileRepository.purgeUserData reads this Bool to decide whether recipe images survived the " +
                "purge and logs a non-fatal error — a client throw must report false, not crash the GDPR purge."
        )
    }

    func test_deleteAllOwned_tokenProviderFails_returnsFalse_expectedFromSpec() async {
        let client = MockRecipeImageClient()
        let repo = makeRepo(client: client) { throw URLError(.notConnectedToInternet) }

        let result = await repo.deleteAllOwned(uid: "uid-purge")

        XCTAssertFalse(result, "A token failure during purge must report false, never throw out of a Bool-returning API.")
        XCTAssertEqual(client.deleteAllOwnedCallCount, 0, "Without a token the client must never be called.")
    }
}
