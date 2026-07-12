import XCTest
@testable import Caloriest

@MainActor
final class AuthCoordinatorTests: BaseTestCase {

    func test_authStateEquality_signedInWithDifferentUids_areNotEqual_perSchema5_1() {
        XCTAssertNotEqual(AuthState.signedIn(uid: "alice"), AuthState.signedIn(uid: "bob"),
                          "CLAUDE.md §5.1: 'listen to users/{uid}' — AuthState equality must distinguish uids so the " +
                              "Firestore listener tear-down/re-attach fires on uid swap. Spec source: AuthState " +
                              "is Equatable with associated value comparison (default synthesis).")
        XCTAssertEqual(AuthState.signedIn(uid: "alice"), AuthState.signedIn(uid: "alice"),
                       "AuthState.signedIn equality is structural — same uid means equal.")
    }
}
