import Foundation
@testable import Caloriest

final nonisolated class MockRecipeImageRepository: RecipeImageRepositoryProtocol {

    var uploadHandler: ((Data) async throws -> UploadedRecipeImage)?
    private(set) var uploadCallCount = 0
    private(set) var uploadedDataSizes: [Int] = []

    var deleteHandler: ((String) async -> Void)?
    private(set) var deleteCallCount = 0
    private(set) var deletedIds: [String] = []

    var deleteAllOwnedHandler: ((String) async -> Bool)?
    private(set) var deleteAllOwnedCallCount = 0
    private(set) var deleteAllOwnedLastUid: String?

    func upload(jpegData: Data) async throws -> UploadedRecipeImage {
        uploadCallCount += 1
        uploadedDataSizes.append(jpegData.count)
        if let uploadHandler {
            return try await uploadHandler(jpegData)
        }
        let id = "mock-upload-id-\(uploadCallCount)"
        return UploadedRecipeImage(id: id, url: "https://caloriest-api.comeodore.services/v1/recipe-image/\(id)")
    }

    var copyHandler: ((String) async throws -> UploadedRecipeImage)?
    private(set) var copiedIds: [String] = []

    func copy(id: String) async throws -> UploadedRecipeImage {
        copiedIds.append(id)
        guard let copyHandler else { throw RecipeImageError.malformed }
        return try await copyHandler(id)
    }

    func delete(id: String) async {
        deleteCallCount += 1
        deletedIds.append(id)
        if let deleteHandler {
            await deleteHandler(id)
        }
    }

    func deleteAllOwned(uid: String) async -> Bool {
        deleteAllOwnedCallCount += 1
        deleteAllOwnedLastUid = uid
        if let deleteAllOwnedHandler {
            return await deleteAllOwnedHandler(uid)
        }
        return true
    }
}
