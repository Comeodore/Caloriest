import XCTest
@testable import Caloriest

@MainActor
final class SignOutTests: BaseTestCase {

    func test_unsentChanges_holdBackSigningOut() async {
        let auth = AuthCoordinator(changesRemain: { true })
        let before = auth.state

        do {
            try await auth.signOut()
            XCTFail("The changes would be lost without a warning")
        } catch AuthError.unsentChanges {
            XCTAssertEqual(auth.state, before)
        } catch {
            XCTFail("Unexpected \(error)")
        }
    }
}
