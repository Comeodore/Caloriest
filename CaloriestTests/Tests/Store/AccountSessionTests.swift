import CaloriestStore
import os
import XCTest
@testable import Caloriest

@MainActor
final class AccountSessionTests: LocalStoreTestCase {

    private nonisolated struct Call {
        let method: String
        let path: String
        let headers: [String: String]
        let body: Data

        var json: [String: Any] {
            (try? JSONSerialization.jsonObject(with: body) as? [String: Any]) ?? [:]
        }
    }

    private let calls = OSAllocatedUnfairLock<[Call]>(initialState: [])
    private let userId = "6f9619ff-8b86-4011-b42d-00c04fc964ff"
    private let credential = AppleCredential(
        identityToken: "apple-identity-token",
        code: "apple-authorization-code",
        nonce: "the-raw-nonce-of-this-sign-in",
        user: "001234.apple-user",
        name: "Anna"
    )

    private var uidOfUser: String {
        userId.uppercased()
    }

    private var token: String {
        "cal_\(userId.replacingOccurrences(of: "-", with: ""))_\(String(repeating: "k", count: 43))"
    }

    private var sessionJSON: String {
        #"{"userId":"\#(userId)","token":"\#(token)","localCopy":"keep"}"#
    }

    private var recorded: [Call] {
        calls.withLock { $0 }
    }

    private func serve(_ answer: @escaping @Sendable (String, String) -> (Int, String)?) {
        let calls = calls
        URLProtocolStub.setHandler { request in
            guard let url = request.url else { throw URLError(.badURL) }
            let call = Call(
                method: request.httpMethod ?? "",
                path: url.path(),
                headers: request.allHTTPHeaderFields ?? [:],
                body: request.sentBody
            )
            calls.withLock { $0.append(call) }
            guard let (status, json) = answer(call.method, call.path) else { throw URLError(.networkConnectionLost) }
            return (URLProtocolStub.makeResponse(statusCode: status, url: url), Data(json.utf8))
        }
    }

    private func signedIn(started: Bool = false) async throws -> (data: LocalData, session: AccountSession) {
        let data = try await makeData(started: started)
        let session = AccountSession(data: data)
        let json = sessionJSON
        serve { method, path in method == "POST" && path == "/v1/session" ? (200, json) : nil }
        let result = await session.signIn(with: credential)
        XCTAssertEqual(result, .signedIn(uid: uidOfUser), "The fixture of this test: a sign-in the server accepted.")
        calls.withLock { $0 = [] }
        return (data, session)
    }

    private func onboard(in data: LocalData) async throws {
        try await ProfileRepository(data: data).commitOnboarding(
            uid: uidOfUser,
            displayName: "Anna",
            profile: .makeMock(),
            currentWeightKg: 82,
            today: .today()
        )
    }

    private func gate(of data: LocalData) async -> ProfileAnswer? {
        await first(of: ProfileRepository(data: data).observeProfile())
    }

    func test_signIn_acceptedByTheServer_signsInAsThatUser() async throws {
        let data = try await makeData(started: false)
        let session = AccountSession(data: data)
        let json = sessionJSON
        serve { _, _ in (200, json) }

        let result = await session.signIn(with: credential)

        XCTAssertEqual(result, .signedIn(uid: uidOfUser), "The app's id of the user is the upper-case text of the server's id.")
        XCTAssertEqual(tokenInVault, token, "The session token lives in the Keychain.")
        XCTAssertEqual(session.signedInUid, uidOfUser, "A relaunch finds the same user signed in.")
    }

    func test_signIn_sendsTheIdentityTokenTheCodeAndTheRawNonce_underContract3() async throws {
        let data = try await makeData(started: false)
        let json = sessionJSON
        serve { _, _ in (200, json) }

        _ = await AccountSession(data: data).signIn(with: credential)

        let call = try XCTUnwrap(recorded.first, "A sign-in asks the server.")
        XCTAssertEqual(recorded.count, 1, "One sign-in is one request.")
        XCTAssertEqual(call.method, "POST")
        XCTAssertEqual(call.path, "/v1/session", "POST /v1/session {identityToken, code, nonce, localUser}.")
        XCTAssertEqual(call.headers["X-Caloriest-Contract"], "3", "The new build speaks contract 3.")
        XCTAssertEqual(call.json["identityToken"] as? String, "apple-identity-token")
        XCTAssertEqual(call.json["code"] as? String, "apple-authorization-code")
        XCTAssertEqual(call.json["nonce"] as? String, "the-raw-nonce-of-this-sign-in",
                       "The server gets the RAW nonce and hashes it itself; Apple got the hash.")
        XCTAssertNotEqual(call.json["nonce"] as? String, AppleSignIn.hashed("the-raw-nonce-of-this-sign-in"))
        XCTAssertNil(call.headers["Authorization"], "There is no session yet to name.")
        XCTAssertTrue(call.json["localUser"] is NSNull || call.json["localUser"] == nil,
                      "A phone without a copy names no local user.")
    }

    func test_signIn_refusedByApple_keepsNothing() async throws {
        let data = try await makeData(started: false)
        let session = AccountSession(data: data)
        serve { _, _ in (401, #"{"code":"apple_refused"}"#) }

        let result = await session.signIn(with: credential)

        XCTAssertEqual(result, .refusedByApple)
        XCTAssertNil(tokenInVault, "A refused sign-in leaves nothing in the vault.")
        XCTAssertNil(session.signedInUid)
    }

    func test_signIn_droppedConnection_isUnavailable() async throws {
        let data = try await makeData(started: false)
        let session = AccountSession(data: data)
        serve { _, _ in nil }

        let result = await session.signIn(with: credential)

        XCTAssertEqual(result, .unavailable, "A server that cannot be reached shows 'Couldn't sign in'.")
        XCTAssertNil(tokenInVault)
        XCTAssertNil(session.signedInUid)
    }

    func test_signingInAgainAsTheSamePerson_continuesWhereItWas() async throws {
        let (data, session) = try await signedIn()
        try await WeightRepository(data: data).upsert(uid: uidOfUser, day: CalendarDay(year: 2026, month: 12, day: 20), kg: 80)
        let waitingBefore = await data.value(.unsentChanges)
        await session.forget(erasingCopy: false)
        let json = sessionJSON
        serve { _, _ in (200, json) }

        let result = await session.signIn(with: credential)

        XCTAssertEqual(result, .signedIn(uid: uidOfUser), "Signing in again as the same person continues where it was.")
        let weights = await data.value(.weights)
        XCTAssertEqual(weights.map(\.kg), [80], "The diary on this phone is kept.")
        let waitingAfter = await data.value(.unsentChanges)
        XCTAssertGreaterThan(waitingBefore, 0)
        XCTAssertEqual(waitingAfter, waitingBefore, "What was not sent is still waiting to be sent.")
        XCTAssertEqual(tokenInVault, token)
        let localUser = recorded.last?.json["localUser"] as? [String: Any]
        XCTAssertEqual((localUser?["id"] as? String)?.lowercased(), userId,
                       "The phone names the user whose copy it holds, so the server can say what to do with it.")
    }

    func test_signOut_endsTheSessionOnTheServer_withTheToken() async throws {
        let (_, session) = try await signedIn()
        serve { _, _ in (200, "{}") }

        await session.signOut()

        let call = try XCTUnwrap(recorded.first, "Sign-out tells the server.")
        XCTAssertEqual(call.method, "DELETE")
        XCTAssertEqual(call.path, "/v1/session", "Sign-out is DELETE /v1/session.")
        XCTAssertEqual(call.headers["Authorization"], "Bearer \(token)", "The server ends the session this token names.")
        XCTAssertEqual(call.headers["X-Caloriest-Contract"], "3")
    }

    func test_signOut_emptiesTheVault_andErasesTheCopy() async throws {
        let (data, session) = try await signedIn()
        try await onboard(in: data)
        let before = await data.value(.profile)
        XCTAssertNotNil(before, "The fixture of this test: a profile on the phone.")
        serve { _, _ in (200, "{}") }

        await session.signOut()

        XCTAssertNil(tokenInVault, "After sign-out the session is gone from the phone.")
        XCTAssertNil(session.signedInUid)
        let profile = await data.value(.profile)
        let weights = await data.value(.weights)
        let waiting = await data.value(.unsentChanges)
        XCTAssertNil(profile, "The phone's copy is erased.")
        XCTAssertTrue(weights.isEmpty, "The weights go with the copy.")
        XCTAssertEqual(waiting, 0, "Nothing of the erased copy is sent later.")
        let answer = await gate(of: data)
        XCTAssertEqual(answer, .notDownloadedYet, "The next sign-in on this phone downloads; it is not a new user.")
    }

    func test_signOut_whenTheServerDoesNotAnswer_stillSignsOutOnThePhone() async throws {
        let (data, session) = try await signedIn()
        try await onboard(in: data)
        serve { _, _ in nil }

        await session.signOut()

        XCTAssertEqual(recorded.first?.path, "/v1/session", "The server was asked.")
        XCTAssertNil(tokenInVault, "Sign-out works without the server.")
        let profile = await data.value(.profile)
        XCTAssertNil(profile, "The copy is erased also when the server did not hear it.")
    }

    func test_unsentChangesRemain_whenAChangeWaitsAndTheServerDoesNotAnswer_isTrue() async throws {
        let (data, session) = try await signedIn()
        try await WeightRepository(data: data).upsert(uid: uidOfUser, day: CalendarDay(year: 2026, month: 12, day: 20), kg: 80)
        URLProtocolStub.neverAnswer()
        let started = Date()

        let remain = await session.unsentChangesRemain(after: .milliseconds(300))

        XCTAssertTrue(remain, "If some remain after the wait, the question appears.")
        XCTAssertLessThan(Date().timeIntervalSince(started), 2.5, "The wait is bounded by its limit, not by the server.")
        let weights = await data.value(.weights)
        XCTAssertEqual(weights.count, 1, "Asking changes nothing on the phone.")
    }

    func test_forget_keepingTheCopy_clearsTheTokenAndKeepsTheDiary() async throws {
        let (data, session) = try await signedIn()
        try await onboard(in: data)

        await session.forget(erasingCopy: false)

        XCTAssertNil(tokenInVault, "A session the server ended is gone from the phone.")
        XCTAssertNil(session.signedInUid, "Without a session nobody is signed in: Welcome appears.")
        let profile = await data.value(.profile)
        let weights = await data.value(.weights)
        let waiting = await data.value(.unsentChanges)
        XCTAssertNotNil(profile, "The notice says that the diary on this phone is kept.")
        XCTAssertEqual(weights.count, 1)
        XCTAssertGreaterThan(waiting, 0, "What was not sent is kept to be sent after the next sign-in.")
    }

    func test_deleteAccount_acceptedByTheServer_erasesTheCopy() async throws {
        let (data, session) = try await signedIn()
        try await onboard(in: data)
        serve { method, path in method == "DELETE" && path == "/v1/account" ? (200, #"{"deleted":true,"appleRevoked":true}"#) : nil }

        let result = await session.deleteAccount { nil }

        XCTAssertEqual(result, .deleted)
        XCTAssertEqual(recorded.first?.headers["Authorization"], "Bearer \(token)", "The deletion names the session.")
        let profile = await data.value(.profile)
        XCTAssertNil(profile, "Success erases the copy.")
    }

    func test_deleteAccount_afterAnOldSignIn_asksAppleOnceInTheMiddle() async throws {
        let (data, session) = try await signedIn()
        try await onboard(in: data)
        let asked = OSAllocatedUnfairLock(initialState: 0)
        let confirmed = OSAllocatedUnfairLock(initialState: false)
        let fresh = AppleCredential(
            identityToken: "fresh-token",
            code: "fresh-code",
            nonce: "fresh-nonce",
            user: "001234.apple-user",
            name: nil
        )
        serve { method, path in
            switch (method, path) {
            case ("POST", "/v1/session/confirm"):
                confirmed.withLock { $0 = true }
                return (200, "{}")
            case ("DELETE", "/v1/account"):
                return confirmed.withLock { $0 } ? (200, #"{"deleted":true,"appleRevoked":true}"#) : (401, #"{"code":"reauth_required"}"#)
            default:
                return nil
            }
        }

        let result = await session.deleteAccount {
            asked.withLock { $0 += 1 }
            return fresh
        }

        XCTAssertEqual(result, .deleted)
        XCTAssertEqual(asked.withLock { $0 }, 1, "If the sign-in is older than 10 minutes, Apple's sheet appears once.")
        XCTAssertEqual(recorded.map(\.path), ["/v1/account", "/v1/session/confirm", "/v1/account"],
                       "DELETE /v1/account, a fresh Apple sign-in at /v1/session/confirm, then the deletion.")
        let proof = try XCTUnwrap(recorded.first { $0.path == "/v1/session/confirm" })
        XCTAssertEqual(proof.json["identityToken"] as? String, "fresh-token")
        XCTAssertEqual(proof.json["code"] as? String, "fresh-code")
        XCTAssertEqual(proof.json["nonce"] as? String, "fresh-nonce", "The confirmation carries the raw nonce of the fresh sheet.")
        XCTAssertEqual(proof.headers["Authorization"], "Bearer \(token)")
        let profile = await data.value(.profile)
        XCTAssertNil(profile, "Success erases the copy.")
    }

    func test_deleteAccount_cancellingApplesSheet_changesNothing() async throws {
        let (data, session) = try await signedIn()
        try await onboard(in: data)
        let asked = OSAllocatedUnfairLock(initialState: 0)
        serve { method, path in method == "DELETE" && path == "/v1/account" ? (401, #"{"code":"reauth_required"}"#) : nil }

        let result = await session.deleteAccount {
            asked.withLock { $0 += 1 }
            return nil
        }

        XCTAssertEqual(result, .cancelled, "Cancelling the sheet changes nothing.")
        XCTAssertEqual(asked.withLock { $0 }, 1)
        XCTAssertEqual(recorded.map(\.path), ["/v1/account"], "Nothing is sent after the sheet was cancelled.")
        XCTAssertEqual(tokenInVault, token, "The user stays signed in.")
        let profile = await data.value(.profile)
        XCTAssertNotNil(profile, "The diary stays.")
    }

    func test_deleteAccount_withAnotherAppleAccount_deletesNothing() async throws {
        let (data, session) = try await signedIn()
        try await onboard(in: data)
        let other = AppleCredential(
            identityToken: "other-token",
            code: "other-code",
            nonce: "other-nonce",
            user: "009999.other",
            name: nil
        )
        serve { method, path in
            switch (method, path) {
            case ("POST", "/v1/session/confirm"):
                return (409, #"{"code":"different_apple_account"}"#)
            case ("DELETE", "/v1/account"):
                return (401, #"{"code":"reauth_required"}"#)
            default:
                return nil
            }
        }

        let result = await session.deleteAccount { other }

        XCTAssertEqual(result, .anotherAccount, "That is a different Apple account, so nothing was deleted.")
        XCTAssertEqual(tokenInVault, token, "The user stays signed in.")
        let profile = await data.value(.profile)
        XCTAssertNotNil(profile, "Nothing was deleted.")
    }

    func test_deleteAccount_offline_deletesNothing() async throws {
        let (data, session) = try await signedIn()
        try await onboard(in: data)
        serve { _, _ in nil }

        let result = await session.deleteAccount { nil }

        XCTAssertEqual(result, .notDeleted, "Offline shows today's message and nothing is deleted.")
        let profile = await data.value(.profile)
        XCTAssertNotNil(profile, "The diary stays.")
        XCTAssertEqual(tokenInVault, token)
    }
}
