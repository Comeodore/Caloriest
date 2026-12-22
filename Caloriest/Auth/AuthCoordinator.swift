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
    case unsentChanges
    case underlying(Error)
}

@Observable
final nonisolated class AuthCoordinator {

    private static let logger: Logger = .caloriest(.auth)

    private static let unfinishedDeletionKey = "unfinishedAccountDeletion"

    private(set) var state: AuthState
    private(set) var isDeletingAccount: Bool = false
    private(set) var unfinishedDeletionUid: String? {
        didSet { UserDefaults.standard.set(unfinishedDeletionUid, forKey: Self.unfinishedDeletionKey) }
    }

    private let changesRemain: () async -> Bool

    init(changesRemain: @escaping () async -> Bool = { await UnsentChanges.remain(in: Firestore.firestore()) }) {
        self.changesRemain = changesRemain
        unfinishedDeletionUid = UserDefaults.standard.string(forKey: Self.unfinishedDeletionKey)
        #if DEBUG
        if DemoMode.isActive {
            state = DemoMode.initialAuthState
            return
        }
        #endif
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
        #if DEBUG
        if DemoMode.isActive { return }
        #endif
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
    }

    func signInWithGoogle() async throws {
        #if DEBUG
        if DemoMode.isActive {
            state = DemoMode.signInState()
            return
        }
        #endif
        let credential = try await googleCredential(context: "signInWithGoogle")
        do {
            _ = try await Auth.auth().signIn(with: credential)
        } catch {
            Self.logger.error("[Auth] signInWithGoogle Firebase signIn failed: \(error.localizedDescription, privacy: .public)")
            throw AuthError.underlying(error)
        }
    }

    func signOut(losingUnsentChanges: Bool = false) async throws {
        if !losingUnsentChanges, await changesRemain() {
            Self.logger.notice("[Auth] signOut held back: changes are not sent yet")
            throw AuthError.unsentChanges
        }
        #if DEBUG
        if DemoMode.isActive {
            await finishSignOut(context: "demo")
            DemoMode.startOver()
            return
        }
        #endif
        do {
            try Auth.auth().signOut()
        } catch {
            Self.logger.error("[Auth] signOut Auth.signOut failed: \(error.localizedDescription, privacy: .public)")
            throw AuthError.underlying(error)
        }
        await finishSignOut(context: "signOut")
    }

    func deleteAccount(uid: String) async throws {
        guard !isDeletingAccount else { return }
        isDeletingAccount = true
        defer { isDeletingAccount = false }

        do {
            try await accountDeletion(uid: uid).run { unfinishedDeletionUid = uid }
        } catch {
            Self.logger.error("[Auth] deleteAccount stopped: \(String(describing: error), privacy: .public)")
            await reconnect()
            throw error
        }
        Self.logger.notice("[Auth] deleteAccount finished uid=\(uid, privacy: .private)")
        RecipeDraftStore(uid: uid).clear()
        await finishSignOut(context: "deleteAccount")
        #if DEBUG
        if DemoMode.isActive { DemoMode.startOver() }
        #endif
    }

    private func accountDeletion(uid: String) -> AccountDeletion {
        #if DEBUG
        if DemoMode.isActive { return DemoMode.accountDeletion }
        #endif
        return AccountDeletion(
            checkConnection: {
                _ = try await ProxyDeadline.run(.seconds(8)) { try await IDTokenSource.refreshed() }
            },
            confirmIdentity: { try await self.confirmIdentityWithGoogle() },
            eraseOnServer: { try await Self.eraseOnServer() },
            eraseFromPhone: {
                await self.reconnect()
                try await AccountDataEraser().erase(uid: uid)
            },
            removeSignIn: { try await Auth.auth().currentUser?.delete() }
        )
    }

    private static func eraseOnServer() async throws -> AccountClient.Answer {
        guard let token = try await IDTokenSource.refreshed() else { return .incomplete }
        try await Firestore.firestore().disableNetwork()
        return try await AccountClient().erase(bearer: token)
    }

    private func reconnect() async {
        #if DEBUG
        if DemoMode.isActive { return }
        #endif
        try? await Firestore.firestore().enableNetwork()
    }

    private func finishSignOut(context: String) async {
        GIDSignIn.sharedInstance.signOut()
        WeighInReminder.clearStored()
        await WeighInReminderScheduler().cancelAll()
        await WriteFailureCenter.shared.dismiss()
        unfinishedDeletionUid = nil
        await flipToSignedOutAwaitingTransition()
        await tearDownFirestore(context: context)
    }

    private func mapGIDError(_ error: Error, context: String) -> AuthError {
        let nsError = error as NSError
        if nsError.domain == kGIDSignInErrorDomain, nsError.code == GIDSignInError.canceled.rawValue {
            Self.logger.info("[Auth] \(context, privacy: .public) cancelled by user")
            return .cancelled
        }
        Self.logger.error("[Auth] \(context, privacy: .public) GID error: \(nsError.localizedDescription, privacy: .public)")
        return .underlying(error)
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

    private func confirmIdentityWithGoogle() async throws {
        guard let user = Auth.auth().currentUser else {
            Self.logger.error("[Auth] confirmIdentity no currentUser")
            throw AccountDeletionError.notConfirmed
        }
        let credential: AuthCredential
        do {
            credential = try await googleCredential(hint: user.email, context: "confirmIdentity")
        } catch AuthError.cancelled {
            throw AccountDeletionError.cancelled
        }
        do {
            _ = try await user.reauthenticate(with: credential)
            Self.logger.notice("[Auth] confirmIdentity success")
        } catch let error as NSError where error.code == AuthErrorCode.userMismatch.rawValue {
            Self.logger.notice("[Auth] confirmIdentity with another Google account")
            throw AccountDeletionError.anotherAccount
        } catch {
            Self.logger.error("[Auth] confirmIdentity failed: \(error.localizedDescription, privacy: .public)")
            throw AccountDeletionError.notConfirmed
        }
    }

    private func googleCredential(hint: String? = nil, context: String) async throws -> AuthCredential {
        guard let rootViewController = await Self.activeRootViewController() else {
            Self.logger.error("[Auth] \(context, privacy: .public) missing presenting scene")
            throw AuthError.missingPresentingScene
        }

        let result: GIDSignInResult
        do {
            result = try await GIDSignIn.sharedInstance.signIn(withPresenting: rootViewController, hint: hint)
        } catch {
            throw mapGIDError(error, context: context)
        }

        guard let idToken = result.user.idToken?.tokenString else {
            Self.logger.error("[Auth] \(context, privacy: .public) missing idToken")
            throw AuthError.missingIdToken
        }
        return GoogleAuthProvider.credential(withIDToken: idToken, accessToken: result.user.accessToken.tokenString)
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
