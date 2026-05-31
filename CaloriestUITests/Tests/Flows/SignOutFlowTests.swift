import CaloriestShared
import XCTest

final class SignOutFlowTests: MockSignedInUITest {

    override var mockUid: String {
        "uitest-signout-flow-uid"
    }

    override var mockUsername: String {
        "uitest_signout"
    }

    override var mockDisplayName: String {
        "UITest SignOut"
    }

    func test_signOut_confirmTakesUserToWelcome_perSchema5_6() {
        let profile = ProfileScreen(app)
        profile.tapProfileTab()
        assertHittable(profile.rootElement, message: "Profile must be visible before sign-out")

        profile.tapSignOut()
        softAssertTrue(
            profile.signOutAlertIsPresented,
            message: "Sign out confirm alert must appear per CLAUDE.md §5.6 'single-tap with a confirm alert'"
        )

        let welcome = profile.confirmSignOut()
        assertHittable(
            welcome.rootElement,
            timeout: Wait.longTimeout,
            message: "Welcome screen must appear after sign-out confirm per CLAUDE.md §5.6 sequence (flipToSignedOutAwaitingTransition)"
        )
        softAssertTrue(
            welcome.continueButtonIsHittable,
            message: "Welcome continue button must be hittable — user is fully signed out"
        )
    }

    func test_signOut_cancelKeepsUserOnProfile_perSchema5_6() {
        let profile = ProfileScreen(app)
        profile.tapProfileTab()
        assertHittable(profile.rootElement, message: "Profile must be visible before sign-out")

        profile.tapSignOut()
        softAssertTrue(
            profile.signOutAlertIsPresented,
            message: "Sign out confirm alert must appear per CLAUDE.md §5.6 'single-tap with a confirm alert'"
        )

        profile.cancelSignOut()
        softAssertTrue(
            profile.signOutAlertIsAbsent,
            message: "Alert must be dismissed after Cancel"
        )
        assertHittable(
            profile.rootElement,
            message: "Profile must still be visible after cancelling sign-out per CLAUDE.md §5.6"
        )
        softAssertTrue(
            profile.identityCardIsDisplayed,
            message: "Identity card must remain visible — user is still signed in"
        )
    }
}
