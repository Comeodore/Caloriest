import CaloriestStore
import os
import XCTest
@testable import Caloriest

@MainActor
final class AuthCoordinatorFlowTests: LocalStoreTestCase {

    private static let keysTheCoordinatorClears = ["signedInName", WeighInReminder.storageKey]

    private let asked = OSAllocatedUnfairLock(initialState: 0)
    private let userId = "0b1e7a52-3c4d-4e5f-8a9b-1c2d3e4f5a6b"
    private let credential = AppleCredential(
        identityToken: "apple-identity-token",
        code: "apple-authorization-code",
        nonce: "the-raw-nonce-of-this-sign-in",
        user: "001234.apple-user",
        name: "Anna"
    )

    private var defaultsBefore: [String: Any] = [:]

    private var uidOfUser: String {
        userId.uppercased()
    }

    private var token: String {
        "cal_\(userId.replacingOccurrences(of: "-", with: ""))_\(String(repeating: "k", count: 43))"
    }

    private var sessionJSON: String {
        #"{"userId":"\#(userId)","token":"\#(token)","localCopy":"keep"}"#
    }

    private var requests: [String] {
        URLProtocolStub.captured().map { "\($0.httpMethod ?? "") \($0.url?.path() ?? "")" }
    }

    private var timesAppleWasAsked: Int {
        asked.withLock { $0 }
    }

    private var unfinishedRecipe: RecipeDraftStore {
        RecipeDraftStore(uid: uidOfUser)
    }

    override func setUp() async throws {
        try await super.setUp()
        await waitForTheNotificationServiceOfThePhone()
    }

    override func setUp() {
        super.setUp()
        for key in Self.keysTheCoordinatorClears {
            defaultsBefore[key] = UserDefaults.standard.object(forKey: key)
        }
    }

    override func tearDown() {
        for key in Self.keysTheCoordinatorClears {
            UserDefaults.standard.set(defaultsBefore[key], forKey: key)
        }
        defaultsBefore = [:]
        unfinishedRecipe.clear()
        super.tearDown()
    }

    private func waitForTheNotificationServiceOfThePhone() async {
        _ = await SystemWeighInNotificationCenter().pendingIdentifiers()
    }

    private func thePhoneHasNetwork() {
        SyncScheduler.shared.networkChanged(isOnline: true)
    }

    private func serve(_ answer: @escaping @Sendable (String, String) -> (Int, String)?) {
        URLProtocolStub.setHandler { request in
            guard let url = request.url else { throw URLError(.badURL) }
            guard let (status, json) = answer(request.httpMethod ?? "", url.path()) else {
                throw URLError(.networkConnectionLost)
            }
            return (URLProtocolStub.makeResponse(statusCode: status, url: url), Data(json.utf8))
        }
    }

    private func signedIn() async throws -> (data: LocalData, session: AccountSession) {
        let data = try await makeData(started: false)
        let session = AccountSession(data: data)
        let json = sessionJSON
        serve { method, path in method == "POST" && path == "/v1/session" ? (200, json) : nil }
        let result = await session.signIn(with: credential)
        XCTAssertEqual(result, .signedIn(uid: uidOfUser), "The fixture of this test: a sign-in the server accepted.")
        URLProtocolStub.reset()
        return (data, session)
    }

    private func makeCoordinator(
        _ session: AccountSession,
        apple: (@Sendable () async throws -> AppleCredential)? = nil
    ) -> AuthCoordinator {
        let asked = asked
        let credential = credential
        return AuthCoordinator(session: session) {
            asked.withLock { $0 += 1 }
            guard let apple else { return credential }
            return try await apple()
        }
    }

    private func logWeight(in data: LocalData) async throws {
        try await WeightRepository(data: data).upsert(uid: uidOfUser, day: CalendarDay(year: 2026, month: 12, day: 20), kg: 80)
    }

    private func error(
        thrownBy work: @escaping @MainActor () async throws -> Void,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws -> (any Error)? {
        let outcome = OSAllocatedUnfairLock<Result<Bool, any Error>?>(initialState: nil)
        Task { @MainActor in
            do {
                try await work()
                outcome.withLock { $0 = .success(true) }
            } catch {
                outcome.withLock { $0 = .failure(error) }
            }
        }
        let deadline = Date().addingTimeInterval(30)
        while outcome.withLock({ $0 == nil }), Date() < deadline {
            try? await Task.sleep(for: .milliseconds(20))
        }
        let result = try XCTUnwrap(outcome.withLock { $0 }, "The call did not come back within 30 s.", file: file, line: line)
        if case let .failure(error) = result { return error }
        return nil
    }

    func test_launch_withASessionOnThePhone_opensTheDiary_withoutAskingTheServer() async throws {
        let (_, session) = try await signedIn()

        let coordinator = makeCoordinator(session)

        XCTAssertEqual(coordinator.state, .signedIn(uid: uidOfUser),
                       "With a copy on the phone a cold launch opens the diary at once.")
        XCTAssertEqual(requests, [], "Also in airplane mode, so the launch asks the server nothing.")
        XCTAssertEqual(timesAppleWasAsked, 0, "A launch shows no Apple sheet.")
        XCTAssertNil(coordinator.notice, "A plain launch has nothing to say.")
    }

    func test_launch_withACopyButNoSession_showsWelcome() async throws {
        let (data, session) = try await signedIn()
        try await logWeight(in: data)
        await session.forget(erasingCopy: false)

        let coordinator = makeCoordinator(session)

        XCTAssertEqual(coordinator.state, .signedOut,
                       "A diary that is kept on the phone without a session still asks to sign in again.")
    }

    func test_signIn_cancellingApplesSheet_showsNothing() async throws {
        let data = try await makeData(started: false)
        let json = sessionJSON
        serve { _, _ in (200, json) }
        let coordinator = makeCoordinator(AccountSession(data: data)) { throw AuthError.cancelled }

        let error = try await error(thrownBy: { try await coordinator.signIn() })

        guard case .cancelled = error as? AuthError else {
            return XCTFail("Cancelling Apple's sheet shows nothing, so the sign-in must end as cancelled and not as " +
                "a failure with an alert. Got \(String(describing: error)).")
        }
        XCTAssertEqual(coordinator.state, .signedOut, "Welcome stays.")
        XCTAssertNil(coordinator.notice, "Cancelling shows nothing.")
        XCTAssertEqual(requests, [], "Without Apple's answer there is nothing to send.")
        XCTAssertNil(tokenInVault)
    }

    func test_signIn_serverThatCannotBeReached_failsAsUnavailable() async throws {
        let data = try await makeData(started: false)
        serve { _, _ in nil }
        let coordinator = makeCoordinator(AccountSession(data: data))

        let error = try await error(thrownBy: { try await coordinator.signIn() })

        guard case .unavailable = error as? AuthError else {
            return XCTFail("A server that cannot be reached shows 'Couldn't sign in' with 'Check your connection and " +
                "try again.', so the sign-in fails as unavailable. Got \(String(describing: error)).")
        }
        XCTAssertEqual(coordinator.state, .signedOut, "Welcome stays under the alert.")
        XCTAssertEqual(timesAppleWasAsked, 1)
        XCTAssertNil(tokenInVault, "A failed sign-in keeps no session.")
    }

    func test_signOut_withUnsentChanges_asksFirst_andChangesNothing() async throws {
        let (data, session) = try await signedIn()
        try await logWeight(in: data)
        let coordinator = makeCoordinator(session)

        let error = try await error(thrownBy: { try await coordinator.signOut() })

        guard case .unsentChanges = error as? AuthError else {
            return XCTFail("If unsent changes remain, the existing question appears, so sign-out stops with that " +
                "answer. Got \(String(describing: error)).")
        }
        XCTAssertEqual(coordinator.state, .signedIn(uid: uidOfUser), "The question comes before anything is done.")
        XCTAssertEqual(tokenInVault, token, "The session is kept until the person answers.")
        XCTAssertFalse(requests.contains("DELETE /v1/session"), "The session on the server is not ended yet.")
        let weights = await data.value(.weights)
        let waiting = await data.value(.unsentChanges)
        XCTAssertEqual(weights.map(\.kg), [80], "The copy is kept until the person answers.")
        XCTAssertGreaterThan(waiting, 0, "What was not sent still waits.")
    }

    func test_signOutAnyway_endsTheSessionOnTheServer_erasesTheCopy_andShowsWelcome() async throws {
        let (data, session) = try await signedIn()
        try await logWeight(in: data)
        let coordinator = makeCoordinator(session)
        serve { method, path in method == "DELETE" && path == "/v1/session" ? (200, "{}") : nil }

        let error = try await error(thrownBy: { try await coordinator.signOut(losingUnsentChanges: true) })

        XCTAssertNil(error, "After 'Sign out anyway' sign-out goes on. Got \(String(describing: error)).")
        let ended = URLProtocolStub.captured().first { $0.httpMethod == "DELETE" && $0.url?.path() == "/v1/session" }
        XCTAssertEqual(ended?.value(forHTTPHeaderField: "Authorization"), "Bearer \(token)",
                       "The session ends on the server.")
        XCTAssertNil(tokenInVault, "The session is gone from the phone.")
        let weights = await data.value(.weights)
        let waiting = await data.value(.unsentChanges)
        XCTAssertTrue(weights.isEmpty, "The phone's copy is erased.")
        XCTAssertEqual(waiting, 0, "'Sign out anyway' gives up what was not sent.")
        XCTAssertEqual(coordinator.state, .signedOut, "Welcome appears.")
        XCTAssertNil(coordinator.notice, "A sign-out the person chose has no notice; only an ended session or a gone " +
                                             "account has one.")
    }

    func test_signOut_withNothingUnsent_goesOnWithoutTheQuestion() async throws {
        let (data, session) = try await signedIn()
        let coordinator = makeCoordinator(session)
        serve { method, path in method == "DELETE" && path == "/v1/session" ? (200, "{}") : nil }

        let error = try await error(thrownBy: { try await coordinator.signOut() })

        XCTAssertNil(error, "When nothing remains there is no question. Got \(String(describing: error)).")
        XCTAssertTrue(requests.contains("DELETE /v1/session"), "The session ends on the server.")
        XCTAssertNil(tokenInVault, "The session is gone from the phone.")
        XCTAssertEqual(coordinator.state, .signedOut, "Welcome appears.")
        XCTAssertNil(coordinator.notice)
        XCTAssertEqual(makeCoordinator(AccountSession(data: data)).state, .signedOut, "The next launch shows Welcome too.")
    }

    func test_deleteAccount_success_erasesTheCopyAndTheUnfinishedRecipe_andShowsWelcome() async throws {
        let (data, session) = try await signedIn()
        try await logWeight(in: data)
        unfinishedRecipe.savePhoto(Data([0xFF, 0xD8]))
        XCTAssertNotNil(unfinishedRecipe.loadPhoto(), "The fixture of this test: an unfinished recipe on the phone.")
        let coordinator = makeCoordinator(session)
        serve { method, path in
            method == "DELETE" && path == "/v1/account" ? (200, #"{"deleted":true,"appleRevoked":true}"#) : nil
        }

        let error = try await error(thrownBy: { try await coordinator.deleteAccount(uid: self.uidOfUser) })

        XCTAssertNil(error, "The server deleted the account. Got \(String(describing: error)).")
        XCTAssertEqual(coordinator.state, .signedOut, "Success shows Welcome.")
        XCTAssertNil(coordinator.notice, "Welcome after a deletion has no notice.")
        XCTAssertNil(tokenInVault, "The session is gone with the account.")
        let weights = await data.value(.weights)
        XCTAssertTrue(weights.isEmpty, "Success erases the copy.")
        XCTAssertNil(unfinishedRecipe.loadPhoto(), "Success erases the unfinished recipe.")
        XCTAssertEqual(timesAppleWasAsked, 0, "Apple's sheet appears only if the sign-in is older than 10 minutes.")
        XCTAssertFalse(coordinator.isDeletingAccount)
    }

    func test_deleteAccount_afterAnOldSignIn_asksAppleOnce_thenDeletes() async throws {
        let (_, session) = try await signedIn()
        let coordinator = makeCoordinator(session)
        let confirmed = OSAllocatedUnfairLock(initialState: false)
        serve { method, path in
            switch (method, path) {
            case ("POST", "/v1/session/confirm"):
                confirmed.withLock { $0 = true }
                return (200, "{}")
            case ("DELETE", "/v1/account"):
                return confirmed.withLock { $0 }
                    ? (200, #"{"deleted":true,"appleRevoked":true}"#)
                    : (401, #"{"code":"reauth_required"}"#)
            default:
                return nil
            }
        }

        let error = try await error(thrownBy: { try await coordinator.deleteAccount(uid: self.uidOfUser) })

        XCTAssertNil(error, "After Apple's sheet the account is deleted. Got \(String(describing: error)).")
        XCTAssertEqual(timesAppleWasAsked, 1, "If the sign-in is older than 10 minutes, Apple's sheet appears once.")
        XCTAssertEqual(requests, ["DELETE /v1/account", "POST /v1/session/confirm", "DELETE /v1/account"],
                       "The sheet appears in the middle of the deletion.")
        XCTAssertEqual(coordinator.state, .signedOut, "Success shows Welcome.")
    }

    func test_deleteAccount_cancellingApplesSheet_changesNothing() async throws {
        let (data, session) = try await signedIn()
        try await logWeight(in: data)
        let coordinator = makeCoordinator(session) { throw AuthError.cancelled }
        serve { method, path in method == "DELETE" && path == "/v1/account" ? (401, #"{"code":"reauth_required"}"#) : nil }

        let error = try await error(thrownBy: { try await coordinator.deleteAccount(uid: self.uidOfUser) })

        XCTAssertEqual(error as? AccountDeletionError, .cancelled,
                       "Cancelling the sheet changes nothing. Got \(String(describing: error)).")
        XCTAssertEqual(coordinator.state, .signedIn(uid: uidOfUser), "The person stays signed in.")
        XCTAssertEqual(tokenInVault, token)
        XCTAssertEqual(requests, ["DELETE /v1/account"], "Nothing is sent after the sheet was cancelled.")
        let weights = await data.value(.weights)
        XCTAssertEqual(weights.map(\.kg), [80], "The diary stays.")
        XCTAssertFalse(coordinator.isDeletingAccount)
    }

    func test_deleteAccount_withAnotherAppleAccount_deletesNothing_andSaysSo() async throws {
        let (data, session) = try await signedIn()
        try await logWeight(in: data)
        let coordinator = makeCoordinator(session) {
            AppleCredential(identityToken: "other-token", code: "other-code", nonce: "other-nonce", user: "009999.other", name: nil)
        }
        serve { method, path in
            switch (method, path) {
            case ("POST", "/v1/session/confirm"): (409, #"{"code":"different_apple_account"}"#)
            case ("DELETE", "/v1/account"): (401, #"{"code":"reauth_required"}"#)
            default: nil
            }
        }

        let error = try await error(thrownBy: { try await coordinator.deleteAccount(uid: self.uidOfUser) })

        XCTAssertEqual((error as? AccountDeletionError)?.message, "That is a different Apple account, so nothing was deleted.",
                       "The message, word for word. Got \(String(describing: error)).")
        XCTAssertEqual(coordinator.state, .signedIn(uid: uidOfUser), "Nothing was deleted, the person stays signed in.")
        XCTAssertEqual(tokenInVault, token)
        let weights = await data.value(.weights)
        XCTAssertEqual(weights.map(\.kg), [80], "Nothing was deleted.")
    }

    func test_deleteAccount_serverThatFails_saysTheAccountIsNotDeletedYet() async throws {
        let (data, session) = try await signedIn()
        try await logWeight(in: data)
        let coordinator = makeCoordinator(session)
        serve { _, _ in (503, #"{"code":"unavailable"}"#) }
        thePhoneHasNetwork()

        let error = try await error(thrownBy: { try await coordinator.deleteAccount(uid: self.uidOfUser) })

        XCTAssertEqual((error as? AccountDeletionError)?.message,
                       "Your account isn't deleted yet. Check your connection and try again.",
                       "The message of a server that does not answer, word for word. Got \(String(describing: error)).")
        XCTAssertEqual(coordinator.state, .signedIn(uid: uidOfUser), "The server deletes all or nothing: nothing here.")
        XCTAssertEqual(tokenInVault, token)
        let weights = await data.value(.weights)
        XCTAssertEqual(weights.map(\.kg), [80], "The diary stays.")
        XCTAssertFalse(coordinator.isDeletingAccount)
    }

    func test_deleteAccount_whenTheServerEndedTheSession_deletesNothing_andReportsTheEndedSession() async throws {
        try SessionEventsEar.skipWhenTheHostAppIsSignedIn()
        let (data, session) = try await signedIn()
        try await logWeight(in: data)
        let coordinator = makeCoordinator(session)
        serve { _, _ in (401, #"{"code":"session_ended"}"#) }
        let mark = await SessionEventsEar.open()

        let first = try await error(thrownBy: { try await coordinator.deleteAccount(uid: self.uidOfUser) })
        let second = try await error(thrownBy: { try await coordinator.deleteAccount(uid: self.uidOfUser) })

        XCTAssertEqual(first as? AccountDeletionError, .sessionEnded,
                       "A 401 session_ended is never retried and means the session ended. Got \(String(describing: first)).")
        XCTAssertEqual(second as? AccountDeletionError, .sessionEnded, "A second try says the same.")
        let events = await SessionEventsEar.events(since: mark, waitingForOne: true)
        XCTAssertFalse(events.isEmpty,
                       "The ended session must be reported, or Welcome never appears. The deletion was tried twice, " +
                           "because the app that hosts the tests listens too and may take one event.")
        XCTAssertEqual(Set(events.map(\.notice)),
                       ["You were signed out. Your diary on this phone is kept: sign in again to continue."],
                       "The notice, word for word: the diary on this phone is kept.")
        XCTAssertEqual(timesAppleWasAsked, 0, "An ended session is not a reason for Apple's sheet.")
        let weights = await data.value(.weights)
        XCTAssertEqual(weights.map(\.kg), [80], "The diary on this phone is kept.")
    }

    func test_signInAsAnotherAccount_whileTheSignOutStillEndsTheSession_isNotUndoneByIt() async throws {
        let newUserId = "7c9e6679-7425-40de-944b-e07fc1f90ae7"
        let newUid = newUserId.uppercased()
        let newToken = "cal_\(newUserId.replacingOccurrences(of: "-", with: ""))_\(String(repeating: "n", count: 43))"
        let newSession = #"{"userId":"\#(newUserId)","token":"\#(newToken)","localCopy":"keep"}"#
        let (data, session) = try await signedIn()
        try await logWeight(in: data)
        let coordinator = makeCoordinator(session)
        let hasLeft = OSAllocatedUnfairLock(initialState: false)
        URLProtocolStub.neverAnswer()
        let leaving = Task { @MainActor in
            defer { hasLeft.withLock { $0 = true } }
            try await coordinator.signOut(losingUnsentChanges: true)
        }
        await pollUntil(timeout: 5) { coordinator.state == .signedOut && self.requests.contains("DELETE /v1/session") }
        URLProtocolStub.reset()
        serve { method, path in method == "POST" && path == "/v1/session" ? (200, newSession) : nil }
        XCTAssertFalse(hasLeft.withLock { $0 },
                       "The fixture of this test: Welcome is shown and the sign-out still ends the session on the server.")

        let refusal = try await error(thrownBy: {
            try await coordinator.signIn()
            SyncScheduler.shared.stop()
        })
        let departure = await leaving.result

        XCTAssertNil(refusal, "The sign-in started on Welcome succeeds. Got \(String(describing: refusal)).")
        guard case .success = departure else {
            return XCTFail("The fixture of this test: the sign-out went through. Got \(departure).")
        }
        XCTAssertEqual(coordinator.state, .signedIn(uid: newUid),
                       "A sign-in started while the sign-out is still finishing is not undone by it: when both " +
                           "have finished the coordinator is signed in.")
        XCTAssertEqual(tokenInVault, newToken, "When both have finished the vault holds the new token.")
        XCTAssertEqual(data.accountId, UUID(uuidString: newUserId),
                       "When both have finished the store holds the new account.")
        XCTAssertEqual(AccountSession(data: data).signedInUid, newUid,
                       "The next launch finds the new session and the new account.")
        XCTAssertEqual(coordinator.displayName, credential.name,
                       "The name the new sign-in brought is not wiped by the sign-out before it.")
        XCTAssertNil(coordinator.notice)
        XCTAssertEqual(timesAppleWasAsked, 1, "One sign-in is one Apple sheet.")
        XCTAssertEqual(requests, ["POST /v1/session"], "One sign-in is one request.")
        let weights = await data.value(.weights)
        let waiting = await data.value(.unsentChanges)
        XCTAssertTrue(weights.isEmpty, "The copy of the session before was erased by its sign-out.")
        XCTAssertEqual(waiting, 0, "'Sign out anyway' gave up what was not sent.")
    }
}
