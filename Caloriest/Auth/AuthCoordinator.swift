import Foundation
import OSLog
import UIKit
import FirebaseAuth
import FirebaseFirestore
import GoogleSignIn

enum AuthState: Sendable, Equatable {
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
nonisolated final class AuthCoordinator {
    private(set) var state: AuthState = .loading

    nonisolated(unsafe) private var listenerHandle: AuthStateDidChangeListenerHandle?

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Auth")

    init() {
        Self.logger.info("AuthCoordinator.init")
        attachListener()
    }

    deinit {
        if let handle = listenerHandle {
            Auth.auth().removeStateDidChangeListener(handle)
        }
    }

    private func attachListener() {

        if let user = Auth.auth().currentUser {
            self.state = .signedIn(uid: user.uid)
            Self.logger.info("AuthCoordinator.attach initial=signedIn uid=\(user.uid, privacy: .private)")
        } else {
            self.state = .signedOut
            Self.logger.info("AuthCoordinator.attach initial=signedOut")
        }
        self.listenerHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in

            MainActor.assumeIsolated {
                guard let self else { return }
                if let user {
                    self.state = .signedIn(uid: user.uid)
                    Self.logger.info("AuthCoordinator.listener fire=signedIn uid=\(user.uid, privacy: .private)")
                } else {
                    self.state = .signedOut
                    Self.logger.info("AuthCoordinator.listener fire=signedOut")
                }
            }
        }
    }

    private func detachListener() {
        if let handle = listenerHandle {
            Auth.auth().removeStateDidChangeListener(handle)
            listenerHandle = nil
            Self.logger.info("AuthCoordinator.detach listener removed")
        }
    }

    func signInWithGoogle() async throws {
        Self.logger.info("signInWithGoogle start")
        guard let rootViewController = Self.activeRootViewController() else {
            Self.logger.error("signInWithGoogle missing presenting scene")
            throw AuthError.missingPresentingScene
        }

        let result: GIDSignInResult
        do {
            result = try await GIDSignIn.sharedInstance.signIn(withPresenting: rootViewController)
        } catch {
            let nsError = error as NSError
            if nsError.domain == kGIDSignInErrorDomain, nsError.code == GIDSignInError.canceled.rawValue {
                Self.logger.info("signInWithGoogle cancelled by user")
                throw AuthError.cancelled
            }
            Self.logger.error("signInWithGoogle GID error: \(nsError.localizedDescription, privacy: .public)")
            throw AuthError.underlying(error)
        }

        guard let idToken = result.user.idToken?.tokenString else {
            Self.logger.error("signInWithGoogle missing idToken")
            throw AuthError.missingIdToken
        }
        let accessToken = result.user.accessToken.tokenString

        let credential = GoogleAuthProvider.credential(
            withIDToken: idToken,
            accessToken: accessToken
        )

        do {
            _ = try await Auth.auth().signIn(with: credential)
            Self.logger.notice("signInWithGoogle success")
        } catch {
            Self.logger.error("signInWithGoogle Firebase signIn failed: \(error.localizedDescription, privacy: .public)")
            throw AuthError.underlying(error)
        }
    }

    func signOut() async throws {
        Self.logger.info("signOut start")
        detachListener()
        do {
            try Auth.auth().signOut()
        } catch {
            Self.logger.error("signOut Auth.signOut failed: \(error.localizedDescription, privacy: .public)")
            attachListener()
            throw AuthError.underlying(error)
        }
        GIDSignIn.sharedInstance.signOut()

        self.state = .signedOut
        await Task.yield()

        do {
            try await Firestore.firestore().terminate()
            try await Firestore.firestore().clearPersistence()
            Self.logger.notice("signOut Firestore cleared")
        } catch {
            Self.logger.error("signOut Firestore teardown failed: \(error.localizedDescription, privacy: .public)")
            attachListener()
            throw AuthError.underlying(error)
        }
        attachListener()
    }

    private static func activeRootViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes
        let windowScene = scenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
            ?? scenes.compactMap { $0 as? UIWindowScene }.first
        let keyWindow = windowScene?.windows.first { $0.isKeyWindow }
            ?? windowScene?.windows.first
        return keyWindow?.rootViewController
    }
}
