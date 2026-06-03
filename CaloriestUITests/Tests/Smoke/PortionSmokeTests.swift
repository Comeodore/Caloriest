import CaloriestShared
import XCTest

final class PortionSmokeTests: MockSignedInUITest {

    override var mockUid: String {
        "uitest-smoke-portion-uid"
    }

    override var mockUsername: String {
        "uitest_smoke_portion"
    }

    override var mockDisplayName: String {
        "UITest Portion"
    }

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixture, .mockFoodSearchResults]
    }

    private func openPortionForMockApple() -> PortionScreen {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be visible before opening AddFood sheet per CLAUDE.md §7.2"
        )
        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(
            sheet.rootElement,
            timeout: Wait.defaultTimeout,
            message: "AddFoodSheet must be visible per CLAUDE.md §7.2"
        )

        let search = sheet.searchScreen()
        assertHittable(
            search.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Search field must be visible — Search is the default landing per CLAUDE.md §7.2"
        )

        search
            .enterQuery("apple")
            .submitViaKeyboard()

        assertExists(
            search.element(AccessibilityID.AddFoodSheet.Search.resultsList),
            timeout: Wait.longTimeout,
            message: "Results list must appear after tapping Search per CLAUDE.md §7.2.1"
        )

        return search.tapResultRow("Mock Apple")
    }

    func test_portionScreen_reachable_afterTappingSearchResult_perSchema7_2_4() {
        let portion = openPortionForMockApple()
        assertHittable(
            portion.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Portion picker grams field must be visible after tapping a search result per CLAUDE.md §7.2.4"
        )
        softAssertTrue(
            portion.gramsFieldIsVisible,
            message: "Grams input must be visible on the portion picker per CLAUDE.md §7.2.4"
        )
    }

    func test_portionScreen_livePreview_visible_perSchema7_2_4() {
        let portion = openPortionForMockApple()
        assertHittable(
            portion.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Portion picker must be reachable per CLAUDE.md §7.2.4"
        )
        softAssertTrue(
            portion.livePreviewIsVisible,
            message: "Live preview card must be visible on portion picker per CLAUDE.md §7.2.4"
        )
    }

    func test_portionScreen_addCTA_hittable_perSchema7_2_4() {
        let portion = openPortionForMockApple()
        assertHittable(
            portion.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Portion picker must be reachable per CLAUDE.md §7.2.4"
        )
        softAssertTrue(
            portion.addButtonIsHittable,
            message: "Add to Meal CTA must be hittable on the portion picker per CLAUDE.md §7.2.4"
        )
    }

    func test_scanSubScreen_onSimulator_showsUnsupportedState_perSchema7_2_2() {
        let calories = CaloriesTabScreen()
        assertHittable(calories.rootElement, message: "Calories tab must be visible per CLAUDE.md §7.2")

        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(sheet.rootElement, timeout: Wait.defaultTimeout, message: "Sheet must be visible per CLAUDE.md §7.2")

        let scan = sheet.searchScreen().tapScanChip()
        softAssertTrue(
            scan.unsupportedStateIsVisible,
            message: "DataScannerViewController.isSupported == false on Simulator — unsupported state must render per CLAUDE.md §7.2.2"
        )
    }
}
