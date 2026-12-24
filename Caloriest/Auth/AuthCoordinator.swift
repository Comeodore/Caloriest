import Foundation
import OSLog
import SwiftUI

nonisolated enum AuthState: Equatable {
    case loading
    case signedOut
    case signedIn(uid: String)
}

enum AuthError: Error {
    case cancelled
    case missingIdToken
    case unsentChanges
    case anotherAccountOnThisPhone
    case unavailable
    case underlying(Error)
}

@Observable
final nonisolated class AuthCoordinator {
    private static let logger: Logger = .caloriest(.auth)
    private static let nameKey = "signedInName"

    private(set) var state: AuthState
    private(set) var isDeletingAccount: Bool = false
    private(set) var notice: String?
    private(set) var displayName: String? {
        didSet { UserDefaults.standard.set(displayName, forKey: Self.nameKey) }
    }

    @ObservationIgnored private var departure: Task<Void, Never>?

    private let session: AccountSession
    private let askApple: @Sendable () async throws -> AppleCredential

    init(
        session: AccountSession = AccountSession(),
        askApple: @escaping @Sendable () async throws -> AppleCredential = { try await AppleSignIn.credential() }
    ) {
        self.session = session
        self.askApple = askApple
        displayName = UserDefaults.standard.string(forKey: Self.nameKey)
        #if DEBUG
        if DemoMode.isActive {
            state = DemoMode.initialAuthState
            return
        }
        #endif
        if let uid = session.signedInUid {
            state = .signedIn(uid: uid)
            Self.logger.info("[Auth] AuthCoordinator.init initial=signedIn uid=\(uid, privacy: .private)")
        } else {
            state = .signedOut
            Self.logger.info("[Auth] AuthCoordinator.init initial=signedOut")
        }
    }

    @MainActor
    func observe() async {
        #if DEBUG
        if DemoMode.isActive {
            await DemoMode.prepare()
            return
        }
        #endif
        if case .signedIn = state { SyncScheduler.shared.start() }
        for await end in SessionEvents.all {
            guard case .signedIn = state else { continue }
            Self.logger.notice("[Auth] the session ended: \(String(describing: end), privacy: .public)")
            await depart { [self] in
                await leave(context: "sessionEnded", notice: end.notice)
                await session.forget(erasingCopy: end == .accountGone)
            }
        }
    }

    @MainActor
    func signIn() async throws {
        await departure?.value
        let result: SignInResult
        #if DEBUG
        if DemoMode.isActive {
            guard let uid = await session.startWithoutServer() else { throw AuthError.unavailable }
            notice = nil
            state = .signedIn(uid: uid)
            return
        }
        if let appleSub = DemoMode.trustedAppleSub {
            result = await session.signInWithoutApple(as: appleSub)
            try enter(result, name: nil)
            return
        }
        #endif
        let credential = try await askApple()
        result = await session.signIn(with: credential)
        try enter(result, name: credential.name)
    }

    @MainActor
    private func enter(_ result: SignInResult, name: String?) throws {
        switch result {
        case let .signedIn(uid):
            if let name { displayName = name }
            notice = nil
            state = .signedIn(uid: uid)
            SyncScheduler.shared.start()
            Self.logger.notice("[Auth] signIn success uid=\(uid, privacy: .private)")
        case .anotherAccountOnThisPhone:
            throw AuthError.anotherAccountOnThisPhone
        case .refusedByApple, .unavailable:
            throw AuthError.unavailable
        }
    }

    @MainActor
    func signOut(losingUnsentChanges: Bool = false) async throws {
        #if DEBUG
        if DemoMode.isActive {
            await leave(context: "demo", notice: nil)
            await session.forget(erasingCopy: true)
            DemoMode.startOver()
            return
        }
        #endif
        if !losingUnsentChanges, await session.unsentChangesRemain() {
            Self.logger.notice("[Auth] signOut held back: changes are not sent yet")
            throw AuthError.unsentChanges
        }
        await depart { [self] in
            SyncScheduler.shared.stop()
            await flipToSignedOutAwaitingTransition(notice: nil)
            await session.signOut()
            await forgetThisPhone(context: "signOut")
        }
    }

    @MainActor
    func deleteAccount(uid: String) async throws {
        guard !isDeletingAccount else { return }
        isDeletingAccount = true
        defer { isDeletingAccount = false }
        try await removeAccount()
        Self.logger.notice("[Auth] deleteAccount finished uid=\(uid, privacy: .private)")
        RecipeDraftStore(uid: uid).clear()
        await depart { [self] in
            await leave(context: "deleteAccount", notice: nil)
            await session.forget(erasingCopy: true)
        }
        #if DEBUG
        if DemoMode.isActive { DemoMode.startOver() }
        #endif
    }

    @MainActor
    private func removeAccount() async throws {
        #if DEBUG
        if DemoMode.isActive {
            try await DemoMode.deleteAccount()
            return
        }
        #endif
        switch await removal() {
        case .deleted:
            return
        case .cancelled:
            throw AccountDeletionError.cancelled
        case .anotherAccount:
            throw AccountDeletionError.anotherAccount
        case .sessionEnded:
            SessionEvents.report(.endedByServer)
            throw AccountDeletionError.sessionEnded
        case .notDeleted:
            Self.logger.error("[Auth] deleteAccount stopped: the server did not delete the account")
            throw SyncScheduler.shared.isOnline ? AccountDeletionError.notDeleted : AccountDeletionError.offline
        }
    }

    private func removal() async -> AccountRemoval {
        #if DEBUG
        if let appleSub = DemoMode.trustedAppleSub {
            return await session.deleteAccountWithoutApple(as: appleSub)
        }
        #endif
        let askApple = askApple
        return await session.deleteAccount(askApple: { try? await askApple() })
    }

    @MainActor
    private func depart(_ steps: @escaping @MainActor () async -> Void) async {
        let earlier = departure
        let task = Task { @MainActor in
            await earlier?.value
            await steps()
        }
        departure = task
        await task.value
    }

    @MainActor
    private func leave(context: String, notice: String?) async {
        SyncScheduler.shared.stop()
        await flipToSignedOutAwaitingTransition(notice: notice)
        await forgetThisPhone(context: context)
    }

    @MainActor
    private func forgetThisPhone(context: String) async {
        WeighInReminder.clearStored()
        await WeighInReminderScheduler().cancelAll()
        WriteFailureCenter.shared.dismiss()
        displayName = nil
        Self.logger.notice("[Auth] \(context, privacy: .public) finished")
    }

    @MainActor
    private func flipToSignedOutAwaitingTransition(notice: String?) async {
        Self.logger.info("[Auth] signOut flip state=.signedOut, awaiting transition completion")
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            withAnimation(AppMotion.smooth(duration: AppMotion.Duration.authRoute)) {
                self.notice = notice
                self.state = .signedOut
            } completion: {
                Self.logger.info("[Auth] signOut transition completed")
                continuation.resume()
            }
        }
    }
}
