import FirebaseAuth
import FirebaseFirestore
import Foundation
import GoogleSignIn
import OSLog
import SwiftUI
import UIKit

nonisolated enum AuthState: Equatable {
    case loading
    case signedOut
    case signedIn(uid: String)
}

enum AuthError: Error {
    case cancelled
    case missingIdToken
    case missingPresentingScene
    case notAuthenticated
    case underlying(Error)
}

struct AuthEnvironment {
    let isRunningUITests: @Sendable () -> Bool
    let isMockSignedIn: @Sendable () -> Bool
    let isMockSignedOut: @Sendable () -> Bool
    let mockUid: @Sendable () -> String?
    let mockDisplayName: @Sendable () -> String?

    static let live = AuthEnvironment(
        isRunningUITests: { UITestEnvironment.isRunningUITests },
        isMockSignedIn: { UITestEnvironment.isMockSignedIn },
        isMockSignedOut: { UITestEnvironment.isMockSignedOut },
        mockUid: { UITestEnvironment.mockUid },
        mockDisplayName: { UITestEnvironment.mockDisplayName }
    )
}

@Observable
final nonisolated class AuthCoordinator {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Auth")

    private(set) var state: AuthState
    private(set) var isDeletingAccount: Bool = false
    private let env: AuthEnvironment

    init(env: AuthEnvironment = .live) {
        self.env = env
        Self.logger.info("[Auth] AuthCoordinator.init")
        if env.isRunningUITests() {
            state = Self.uiTestInitialState(env: env)
            switch state {
            case let .signedIn(uid):
                Self.logger.info("[Auth] AuthCoordinator.init test-mode initial=signedIn uid=\(uid, privacy: .private)")
            case .signedOut:
                Self.logger.info("[Auth] AuthCoordinator.init test-mode initial=signedOut")
            case .loading:
                Self.logger.info("[Auth] AuthCoordinator.init test-mode initial=loading")
            }
            return
        }
        if let user = Auth.auth().currentUser {
            state = .signedIn(uid: user.uid)
            Self.logger.info("[Auth] AuthCoordinator.init initial=signedIn uid=\(user.uid, privacy: .private)")
        } else {
            state = .signedOut
            Self.logger.info("[Auth] AuthCoordinator.init initial=signedOut")
        }
    }

    var displayName: String? {
        if env.isRunningUITests() {
            return env.mockDisplayName()
        }
        return Auth.auth().currentUser?.displayName
    }

    func observe() async {
        if env.isRunningUITests() {
            Self.logger.info("[Auth] AuthCoordinator.observe test-mode (no Firebase listener)")
            return
        }
        Self.logger.info("[Auth] AuthCoordinator.observe attach")
        for await next in Self.authStateStream() where state != next {
            switch next {
            case let .signedIn(uid):
                Self.logger.info("[Auth] AuthCoordinator.observe fire=signedIn uid=\(uid, privacy: .private)")
            case .signedOut:
                Self.logger.info("[Auth] AuthCoordinator.observe fire=signedOut")
            case .loading:
                break
            }
            state = next
        }
        Self.logger.info("[Auth] AuthCoordinator.observe detach")
    }

    func signInWithGoogle() async throws {
        if env.isRunningUITests() {
            let uid = env.mockUid() ?? "uitest-mock-uid"
            Self.logger.info("[Auth] signInWithGoogle test-mode → signedIn uid=\(uid, privacy: .private)")
            state = .signedIn(uid: uid)
            return
        }
        Self.logger.info("[Auth] signInWithGoogle start")
        guard let rootViewController = await Self.activeRootViewController() else {
            Self.logger.error("[Auth] signInWithGoogle missing presenting scene")
            throw AuthError.missingPresentingScene
        }

        let result: GIDSignInResult
        do {
            result = try await GIDSignIn.sharedInstance.signIn(withPresenting: rootViewController)
        } catch {
            let nsError = error as NSError
            if nsError.domain == kGIDSignInErrorDomain, nsError.code == GIDSignInError.canceled.rawValue {
                Self.logger.info("[Auth] signInWithGoogle cancelled by user")
                throw AuthError.cancelled
            }
            Self.logger.error("[Auth] signInWithGoogle GID error: \(nsError.localizedDescription, privacy: .public)")
            throw AuthError.underlying(error)
        }

        guard let idToken = result.user.idToken?.tokenString else {
            Self.logger.error("[Auth] signInWithGoogle missing idToken")
            throw AuthError.missingIdToken
        }
        let accessToken = result.user.accessToken.tokenString

        let credential = GoogleAuthProvider.credential(
            withIDToken: idToken,
            accessToken: accessToken
        )

        do {
            _ = try await Auth.auth().signIn(with: credential)
            Self.logger.notice("[Auth] signInWithGoogle success")
        } catch {
            Self.logger.error("[Auth] signInWithGoogle Firebase signIn failed: \(error.localizedDescription, privacy: .public)")
            throw AuthError.underlying(error)
        }
    }

    func signOut() async throws {
        if env.isRunningUITests() {
            Self.logger.info("[Auth] signOut test-mode")
            await flipToSignedOutAwaitingTransition()
            return
        }
        Self.logger.info("[Auth] signOut start")
        do {
            try Auth.auth().signOut()
        } catch {
            Self.logger.error("[Auth] signOut Auth.signOut failed: \(error.localizedDescription, privacy: .public)")
            throw AuthError.underlying(error)
        }
        GIDSignIn.sharedInstance.signOut()

        await flipToSignedOutAwaitingTransition()
        await tearDownFirestore(context: "signOut")
    }

    func deleteAccount() async throws {
        if env.isRunningUITests() {
            Self.logger.info("[Auth] deleteAccount test-mode")
            isDeletingAccount = true
            defer { isDeletingAccount = false }
            await flipToSignedOutAwaitingTransition()
            return
        }
        Self.logger.info("[Auth] deleteAccount start")
        isDeletingAccount = true
        defer { isDeletingAccount = false }

        guard let user = Auth.auth().currentUser else {
            Self.logger.error("[Auth] deleteAccount no currentUser")
            throw AuthError.notAuthenticated
        }
        let uid = user.uid

        do {
            try await ProfileRepository().purgeUserData(uid: uid)
            Self.logger.notice("[Auth] deleteAccount Firestore purge success uid=\(uid, privacy: .private)")
        } catch {
            Self.logger
                .error("[Auth] deleteAccount Firestore purge failed: \(error.localizedDescription, privacy: .public)")
            throw AuthError.underlying(error)
        }

        do {
            try await user.delete()
            Self.logger.notice("[Auth] deleteAccount Auth user deleted uid=\(uid, privacy: .private)")
        } catch let nsError as NSError where nsError.code == AuthErrorCode.requiresRecentLogin.rawValue {
            Self.logger.info("[Auth] deleteAccount requires recent login — re-authenticating")
            try await reauthenticateWithGoogle(user: user)
            do {
                try await user.delete()
                Self.logger.notice("[Auth] deleteAccount Auth user deleted after re-auth uid=\(uid, privacy: .private)")
            } catch {
                Self.logger
                    .error(
                        "[Auth] deleteAccount Auth.user.delete after re-auth failed: \(error.localizedDescription, privacy: .public)"
                    )
                throw AuthError.underlying(error)
            }
        } catch {
            Self.logger
                .error("[Auth] deleteAccount Auth.user.delete failed: \(error.localizedDescription, privacy: .public)")
            throw AuthError.underlying(error)
        }

        GIDSignIn.sharedInstance.signOut()

        await flipToSignedOutAwaitingTransition()
        await tearDownFirestore(context: "deleteAccount")
    }

    private func tearDownFirestore(context: String) async {
        do {
            try await Firestore.firestore().terminate()
            try await Firestore.firestore().clearPersistence()
            Self.logger.notice("[Auth] \(context, privacy: .public) Firestore cleared")
        } catch let error as NSError where Self.isFailedPrecondition(error) {
            Self.logger
                .error(
                    "[Auth] \(context, privacy: .public) Firestore clearPersistence failedPrecondition (non-fatal, will reinit on next launch) — a Firestore listener was likely still attached when teardown ran: \(error.localizedDescription, privacy: .public)"
                )
        } catch {
            Self.logger
                .error(
                    "[Auth] \(context, privacy: .public) Firestore teardown failed (non-fatal, will reinit on next launch): \(error.localizedDescription, privacy: .public)"
                )
        }
    }

    private func reauthenticateWithGoogle(user: User) async throws {
        guard let rootViewController = await Self.activeRootViewController() else {
            Self.logger.error("[Auth] reauthenticateWithGoogle missing presenting scene")
            throw AuthError.missingPresentingScene
        }

        let result: GIDSignInResult
        do {
            result = try await GIDSignIn.sharedInstance.signIn(withPresenting: rootViewController)
        } catch {
            let nsError = error as NSError
            if nsError.domain == kGIDSignInErrorDomain, nsError.code == GIDSignInError.canceled.rawValue {
                Self.logger.info("[Auth] reauthenticateWithGoogle cancelled by user")
                throw AuthError.cancelled
            }
            Self.logger.error("[Auth] reauthenticateWithGoogle GID error: \(nsError.localizedDescription, privacy: .public)")
            throw AuthError.underlying(error)
        }

        guard let idToken = result.user.idToken?.tokenString else {
            Self.logger.error("[Auth] reauthenticateWithGoogle missing idToken")
            throw AuthError.missingIdToken
        }
        let credential = GoogleAuthProvider.credential(
            withIDToken: idToken,
            accessToken: result.user.accessToken.tokenString
        )

        do {
            _ = try await user.reauthenticate(with: credential)
            Self.logger.notice("[Auth] reauthenticateWithGoogle success")
        } catch {
            Self.logger
                .error("[Auth] reauthenticateWithGoogle reauthenticate failed: \(error.localizedDescription, privacy: .public)")
            throw AuthError.underlying(error)
        }
    }

    private func flipToSignedOutAwaitingTransition() async {
        Self.logger.info("[Auth] signOut flip state=.signedOut, awaiting transition completion")
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            Task { @MainActor in
                withAnimation(AppMotion.smooth(duration: AppMotion.Duration.authRoute)) {
                    self.state = .signedOut
                } completion: {
                    Self.logger.info("[Auth] signOut transition completed")
                    continuation.resume()
                }
            }
        }
    }

    private static func isFailedPrecondition(_ error: NSError) -> Bool {
        error.domain == FirestoreErrorDomain
            && error.code == FirestoreErrorCode.failedPrecondition.rawValue
    }

    private static func uiTestInitialState(env: AuthEnvironment) -> AuthState {
        if env.isMockSignedIn() {
            let uid = env.mockUid() ?? "uitest-mock-uid"
            return .signedIn(uid: uid)
        }
        if env.isMockSignedOut() {
            return .signedOut
        }
        return .signedOut
    }

    private nonisolated static func authStateStream() -> AsyncStream<AuthState> {
        AsyncStream { continuation in
            let handle = Auth.auth().addStateDidChangeListener { _, user in
                continuation.yield(user.map { .signedIn(uid: $0.uid) } ?? .signedOut)
            }
            continuation.onTermination = { _ in
                Auth.auth().removeStateDidChangeListener(handle)
            }
        }
    }

    @MainActor
    private static func activeRootViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let active = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        return active?.keyWindow?.rootViewController ?? active?.windows.first?.rootViewController
    }
}
