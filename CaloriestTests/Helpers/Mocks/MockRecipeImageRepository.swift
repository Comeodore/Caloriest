import Foundation
@testable import Caloriest

final nonisolated class MockRecipeImageRepository: RecipeImageRepositoryProtocol {

    var uploadHandler: ((Data) async throws -> UploadedRecipeImage)?
    private(set) var uploadCallCount = 0

    private(set) var deleteCallCount = 0
    private(set) var deletedIds: [String] = []

    func upload(jpegData: Data) async throws -> UploadedRecipeImage {
        uploadCallCount += 1
        if let uploadHandler {
            return try await uploadHandler(jpegData)
        }
        let id = "mock-upload-id-\(uploadCallCount)"
        return UploadedRecipeImage(id: id, url: "https://caloriest-api.comeodore.services/v1/recipe-image/\(id)")
    }

    func copy(id: String) async throws -> UploadedRecipeImage {
        throw RecipeImageError.malformed
    }

    func delete(id: String) async {
        deleteCallCount += 1
        deletedIds.append(id)
    }

    func deleteAllOwned(uid: String) async -> Bool {
        true
    }
}
