import Foundation
@testable import Caloriest

final nonisolated class MockRecipeImageClient: RecipeImageClientProtocol {

    private(set) var uploadCallCount = 0
    private(set) var uploadLastBearer: String?
    private(set) var uploadLastDataSize: Int?

    private(set) var deleteCallCount = 0
    private(set) var deleteLastId: String?
    private(set) var deleteLastBearer: String?

    func upload(jpegData: Data, bearer: String) async throws -> UploadedRecipeImage {
        uploadCallCount += 1
        uploadLastBearer = bearer
        uploadLastDataSize = jpegData.count
        return UploadedRecipeImage(id: "mock-id", url: "https://caloriest-api.comeodore.services/v1/recipe-image/mock-id")
    }

    func delete(id: String, bearer: String) async throws -> Bool {
        deleteCallCount += 1
        deleteLastId = id
        deleteLastBearer = bearer
        return true
    }
}
