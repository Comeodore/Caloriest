import XCTest
@testable import Caloriest

@MainActor
final class AuthCoordinatorTests: BaseTestCase {

    private func testModeEnv(
        signedIn: Bool = false,
        signedOut: Bool = false,
        mockUid: String? = nil,
        mockDisplayName: String? = nil
    ) -> AuthEnvironment {
        AuthEnvironment(
            isRunningUITests: { true },
            isMockSignedIn: { signedIn },
            isMockSignedOut: { signedOut },
            mockUid: { mockUid },
            mockDisplayName: { mockDisplayName }
        )
    }

    func test_init_testModeMockSignedIn_setsStateToSignedInWithMockUid_perSchema5() {
        let coordinator = AuthCoordinator(env: testModeEnv(signedIn: true, mockUid: "alice-uid"))

        XCTAssertEqual(coordinator.state, .signedIn(uid: "alice-uid"),
                       "CLAUDE.md §5: 'Sign in with Google is the only entry path' — in UI-test mode, " +
                           "AuthCoordinator.init must honor CALORIEST_MOCK_UID and start in .signedIn(uid:). " +
                           "Spec source: AuthCoordinator.uiTestInitialState(env:) maps isMockSignedIn → .signedIn(uid: mockUid).")
    }

    func test_init_testModeMockSignedIn_withoutUid_defaultsToHardcodedTestUid_perSchema5() {
        let coordinator = AuthCoordinator(env: testModeEnv(signedIn: true, mockUid: nil))

        XCTAssertEqual(coordinator.state, .signedIn(uid: "uitest-mock-uid"),
                       "CLAUDE.md §5: when isMockSignedIn is true but no mockUid env is provided, " +
                           "the documented fallback 'uitest-mock-uid' applies. " +
                           "Spec source: AuthCoordinator.uiTestInitialState(env:) line " +
                           "`let uid = env.mockUid() ?? \"uitest-mock-uid\"`.")
    }

    func test_init_testModeMockSignedOut_setsStateToSignedOut_perSchema5() {
        let coordinator = AuthCoordinator(env: testModeEnv(signedOut: true))

        XCTAssertEqual(coordinator.state, .signedOut,
                       "CLAUDE.md §5.1: 'If Auth.auth().currentUser is nil → render Welcome'; " +
                           "UI-test mode mirrors this via isMockSignedOut → .signedOut.")
    }

    func test_init_testModeNeitherSignedInNorOut_defaultsToSignedOut_perSchema5() {
        let coordinator = AuthCoordinator(env: testModeEnv(signedIn: false, signedOut: false))

        XCTAssertEqual(coordinator.state, .signedOut,
                       "CLAUDE.md §5.1: the default UI-test branch when neither --mock-signed-in nor --mock-signed-out " +
                           "is present matches the production cold-launch path with no currentUser — .signedOut. " +
                           "Spec source: AuthCoordinator.uiTestInitialState(env:) trailing `return .signedOut`.")
    }

    func test_init_testMode_isDeletingAccount_startsFalse_perSchema5() {
        let coordinator = AuthCoordinator(env: testModeEnv(signedOut: true))

        XCTAssertFalse(coordinator.isDeletingAccount,
                       "CLAUDE.md §5: AuthCoordinator.isDeletingAccount must start false; only set true mid-deleteAccount() " +
                           "between the entry guard and the defer-reset. Spec source: AuthCoordinator stored property declaration.")
    }

    func test_displayName_testMode_returnsMockDisplayName() {
        let coordinator = AuthCoordinator(env: testModeEnv(signedIn: true, mockUid: "u", mockDisplayName: "Alice"))

        XCTAssertEqual(coordinator.displayName, "Alice",
                       "CLAUDE.md §5.2: 'displayName (from Google account)' — in UI-test mode, AuthCoordinator.displayName " +
                           "returns CALORIEST_MOCK_DISPLAY_NAME so UI tests can assert the Profile identity card. " +
                           "Spec source: AuthCoordinator.displayName test-mode branch.")
    }

    func test_displayName_testMode_returnsNilWhenMockDisplayNameNotSet() {
        let coordinator = AuthCoordinator(env: testModeEnv(signedIn: true, mockUid: "u", mockDisplayName: nil))

        XCTAssertNil(coordinator.displayName,
                     "CLAUDE.md §5.2: displayName is `displayName: string?` per §6 schema — when CALORIEST_MOCK_DISPLAY_NAME " +
                         "is absent, the test-mode displayName must be nil (matching the production path where " +
                         "Auth.auth().currentUser?.displayName is nil for a user without a Google display-name).")
    }

    func test_signInWithGoogle_testMode_flipsStateToSignedInWithMockUid_perSchema5_2() async throws {
        let coordinator = AuthCoordinator(env: testModeEnv(signedOut: true, mockUid: "bob-uid"))
        XCTAssertEqual(coordinator.state, .signedOut, "Pre-condition: coordinator starts signed-out")

        try await coordinator.signInWithGoogle()

        XCTAssertEqual(coordinator.state, .signedIn(uid: "bob-uid"),
                       "CLAUDE.md §5.2: 'Tap CTA → real Google OAuth (the prototype mocks this with goNext())'. " +
                           "UI-test mode short-circuits the OAuth flow and flips state directly to " +
                           ".signedIn(uid: mockUid) so UI tests can assert the post-sign-in branch swap. " +
                           "Spec source: AuthCoordinator.signInWithGoogle() test-mode branch.")
    }

    func test_signInWithGoogle_testMode_defaultsToHardcodedUidWhenMockUidNotSet() async throws {
        let coordinator = AuthCoordinator(env: testModeEnv(signedOut: true, mockUid: nil))

        try await coordinator.signInWithGoogle()

        XCTAssertEqual(coordinator.state, .signedIn(uid: "uitest-mock-uid"),
                       "CLAUDE.md §5.2: signInWithGoogle test-mode fallback when mockUid is nil is the same " +
                           "'uitest-mock-uid' literal used by init's uiTestInitialState — single source of truth " +
                           "for the test-mode uid. Spec source: AuthCoordinator.signInWithGoogle test-mode line.")
    }

    func test_signOut_testMode_flipsStateToSignedOut_perSchema5_6() async throws {
        let coordinator = AuthCoordinator(env: testModeEnv(signedIn: true, mockUid: "alice-uid"))
        XCTAssertEqual(coordinator.state, .signedIn(uid: "alice-uid"), "Pre-condition: coordinator starts signed-in")

        try await coordinator.signOut()

        XCTAssertEqual(coordinator.state, .signedOut,
                       "CLAUDE.md §5.6: the in-memory AuthState flip to .signedOut is step 3 of the sign-out sequence; " +
                           "UI-test mode skips Firebase teardown (steps 2/4/5) and exercises only the state flip. " +
                           "Spec source: AuthCoordinator.signOut() test-mode branch → flipToSignedOutAwaitingTransition().")
    }

    func test_deleteAccount_testMode_flipsStateToSignedOut_perSchema5() async throws {
        let coordinator = AuthCoordinator(env: testModeEnv(signedIn: true, mockUid: "carol-uid"))

        try await coordinator.deleteAccount()

        XCTAssertEqual(coordinator.state, .signedOut,
                       "CLAUDE.md §5: deleteAccount terminates in the same .signedOut state as signOut. " +
                           "Spec source: AuthCoordinator.deleteAccount() test-mode branch → " +
                           "flipToSignedOutAwaitingTransition().")
    }

    func test_deleteAccount_testMode_resetsIsDeletingAccountAfterCompletion() async throws {
        let coordinator = AuthCoordinator(env: testModeEnv(signedIn: true, mockUid: "u"))

        try await coordinator.deleteAccount()

        XCTAssertFalse(coordinator.isDeletingAccount,
                       "CLAUDE.md §5: isDeletingAccount must reset to false after deleteAccount() completes. " +
                           "Spec source: `defer { isDeletingAccount = false }` in deleteAccount() body — " +
                           "the defer fires whether the await resumes normally or via thrown error.")
    }

    func test_authStateEquality_signedInWithDifferentUids_areNotEqual_perSchema5_1() {
        XCTAssertNotEqual(AuthState.signedIn(uid: "alice"), AuthState.signedIn(uid: "bob"),
                          "CLAUDE.md §5.1: 'listen to users/{uid}' — AuthState equality must distinguish uids so the " +
                              "Firestore listener tear-down/re-attach fires on uid swap. Spec source: AuthState " +
                              "is Equatable with associated value comparison (default synthesis).")
        XCTAssertEqual(AuthState.signedIn(uid: "alice"), AuthState.signedIn(uid: "alice"),
                       "AuthState.signedIn equality is structural — same uid means equal.")
    }
}
