import Foundation

public nonisolated protocol IdentityProof: Encodable, Sendable {}

public nonisolated struct AppleProof: IdentityProof {

    public let identityToken: String
    public let code: String
    public let nonce: String

    public init(identityToken: String, code: String, nonce: String) {
        self.identityToken = identityToken
        self.code = code
        self.nonce = nonce
    }
}

public nonisolated enum SignInAnswer: Equatable, Sendable {
    case signedIn(Session)
    case appleRefused
    case refused(reason: String)
    case unavailable
}

public nonisolated enum ConfirmAnswer: Equatable, Sendable {
    case confirmed
    case anotherPerson
    case appleRefused
    case sessionEnded
    case accountDeleted
    case unavailable
}

public nonisolated enum DeletionAnswer: Equatable, Sendable {
    case deleted
    case confirmFirst
    case sessionEnded
    case unavailable
}

public nonisolated protocol AccountTransport: Sendable {

    func signIn(_ proof: any IdentityProof, localUser: LocalUser?) async -> SignInAnswer
    func confirm(_ proof: any IdentityProof, token: String) async -> ConfirmAnswer
    func deleteAccount(token: String) async -> DeletionAnswer
    func signOut(token: String) async -> Bool
}

nonisolated enum AccountAnswer {

    private struct Refusal: Decodable {
        let code: String
        let reason: String?
    }

    static func signIn(status: Int, body: Data) -> SignInAnswer {
        switch (status, code(in: body)) {
        case (200, _): (try? JSONDecoder().decode(Session.self, from: body)).map { .signedIn($0) } ?? .unavailable
        case (401, _): .appleRefused
        case (422, _): .refused(reason: (try? JSONDecoder().decode(Refusal.self, from: body))?.reason ?? "")
        default: .unavailable
        }
    }

    static func confirm(status: Int, body: Data) -> ConfirmAnswer {
        switch (status, code(in: body)) {
        case (200, _): .confirmed
        case (401, "apple_refused"): .appleRefused
        case (401, _): .sessionEnded
        case (409, "different_apple_account"): .anotherPerson
        case (410, _): .accountDeleted
        default: .unavailable
        }
    }

    static func deletion(status: Int, body: Data) -> DeletionAnswer {
        switch (status, code(in: body)) {
        case (200, _), (410, _): .deleted
        case (401, "reauth_required"): .confirmFirst
        case (401, _): .sessionEnded
        default: .unavailable
        }
    }

    private static func code(in body: Data) -> String? {
        (try? JSONDecoder().decode(Refusal.self, from: body))?.code
    }
}
