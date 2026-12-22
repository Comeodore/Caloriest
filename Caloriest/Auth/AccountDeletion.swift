import Foundation

nonisolated enum AccountDeletionError: Error, Equatable {
    case offline
    case cancelled
    case anotherAccount
    case notConfirmed
    case unfinished

    var message: String {
        switch self {
        case .offline:
            String(localized: "You're offline, so nothing was deleted. Connect to the internet and try again.")
        case .cancelled:
            String(localized: "You didn't confirm with Google, so nothing was deleted.")
        case .anotherAccount:
            String(localized: "You chose a different Google account, so nothing was deleted. Try again with the account you use here.")
        case .notConfirmed:
            String(localized: "Google couldn't confirm that it's you, so nothing was deleted. Try again.")
        case .unfinished:
            String(localized: "Your account isn't deleted yet, but some of your data may already be gone. Check your connection and try again.")
        }
    }
}

nonisolated struct AccountDeletion {

    let checkConnection: () async throws -> Void
    let confirmIdentity: () async throws -> Void
    let eraseOnServer: () async throws -> AccountClient.Answer
    let eraseFromPhone: () async throws -> Void
    let removeSignIn: () async throws -> Void

    func run(onErasing: () -> Void) async throws {
        do {
            try await checkConnection()
        } catch {
            throw AccountDeletionError.offline
        }
        do {
            try await confirmIdentity()
        } catch {
            throw error as? AccountDeletionError ?? .notConfirmed
        }
        onErasing()
        do {
            switch try await eraseOnServer() {
            case .erased: break
            case .unsupported: try await eraseFromPhone()
            case .incomplete: throw AccountDeletionError.unfinished
            }
            try await removeSignIn()
        } catch {
            throw AccountDeletionError.unfinished
        }
    }
}
