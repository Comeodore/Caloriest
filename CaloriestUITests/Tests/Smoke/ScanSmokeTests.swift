import CaloriestShared
import XCTest

final class ScanSmokeTests: BaseUITest {

    override var launchArguments: [UITestLaunchArgument] {
        [
            .uiTesting, .resetState, .disableAnimations, .bypassFirebase,
            .mockSignedIn, .skipOnboarding, .seedDiaryFixture, .mockOffSearchResults
        ]
    }

    override var launchEnvironment: [UITestLaunchEnvironment: String] {
        [
            .mockUid: "uitest-smoke-scan-uid",
            .mockUsername: "uitest_smoke_scan",
            .mockDisplayName: "UITest Scan",
            .mockProfileCompleteRaw: "true"
        ]
    }

    func test_scanSubScreen_reachableFromSearchChip_perSchema7_2_2() {
        let calories = CaloriesTabScreen(app)
        assertHittable(calories.rootElement, message: "Calories tab must be visible before opening sheet per CLAUDE.md §7.2")

        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen(app)
        assertHittable(sheet.rootElement, timeout: Wait.defaultTimeout, message: "Sheet must be visible per CLAUDE.md §7.2")

        let scan = sheet.searchScreen().tapScanChip()
        softAssertTrue(
            scan.reachable,
            message: "Scan sub-screen must be reachable from the Scan chip. On Simulator DataScanner is unsupported, " +
                "so the .unsupported (or .denied) state must render per CLAUDE.md §7.2.2"
        )
    }
}
