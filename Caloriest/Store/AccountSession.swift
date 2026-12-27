import CaloriestStore
import Foundation
import OSLog

nonisolated struct AppleCredential {
    let identityToken: String
    let code: String
    let nonce: String
    let user: String
    let name: String?
}

nonisolated enum SignInResult: Equatable {
    case signedIn(uid: String)
    case refusedByApple
    case unavailable
    case anotherAccountOnThisPhone
}

nonisolated enum AccountRemoval: Equatable {
    case deleted
    case cancelled
    case anotherAccount
    case sessionEnded
    case notDeleted
}

nonisolated struct AccountSession {
    private static let logger: Logger = .caloriest(.auth)

    let data: LocalData

    init(data: LocalData = .shared) {
        self.data = data
    }

    var signedInUid: String? {
        guard data.vault.token != nil, let account = data.accountId else { return nil }
        return RowID.text(account)
    }

    func signIn(with credential: AppleCredential) async -> SignInResult {
        await signIn(
            AppleProof(identityToken: credential.identityToken, code: credential.code, nonce: credential.nonce),
            appleSub: credential.user
        )
    }

    #if DEBUG
    private struct TrustedProof: IdentityProof {
        let appleSub: String
    }

    func signInWithoutApple(as appleSub: String) async -> SignInResult {
        await signIn(TrustedProof(appleSub: appleSub), appleSub: appleSub)
    }

    func startWithoutServer() async -> String? {
        let account = UUID()
        do {
            try await data.store.startWithoutServer(as: account)
            return RowID.text(account)
        } catch {
            return nil
        }
    }
    #endif

    private func signIn(_ proof: any IdentityProof, appleSub: String) async -> SignInResult {
        let localUser = try? await data.store.localUser(of: appleSub)
        switch await data.transport.signIn(proof, localUser: localUser) {
        case let .signedIn(session):
            do {
                guard try await data.sync.use(session, appleSub: appleSub) == .ready else {
                    Self.logger.notice("[Auth] signIn stopped: this phone holds another account's diary")
                    return .anotherAccountOnThisPhone
                }
            } catch {
                Self.logger.error("[Auth] signIn could not prepare the store: \(String(describing: error), privacy: .public)")
                return .unavailable
            }
            data.vault.keep(session.token)
            return .signedIn(uid: RowID.text(session.userId))
        case .appleRefused:
            Self.logger.error("[Auth] signIn refused: Apple's proof was not accepted")
            return .refusedByApple
        case let .refused(reason):
            Self.logger.error("[Auth] signIn refused reason=\(reason, privacy: .public)")
            return .unavailable
        case .unavailable:
            return .unavailable
        }
    }

    func unsentChangesRemain(after limit: Duration = .seconds(3)) async -> Bool {
        guard await data.value(.unsentChanges) > 0 else { return false }
        _ = try? await ProxyDeadline.run(limit) { await SyncScheduler.shared.send() }
        return await data.value(.unsentChanges) > 0
    }

    func signOut() async {
        if let token = data.vault.token {
            _ = try? await ProxyDeadline.run(.seconds(5)) { await data.transport.signOut(token: token) }
        }
        await forget(erasingCopy: true)
    }

    func forget(erasingCopy: Bool) async {
        data.vault.clear()
        do {
            try await data.sync.forget(erasingCopy: erasingCopy)
        } catch {
            Self.logger.error("[Auth] the copy could not be erased: \(String(describing: error), privacy: .public)")
        }
    }

    func deleteAccount(askApple: @escaping @Sendable () async -> AppleCredential?) async -> AccountRemoval {
        await deleteAccount {
            await askApple().map { AppleProof(identityToken: $0.identityToken, code: $0.code, nonce: $0.nonce) }
        }
    }

    #if DEBUG
    func deleteAccountWithoutApple(as appleSub: String) async -> AccountRemoval {
        await deleteAccount { TrustedProof(appleSub: appleSub) }
    }
    #endif

    private func deleteAccount(proving: @Sendable () async -> (any IdentityProof)?) async -> AccountRemoval {
        do {
            switch try await data.sync.deleteAccount(over: data.transport, proving: proving) {
            case .deleted: return .deleted
            case .cancelled: return .cancelled
            case .anotherPerson: return .anotherAccount
            case .signInNeeded: return .sessionEnded
            case .notDeleted: return .notDeleted
            }
        } catch {
            Self.logger.error("[Auth] deleteAccount failed: \(String(describing: error), privacy: .public)")
            return .notDeleted
        }
    }
}
