@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class AccountDataEraserTests: OfflineFirestoreTestCase {

    private let collections = ["private", "weights", "diary", "foods", "dishes", "ingredients"]
    private let shares = MockSharedRecipeRepository()
    private let images = MockRecipeImageRepository()

    private func makeEraser(
        commit: @escaping @Sendable (WriteBatch) async throws -> Void = { $0.commit(completion: nil) }
    ) -> AccountDataEraser {
        AccountDataEraser(
            db: db,
            sharedRecipes: shares,
            recipeImages: images,
            fetch: { try await $0.getDocuments(source: .cache).documents },
            commit: commit
        )
    }

    private func seedAccount(entries: Int = 1) {
        let user = FirestorePaths.userDoc(db, uid)
        user.setData(["profileComplete": true])
        for name in collections {
            for index in 0..<(name == "diary" ? entries : 1) {
                user.collection(name).document("\(name)-\(index)").setData(["name": name])
            }
        }
    }

    private func remaining() async throws -> [String] {
        var left: [String] = []
        for name in collections {
            left += try await cachedDocuments(FirestorePaths.userDoc(db, uid).collection(name)).map(\.documentID)
        }
        if await cachedData(FirestorePaths.userDoc(db, uid)) != nil { left.append("user") }
        return left
    }

    func test_everyDocumentIsErased_alsoMoreThanOnePage() async throws {
        seedAccount(entries: 950)

        try await makeEraser().erase(uid: uid)

        let left = try await remaining()
        XCTAssertEqual(left, [])
        XCTAssertEqual(shares.deleteOwnedLastUid, uid)
        XCTAssertEqual(images.deleteAllOwnedLastUid, uid)
    }

    func test_sharedRecipesThatStay_areAFailure_beforeAnythingElseIsErased() async throws {
        seedAccount()
        shares.deleteOwnedHandler = { _ in throw SharedRecipeError.request(.unreachable) }

        await assertFails(makeEraser())

        let left = try await remaining()
        XCTAssertEqual(left.count, collections.count + 1)
    }

    func test_photosThatStay_areAFailure_beforeAnythingElseIsErased() async throws {
        seedAccount()
        images.deleteAllOwnedHandler = { _ in false }

        await assertFails(makeEraser())

        let left = try await remaining()
        XCTAssertEqual(left.count, collections.count + 1)
    }

    func test_refusedDeletion_keepsTheUserDocument_soThatItCanBeRepeated() async throws {
        seedAccount()

        await assertFails(makeEraser { _ in throw FirestoreErrorCode(.permissionDenied) })

        let user = await cachedData(FirestorePaths.userDoc(db, uid))
        XCTAssertNotNil(user)
    }

    func test_withoutAnAnswer_itGivesUp() async {
        seedAccount()
        let eraser = AccountDataEraser(db: db, sharedRecipes: shares, recipeImages: images, limit: .milliseconds(200))

        await assertFails(eraser)
    }

    private func assertFails(_ eraser: AccountDataEraser, file: StaticString = #filePath, line: UInt = #line) async {
        do {
            try await eraser.erase(uid: uid)
            XCTFail("Data is left", file: file, line: line)
        } catch {}
    }
}
