import CaloriestShared
import XCTest

final class SearchToPortionFlowTests: MockSignedInUITest {

    override var mockUid: String {
        "uitest-flow-searchportion-uid"
    }

    override var mockUsername: String {
        "uitest_flow_searchportion"
    }

    override var mockDisplayName: String {
        "UITest Search Portion"
    }

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixture, .mockFoodSearchResults]
    }

    func test_searchToPortionToDiary_remoteHit_appearsInDiaryBreakfast_perSchema7_2_4() {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be visible before starting the flow per CLAUDE.md §7.2"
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

        search.assertResultRowVisible("Mock Apple")

        let portion = search.tapResultRow("Mock Apple")
        assertHittable(
            portion.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Portion picker must be visible after tapping a search result per CLAUDE.md §7.2.4"
        )

        portion
            .tapPlus()
            .tapPlus()

        softAssertTrue(
            portion.livePreviewIsVisible,
            message: "Live preview must be visible per CLAUDE.md §7.2.4"
        )

        let caloriesAfter = portion.tapAdd()

        assertHittable(
            caloriesAfter.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Sheet must dismiss back to Calories after committing per CLAUDE.md §7.2.4"
        )
        assertHidden(
            sheet.rootElement,
            timeout: Wait.defaultTimeout,
            message: "AddFoodSheet must be absent after commit per CLAUDE.md §7.2.4"
        )

        let newRow = app.staticTexts.element(
            matching: Predicate.labelContains("Mock Apple").nsPredicate
        )
        assertExists(
            newRow,
            timeout: Wait.longTimeout,
            message: "The logged portion must appear in the Breakfast diary section via UITestDiaryStore write-back per caloriest-add-food-sheet §7"
        )
    }

    func test_searchToPortionToDiary_defaultGrams_appearsInDiaryBreakfast_perSchema7_2_4() {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be visible before starting the flow per CLAUDE.md §7.2"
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
            .enterQuery("banana")
            .submitViaKeyboard()

        assertExists(
            search.element(AccessibilityID.AddFoodSheet.Search.resultsList),
            timeout: Wait.longTimeout,
            message: "Results list must appear after tapping Search per CLAUDE.md §7.2.1"
        )

        let portion = search.tapResultRow("Mock Banana")
        assertHittable(
            portion.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Portion picker must be visible after tapping Mock Banana per CLAUDE.md §7.2.4"
        )

        softAssertTrue(
            portion.addButtonIsHittable,
            message: "Add CTA must be hittable at default grams per CLAUDE.md §7.2.4"
        )

        let caloriesAfter = portion.tapAdd()

        assertHittable(
            caloriesAfter.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Sheet must dismiss to Calories after commit per CLAUDE.md §7.2.4"
        )

        let newRow = app.staticTexts.element(
            matching: Predicate.labelContains("Mock Banana").nsPredicate
        )
        assertExists(
            newRow,
            timeout: Wait.longTimeout,
            message: "The logged portion must appear in the Breakfast diary section per CLAUDE.md §7.2.4"
        )
    }
}
