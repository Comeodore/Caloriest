import CaloriestShared
import XCTest

final class LiquidUnitFlowTests: MockSignedInUITest {

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixture, .mockFoodSearchResults]
    }

    func test_liquidProduct_portionPickerShowsMilliliters_perIsLiquidSpec() {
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
            message: "Search field must be visible per CLAUDE.md §7.2.1"
        )

        search
            .enterQuery("milk")
            .submitViaKeyboard()

        XCTAssertTrue(
            search.resultsListIsVisible,
            "Results list must appear after search per CLAUDE.md §7.2.1"
        )

        search.assertResultRowVisible("Mock Milk")

        let portion = search.tapResultRow("Mock Milk")
        assertHittable(
            portion.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Portion picker must appear after tapping Mock Milk per CLAUDE.md §7.2.4"
        )

        XCTContext.runActivity(named: "Assert unit label shows 'milliliters' for a liquid product") { _ in
            XCTAssertTrue(
                portion.unitLabelIsVisible,
                "CLAUDE.md §6 + isLiquid spec: the unit label element must be visible on the portion picker " +
                    "for a liquid product (accessibility id: '\(AccessibilityID.AddFoodSheet.Portion.unitLabel)'). " +
                    "Catches: unit label element missing from the portion picker layout"
            )
            XCTAssertEqual(
                portion.unitLabelText,
                "milliliters",
                "CLAUDE.md §6 + isLiquid spec: MacroFormat.unitLong(isLiquid:true) = 'milliliters'. " +
                    "The portion picker unit label must show 'milliliters' for a liquid product (isLiquid=true). " +
                    "Catches: label showing 'grams', 'ml', 'g', or any non-spec string"
            )
        }
    }

    func test_solidProduct_portionPickerShowsGrams_perIsLiquidSpec() {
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
            message: "Search field must be visible per CLAUDE.md §7.2.1"
        )

        search
            .enterQuery("apple")
            .submitViaKeyboard()

        XCTAssertTrue(
            search.resultsListIsVisible,
            "Results list must appear after search per CLAUDE.md §7.2.1"
        )

        search.assertResultRowVisible("Mock Apple")

        let portion = search.tapResultRow("Mock Apple")
        assertHittable(
            portion.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Portion picker must appear after tapping Mock Apple per CLAUDE.md §7.2.4"
        )

        XCTContext.runActivity(named: "Assert unit label shows 'grams' for a solid product") { _ in
            XCTAssertTrue(
                portion.unitLabelIsVisible,
                "CLAUDE.md §6 + isLiquid spec: the unit label element must be visible for a solid product too"
            )
            XCTAssertEqual(
                portion.unitLabelText,
                "grams",
                "CLAUDE.md §6 + isLiquid spec: MacroFormat.unitLong(isLiquid:false) = 'grams'. " +
                    "The portion picker unit label must show 'grams' for a solid product (isLiquid=false). " +
                    "Catches: label showing 'milliliters', 'g', 'ml', or any non-spec string"
            )
        }
    }

    func test_liquidProduct_diarySubtitleShowsMl_afterCommit_perIsLiquidSpec() {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be visible before starting the flow per CLAUDE.md §7.2"
        )

        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        let search = sheet.searchScreen()
        assertHittable(
            search.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Search field must be visible per CLAUDE.md §7.2.1"
        )

        search
            .enterQuery("milk")
            .submitViaKeyboard()

        _ = search.resultsListIsVisible

        let portion = search.tapResultRow("Mock Milk")
        assertHittable(
            portion.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Portion picker must appear per CLAUDE.md §7.2.4"
        )

        let caloriesAfter = portion.tapAdd()
        assertHittable(
            caloriesAfter.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Calories tab must be visible after committing per CLAUDE.md §7.2.4"
        )

        XCTContext.runActivity(named: "Assert diary subtitle contains 'ml' for committed liquid entry") { _ in
            let mealScreen = MealSectionScreen(meal: .breakfast)
            softAssertTrue(
                mealScreen.diaryRowIsVisible(named: "Mock Milk", timeout: Wait.longTimeout),
                message: "Mock Milk diary row must appear in Breakfast after commit via UITestDiaryStore write-back"
            )
            softAssertTrue(
                mealScreen.diaryRowSubtitleIsVisible("MockBrand · 100 ml", timeout: Wait.defaultTimeout),
                message: "CLAUDE.md §7.1 + isLiquid spec: diary row subtitle for a liquid entry must show " +
                    "'brand · {grams} ml' (not 'g'). " +
                    "Spec: 'brand · {grams} g' pattern with unit from MacroFormat.unitShort(isLiquid:true)='ml'. " +
                    "Catches: subtitle showing 'MockBrand · 100 g' instead of 'MockBrand · 100 ml'"
            )
        }
    }
}
