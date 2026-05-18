import Foundation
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

@MainActor
@Observable
final class AuthCoordinator {
    private(set) var state: AuthState = .loading

    nonisolated(unsafe) private var listenerHandle: AuthStateDidChangeListenerHandle?

    init() {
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
        } else {
            self.state = .signedOut
        }
        self.listenerHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in

            MainActor.assumeIsolated {
                guard let self else { return }
                if let user {
                    self.state = .signedIn(uid: user.uid)
                } else {
                    self.state = .signedOut
                }
            }
        }
    }

    private func detachListener() {
        if let handle = listenerHandle {
            Auth.auth().removeStateDidChangeListener(handle)
            listenerHandle = nil
        }
    }

    func signInWithGoogle() async throws {
        guard let rootViewController = Self.activeRootViewController() else {
            throw AuthError.missingPresentingScene
        }

        let result: GIDSignInResult
        do {
            result = try await GIDSignIn.sharedInstance.signIn(withPresenting: rootViewController)
        } catch {
            let nsError = error as NSError
            if nsError.domain == kGIDSignInErrorDomain, nsError.code == GIDSignInError.canceled.rawValue {
                throw AuthError.cancelled
            }
            throw AuthError.underlying(error)
        }

        guard let idToken = result.user.idToken?.tokenString else {
            throw AuthError.missingIdToken
        }
        let accessToken = result.user.accessToken.tokenString

        let credential = GoogleAuthProvider.credential(
            withIDToken: idToken,
            accessToken: accessToken
        )

        do {
            _ = try await Auth.auth().signIn(with: credential)

        } catch {
            throw AuthError.underlying(error)
        }
    }

    func signOut() async throws {
        detachListener()
        do {
            try Auth.auth().signOut()
        } catch {

            attachListener()
            throw AuthError.underlying(error)
        }
        GIDSignIn.sharedInstance.signOut()

        self.state = .signedOut
        await Task.yield()

        do {
            try await Firestore.firestore().terminate()
            try await Firestore.firestore().clearPersistence()
        } catch {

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
