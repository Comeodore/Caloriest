import Foundation
@testable import Caloriest

final nonisolated class MockRecipeImageClient: RecipeImageClientProtocol {

    var uploadHandler: ((Data, String) async throws -> UploadedRecipeImage)?
    private(set) var uploadCallCount = 0
    private(set) var uploadLastBearer: String?
    private(set) var uploadLastDataSize: Int?

    var deleteHandler: ((String, String) async throws -> Bool)?
    private(set) var deleteCallCount = 0
    private(set) var deleteLastId: String?
    private(set) var deleteLastBearer: String?

    var deleteAllOwnedHandler: ((String) async throws -> Int)?
    private(set) var deleteAllOwnedCallCount = 0
    private(set) var deleteAllOwnedLastBearer: String?

    func upload(jpegData: Data, bearer: String) async throws -> UploadedRecipeImage {
        uploadCallCount += 1
        uploadLastBearer = bearer
        uploadLastDataSize = jpegData.count
        if let uploadHandler {
            return try await uploadHandler(jpegData, bearer)
        }
        return UploadedRecipeImage(id: "mock-id", url: "https://caloriest-api.comeodore.services/v1/recipe-image/mock-id")
    }

    func copy(id: String, bearer: String) async throws -> UploadedRecipeImage {
        UploadedRecipeImage(id: "copy", url: "https://caloriest-api.comeodore.services/v1/recipe-image/copy")
    }

    func delete(id: String, bearer: String) async throws -> Bool {
        deleteCallCount += 1
        deleteLastId = id
        deleteLastBearer = bearer
        if let deleteHandler {
            return try await deleteHandler(id, bearer)
        }
        return true
    }

    func deleteAllOwned(bearer: String) async throws -> Int {
        deleteAllOwnedCallCount += 1
        deleteAllOwnedLastBearer = bearer
        if let deleteAllOwnedHandler {
            return try await deleteAllOwnedHandler(bearer)
        }
        return 0
    }
}
