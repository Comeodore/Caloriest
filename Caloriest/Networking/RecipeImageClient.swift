@preconcurrency import Alamofire
import Foundation

nonisolated struct UploadedRecipeImage: Decodable, Equatable {
    let id: String
    let url: String
}

protocol RecipeImageClientProtocol: Sendable {
    func upload(jpegData: Data, bearer: String) async throws -> UploadedRecipeImage
    func delete(id: String, bearer: String) async throws -> Bool
}

struct RecipeImageClient: RecipeImageClientProtocol {

    private nonisolated struct DeleteOneResponse: Decodable {
        let deleted: Bool
    }

    private let base: String
    private let session: Session
    private let uploadLimit: Duration

    nonisolated init(
        baseURL: String = ProxyAPI.baseURL,
        session: Session = ProxyAPI.session,
        uploadLimit: Duration = .seconds(60)
    ) {
        base = baseURL
        self.session = session
        self.uploadLimit = uploadLimit
    }

    func upload(jpegData: Data, bearer: String) async throws -> UploadedRecipeImage {
        do {
            return try await ProxyDeadline.run(uploadLimit) {
                try await session.upload(
                    jpegData,
                    to: "\(base)/v1/recipe-image",
                    method: .post,
                    headers: [
                        "Authorization": "Bearer \(bearer)",
                        "Content-Type": "image/jpeg"
                    ]
                )
                .validate(statusCode: [200, 201])
                .serializingDecodable(UploadedRecipeImage.self)
                .value
            }
        } catch where error.isCancellation {
            throw CancellationError()
        } catch {
            throw ProxyError(error)
        }
    }

    func delete(id: String, bearer: String) async throws -> Bool {
        guard let path = RecipeImageURL.path(id: id) else { return false }
        do {
            return try await session.request(
                "\(base)\(path)",
                method: .delete,
                headers: ["Authorization": "Bearer \(bearer)"]
            )
            .validate(statusCode: 200..<300)
            .serializingDecodable(DeleteOneResponse.self)
            .value
            .deleted
        } catch where error.isCancellation {
            throw CancellationError()
        } catch {
            throw ProxyError(error)
        }
    }
}
