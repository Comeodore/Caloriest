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
    case underlying(Error)
}

@Observable
final nonisolated class AuthCoordinator {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Auth")

    private(set) var state: AuthState

    init() {
        Self.logger.info("[Auth] AuthCoordinator.init")
        if let user = Auth.auth().currentUser {
            state = .signedIn(uid: user.uid)
            Self.logger.info("[Auth] AuthCoordinator.init initial=signedIn uid=\(user.uid, privacy: .private)")
        } else {
            state = .signedOut
            Self.logger.info("[Auth] AuthCoordinator.init initial=signedOut")
        }
    }

    var displayName: String? {
        Auth.auth().currentUser?.displayName
    }

    func observe() async {
        Self.logger.info("[Auth] AuthCoordinator.observe attach")
        for await next in Self.authStateStream() {
            if state != next {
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
        }
        Self.logger.info("[Auth] AuthCoordinator.observe detach")
    }

    func signInWithGoogle() async throws {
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
        Self.logger.info("[Auth] signOut start")
        do {
            try Auth.auth().signOut()
        } catch {
            Self.logger.error("[Auth] signOut Auth.signOut failed: \(error.localizedDescription, privacy: .public)")
            throw AuthError.underlying(error)
        }
        GIDSignIn.sharedInstance.signOut()

        await flipToSignedOutAwaitingTransition()

        do {
            try await Firestore.firestore().terminate()
            try await Firestore.firestore().clearPersistence()
            Self.logger.notice("[Auth] signOut Firestore cleared")
        } catch {
            Self.logger
                .error(
                    "[Auth] signOut Firestore teardown failed (non-fatal, will reinit on next launch): \(error.localizedDescription, privacy: .public)"
                )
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
