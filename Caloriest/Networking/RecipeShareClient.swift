@preconcurrency import Alamofire
import Foundation

protocol RecipeShareClientProtocol: Sendable {
    func invite(to recipeIds: [String], bearer: String) async throws -> String
    func invitation(token: String, bearer: String) async throws -> SharedRecipes
    func accept(token: String, bearer: String) async throws
}

struct RecipeShareClient: RecipeShareClientProtocol {

    private nonisolated struct Invited: Decodable {
        let token: String
    }

    private let base: String
    private let session: Session
    private let limit: Duration

    nonisolated init(
        baseURL: String = ProxyAPI.baseURL,
        session: Session = ProxyAPI.session,
        limit: Duration = .seconds(12)
    ) {
        base = baseURL
        self.session = session
        self.limit = limit
    }

    func invite(to recipeIds: [String], bearer: String) async throws -> String {
        try await ProxyDeadline.run(limit) {
            await session.request(
                "\(base)/v1/recipe-invite",
                method: .post,
                parameters: ["recipeIds": recipeIds],
                encoder: JSONParameterEncoder.default,
                headers: [.authorization(bearerToken: bearer)]
            )
            .validate(statusCode: [200])
            .serializingDecodable(Invited.self)
            .response
        }
        .proxyValue()
        .token
    }

    func invitation(token: String, bearer: String) async throws -> SharedRecipes {
        try await ProxyDeadline.run(limit) {
            await session.request("\(base)/v1/recipe-invite/\(token)", headers: [.authorization(bearerToken: bearer)])
                .validate(statusCode: [200])
                .serializingDecodable(SharedRecipes.self)
                .response
        }
        .proxyValue()
    }

    func accept(token: String, bearer: String) async throws {
        _ = try await ProxyDeadline.run(limit) {
            await session.request(
                "\(base)/v1/recipe-invite/\(token)/accept",
                method: .post,
                headers: [.authorization(bearerToken: bearer)]
            )
            .validate(statusCode: [200])
            .serializingData()
            .response
        }
        .proxyValue()
    }
}
