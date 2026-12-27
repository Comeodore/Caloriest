import XCTest
@testable import Caloriest

@MainActor
final class ShareImportCoordinatorTests: BaseTestCase {

    private let token = "AbCdEfGhIjKlMnOpQrStUv"

    private func makeValidImportURL() throws -> URL {
        try XCTUnwrap(
            RecipeShareLinkBuilder.universalLink(token: token),
            "Test precondition: universalLink(token:) must return non-nil for a token of the server."
        )
    }

    func test_openedLink_isLoading_thenShowsItsRecipes() async throws {
        let mock = MockSharedRecipeRepository()
        mock.invitationHandler = { _ in .makeMock() }
        let coordinator = ShareImportCoordinator(repository: mock)
        let url = try makeValidImportURL()

        coordinator.handleIncoming(url: url)
        XCTAssertEqual(coordinator.state, .loading,
                       "State must be .loading immediately after handleIncoming before the Task completes.")

        await pollUntil(timeout: 2) {
            if case .pending = coordinator.state { return true }
            return false
        }

        if case let .pending(shared) = coordinator.state {
            XCTAssertEqual(shared.offers.count, 1,
                           "The import shows the recipes the server answered with, here one.")
            XCTAssertEqual(shared.offers[0].dish.name, "Borscht",
                           "The import shows the name of the received recipe.")
        } else {
            XCTFail("Expected state .pending after successful fetch; got \(coordinator.state)")
        }
    }

    func test_closedImport_doesNotReopen_whenTheAnswerArrivesLate() async throws {
        let gate = AsyncGate()
        let answered = expectation(description: "answered")
        let mock = MockSharedRecipeRepository()
        mock.invitationHandler = { _ in
            await gate.wait()
            defer { answered.fulfill() }
            return .makeMock()
        }
        let coordinator = ShareImportCoordinator(repository: mock)
        XCTAssertTrue(try coordinator.handleIncoming(url: makeValidImportURL()))

        coordinator.clear()
        await gate.open()
        await fulfillment(of: [answered], timeout: 1)
        for _ in 0..<5 { await Task.yield() }

        XCTAssertEqual(coordinator.state, .idle)
    }

    func test_linkOpenedWhileSignedOut_isKept_andAskedAgainAfterTheSignIn() async throws {
        let mock = MockSharedRecipeRepository()
        mock.invitationHandler = { _ in throw SharedRecipeError.request(.signInAgain) }
        let coordinator = ShareImportCoordinator(repository: mock)
        try coordinator.handleIncoming(url: makeValidImportURL())
        await pollUntil { coordinator.state == .failed(.request(.signInAgain)) }
        XCTAssertTrue(coordinator.hasPendingImport)

        mock.invitationHandler = nil
        coordinator.signedIn()
        await pollUntil { coordinator.state == .pending(.makeMock()) }

        XCTAssertEqual(mock.askedTokens, [token, token])
        XCTAssertEqual(coordinator.pendingToken, token)
    }

    func test_finish_clearsTheImportAndCountsIt() {
        let coordinator = ShareImportCoordinator(repository: MockSharedRecipeRepository())

        coordinator.finish()

        XCTAssertEqual(coordinator.state, .idle)
        XCTAssertEqual(coordinator.finishedImports, 1)
    }
}
