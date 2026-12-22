import XCTest
@testable import Caloriest

@MainActor
final class AccountDeletionTests: BaseTestCase {

    private enum Step: Equatable {
        case connection, identity, erasing, server, phone, signIn
    }

    private struct Failure: Error {}

    private var steps: [Step] = []

    private func run(
        connection: Error? = nil,
        identity: Error? = nil,
        server: Result<AccountClient.Answer, Error> = .success(.erased),
        phone: Error? = nil,
        signIn: Error? = nil
    ) async -> AccountDeletionError? {
        steps = []
        let deletion = AccountDeletion(
            checkConnection: { try self.record(.connection, connection) },
            confirmIdentity: { try self.record(.identity, identity) },
            eraseOnServer: {
                try self.record(.server, nil)
                return try server.get()
            },
            eraseFromPhone: { try self.record(.phone, phone) },
            removeSignIn: { try self.record(.signIn, signIn) }
        )
        do {
            try await deletion.run { self.steps.append(.erasing) }
            return nil
        } catch {
            return error as? AccountDeletionError
        }
    }

    private func record(_ step: Step, _ error: Error?) throws {
        steps.append(step)
        if let error { throw error }
    }

    func test_cancelledGoogleSignIn_deletesNothing_andSaysSo() async {
        let error = await run(identity: AccountDeletionError.cancelled)

        XCTAssertEqual(error, .cancelled)
        XCTAssertEqual(steps, [.connection, .identity])
    }

    func test_withoutANetwork_nothingIsAskedOrDeleted() async {
        let error = await run(connection: Failure())

        XCTAssertEqual(error, .offline)
        XCTAssertEqual(steps, [.connection])
    }

    func test_serverErasesTheData_thenTheSignInIsRemoved() async {
        let error = await run()

        XCTAssertNil(error)
        XCTAssertEqual(steps, [.connection, .identity, .erasing, .server, .signIn])
    }

    func test_olderServer_theAppErasesTheDataItself() async {
        let error = await run(server: .success(.unsupported))

        XCTAssertNil(error)
        XCTAssertEqual(steps, [.connection, .identity, .erasing, .server, .phone, .signIn])
    }

    func test_dataLeftBehind_isNeverReportedAsSuccess() async {
        let incomplete = await run(server: .success(.incomplete))
        XCTAssertEqual(incomplete, .unfinished)
        XCTAssertEqual(steps, [.connection, .identity, .erasing, .server])

        let silent = await run(server: .failure(ProxyError.slow))
        XCTAssertEqual(silent, .unfinished)
        XCTAssertEqual(steps, [.connection, .identity, .erasing, .server])

        let phone = await run(server: .success(.unsupported), phone: Failure())
        XCTAssertEqual(phone, .unfinished)
        XCTAssertEqual(steps, [.connection, .identity, .erasing, .server, .phone])

        let account = await run(signIn: Failure())
        XCTAssertEqual(account, .unfinished)
    }
}
