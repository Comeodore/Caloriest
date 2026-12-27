import Foundation

nonisolated enum AccountDeletionError: Error, Equatable {
    case offline
    case cancelled
    case anotherAccount
    case sessionEnded
    case notDeleted

    var message: String {
        switch self {
        case .offline:
            String(localized: "You're offline, so nothing was deleted. Connect to the internet and try again.")
        case .cancelled:
            String(localized: "You didn't confirm with Apple, so nothing was deleted.")
        case .anotherAccount:
            String(localized: "That is a different Apple account, so nothing was deleted.")
        case .sessionEnded:
            String(localized: "You were signed out, so nothing was deleted. Sign in and try again.")
        case .notDeleted:
            String(localized: "Your account isn't deleted yet. Check your connection and try again.")
        }
    }
}
