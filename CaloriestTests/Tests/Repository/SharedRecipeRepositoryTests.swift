import os
import XCTest
@testable import Caloriest

private final nonisolated class Journal: Sendable {

    private let entries = OSAllocatedUnfairLock<[String]>(initialState: [])

    var all: [String] {
        entries.withLock { $0 }
    }

    func add(_ entry: String) {
        entries.withLock { $0.append(entry) }
    }
}

private nonisolated struct RecordingShareClient: RecipeShareClientProtocol {

    let journal: Journal
    var failure: ProxyError?

    func invite(to recipeIds: [String], bearer: String) async throws -> String {
        journal.add("invite \(recipeIds.joined(separator: " ")) as \(bearer)")
        if let failure { throw failure }
        return "abc"
    }

    func invitation(token: String, bearer: String) async throws -> SharedRecipes {
        journal.add("invitation \(token) as \(bearer)")
        if let failure { throw failure }
        return SharedRecipes(offers: [])
    }

    func accept(token: String, bearer: String) async throws {
        journal.add("accept \(token) as \(bearer)")
        if let failure { throw failure }
    }
}

@MainActor
final class SharedRecipeRepositoryTests: BaseTestCase {

    private let journal = Journal()
    private let soup = Dish.makeMock(id: "AB12CD34-EF56-4A78-9B01-23456789ABCD", name: "Soup")

    private func makeRepository(
        token: String? = "me",
        syncFailure: ProxyError? = nil,
        failure: ProxyError? = nil
    ) -> SharedRecipeRepository {
        SharedRecipeRepository(
            client: RecordingShareClient(journal: journal, failure: failure),
            tokenProvider: { token },
            sync: { [journal] in
                journal.add("sync")
                return syncFailure
            }
        )
    }

    private func failure(of request: () async throws -> some Any) async -> SharedRecipeError? {
        do {
            _ = try await request()
            return nil
        } catch {
            return error as? SharedRecipeError
        }
    }

    func test_invite_sendsWaitingChangesFirst_andNamesRecipesAsTheServerDoes() async throws {
        let url = try await makeRepository().invite(to: [soup])

        XCTAssertEqual(journal.all, ["sync", "invite ab12cd34-ef56-4a78-9b01-23456789abcd as me"])
        XCTAssertEqual(url.absoluteString, "https://caloriest-api.comeodore.services/r/abc")
    }

    func test_accept_syncsBeforeAndAfter() async throws {
        try await makeRepository().accept(token: "abc")

        XCTAssertEqual(journal.all, ["sync", "accept abc as me", "sync"])
    }

    func test_withoutANetwork_nothingIsInvitedOrAccepted() async {
        let repository = makeRepository(syncFailure: .offline)

        let invited = await failure { try await repository.invite(to: [soup]) }
        let accepted = await failure { try await repository.accept(token: "abc") }

        XCTAssertEqual(invited, .request(.offline))
        XCTAssertEqual(accepted, .request(.offline))
        XCTAssertEqual(journal.all, ["sync", "sync"])
    }

    func test_refusals_areNamed() async {
        let gone = makeRepository(failure: .refused(status: 404))
        let full = makeRepository(failure: .refused(status: 409))

        let invite = await failure { try await gone.invite(to: [soup]) }
        let invitation = await failure { try await gone.invitation(token: "abc") }
        let accept = await failure { try await gone.accept(token: "abc") }
        let acceptOfAFullOne = await failure { try await full.accept(token: "abc") }

        XCTAssertEqual([invite, invitation, accept], [.notFound, .notFound, .notFound])
        XCTAssertEqual(acceptOfAFullOne, .tooManyPeople)
    }

    func test_signedOut_asksToSignIn_withoutARequest() async {
        let error = await failure { try await makeRepository(token: nil).invitation(token: "abc") }

        XCTAssertEqual(error, .request(.signInAgain))
        XCTAssertEqual(journal.all, [])
    }
}
