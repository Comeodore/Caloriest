import CaloriestShared
import XCTest

final class ProfileSmokeTests: MockSignedInUITest {

    override var mockUid: String {
        "uitest-profile-smoke-uid"
    }

    override var mockUsername: String {
        "uitest_profile"
    }

    override var mockDisplayName: String {
        "UITest Profile User"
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
            profile.displayNameVisible(containing: mockDisplayName),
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
