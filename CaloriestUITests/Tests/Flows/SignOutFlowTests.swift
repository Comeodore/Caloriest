import CaloriestShared
import XCTest

final class SignOutFlowTests: BaseUITest {

    override var launchArguments: [UITestLaunchArgument] {
        [.uiTesting, .resetState, .disableAnimations, .bypassFirebase, .mockSignedIn, .skipOnboarding]
    }

    override var launchEnvironment: [UITestLaunchEnvironment: String] {
        [
            .mockUid: "uitest-signout-flow-uid",
            .mockUsername: "uitest_signout",
            .mockDisplayName: "UITest SignOut",
            .mockProfileCompleteRaw: "true"
        ]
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
