import CaloriestShared
import XCTest

final class ProfileSmokeTests: BaseUITest {

    private static let mockDisplayName = "UITest Profile User"

    override var launchArguments: [UITestLaunchArgument] {
        [.uiTesting, .resetState, .disableAnimations, .bypassFirebase, .mockSignedIn, .skipOnboarding]
    }

    override var launchEnvironment: [UITestLaunchEnvironment: String] {
        [
            .mockUid: "uitest-profile-smoke-uid",
            .mockUsername: "uitest_profile",
            .mockDisplayName: Self.mockDisplayName,
            .mockProfileCompleteRaw: "true"
        ]
    }

    func test_profile_isDisplayed_whenMockSignedIn_perSchema7_3() {
        let profile = ProfileScreen(app)
        profile.tapProfileTab()
        assertHittable(profile.rootElement, message: "Profile view must be visible per CLAUDE.md §7.3")
        softAssertTrue(
            profile.identityCardIsDisplayed,
            message: "Identity card must be visible per CLAUDE.md §7.3 (avatar + name + @username)"
        )
        softAssertTrue(
            profile.displayNameVisible(containing: Self.mockDisplayName),
            message: "Display name must match injected CALORIEST_MOCK_DISPLAY_NAME per skill §3.1"
        )
    }

    func test_profile_appearanceSegmentedHittable() {
        let profile = ProfileScreen(app)
        profile.tapProfileTab()
        assertHittable(profile.rootElement, message: "Profile view must be visible")
        softAssertTrue(
            profile.appearanceLightIsHittable,
            message: "Light appearance button must be hittable per CLAUDE.md §7.3"
        )
        softAssertTrue(
            profile.appearanceDarkIsHittable,
            message: "Dark appearance button must be hittable per CLAUDE.md §7.3"
        )
    }
}
