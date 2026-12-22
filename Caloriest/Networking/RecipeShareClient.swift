@preconcurrency import Alamofire
import Foundation

protocol RecipeShareClientProtocol: Sendable {
    func publish(envelope: RecipeShareEnvelope, bearer: String) async throws -> String
    func fetch(token: String) async throws -> RecipeShareEnvelope
    func deleteOwned(bearer: String) async throws
}

struct RecipeShareClient: RecipeShareClientProtocol {

    private nonisolated struct PublishResponse: Decodable {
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

    func publish(envelope: RecipeShareEnvelope, bearer: String) async throws -> String {
        try await ProxyDeadline.run(limit) {
            await session.request(
                "\(base)/v1/recipe-share",
                method: .post,
                parameters: envelope,
                encoder: JSONParameterEncoder.default,
                headers: [.authorization(bearerToken: bearer)]
            )
            .validate(statusCode: [200, 201])
            .serializingDecodable(PublishResponse.self)
            .response
        }
        .proxyValue()
        .token
    }

    func fetch(token: String) async throws -> RecipeShareEnvelope {
        try await ProxyDeadline.run(limit) {
            await session.request("\(base)/v1/recipe-share/\(token)")
                .validate(statusCode: [200])
                .serializingDecodable(RecipeShareEnvelope.self)
                .response
        }
        .proxyValue()
    }

    func deleteOwned(bearer: String) async throws {
        _ = try await session.request(
            "\(base)/v1/recipe-share",
            method: .delete,
            headers: [.authorization(bearerToken: bearer)]
        )
        .validate(statusCode: 200..<300)
        .serializingData()
        .response
        .proxyValue()
    }
}
