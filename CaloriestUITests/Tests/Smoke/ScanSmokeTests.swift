import CaloriestShared
import XCTest

final class ScanSmokeTests: MockSignedInUITest {

    override var mockUid: String {
        "uitest-smoke-scan-uid"
    }

    override var mockUsername: String {
        "uitest_smoke_scan"
    }

    override var mockDisplayName: String {
        "UITest Scan"
    }

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixture, .mockOffSearchResults]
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
