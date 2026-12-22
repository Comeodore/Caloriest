@preconcurrency import FirebaseAuth
import Foundation

nonisolated enum IDTokenSource {

    static func current() async throws -> String? {
        try await token(forcingRefresh: false)
    }

    static func refreshed() async throws -> String? {
        try await token(forcingRefresh: true)
    }

    private static func token(forcingRefresh: Bool) async throws -> String? {
        #if DEBUG
        if DemoMode.isActive { return "demo-token" }
        #endif
        do {
            return try await Auth.auth().currentUser?.getIDTokenResult(forcingRefresh: forcingRefresh).token
        } catch let error as NSError where endsSession(error) {
            return nil
        }
    }

    static func endsSession(_ error: NSError) -> Bool {
        guard error.domain == AuthErrorDomain, let code = AuthErrorCode(rawValue: error.code) else { return false }
        return [.userTokenExpired, .invalidUserToken, .userDisabled, .userNotFound].contains(code)
    }
}
