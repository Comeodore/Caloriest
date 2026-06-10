import CaloriestShared
import XCTest

final class GeminiSuggestionLoadingSmokeTests: MockSignedInUITest {

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixture, .mockFoodSearchResults, .disableAnimations]
    }

    override var extraEnvironment: [UITestLaunchEnvironment: String] {
        [
            .mockAIState: "loaded",
            .mockAIDelayMs: "2500"
        ]
    }

    func test_aiSuggestion_loading_skeletonVisibleAndReassuranceTextAppearsAfterDelay_perSchema7_2_1() {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be reachable via mock-signed-in path per CLAUDE.md §7.2"
        )

        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(
            sheet.rootElement,
            timeout: Wait.defaultTimeout,
            message: "AddFoodSheet must present per CLAUDE.md §7.2"
        )

        let search = sheet.searchScreen()
        search.enterQuery("burger").submitViaKeyboard()

        softAssertTrue(
            search.aiLoadingContainerIsVisible,
            message: "aiLoading skeleton container must be visible in .loading state per CLAUDE.md §7.2.1 'in .loading shows a blurred shimmer skeleton'"
        )

        search.assertAIMessageVisible()

        logger.step("Attach screenshot for ai-loading state with reassurance text") { activity in
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = "ai-loading"
            attachment.lifetime = .keepAlways
            activity.add(attachment)
        }

        search.assertAIResultCardVisible()
    }
}

final class GeminiSuggestionLoadedSmokeTests: MockSignedInUITest {

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixture, .mockFoodSearchResults]
    }

    override var extraEnvironment: [UITestLaunchEnvironment: String] {
        [.mockAIState: "loaded"]
    }

    func test_aiSuggestion_loaded_cardAndTKListVisible_perSchema7_2_1() {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be reachable via mock-signed-in path per CLAUDE.md §7.2"
        )

        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(
            sheet.rootElement,
            timeout: Wait.defaultTimeout,
            message: "AddFoodSheet must present per CLAUDE.md §7.2"
        )

        let search = sheet.searchScreen()
        search.enterQuery("burger").submitViaKeyboard()

        search.assertAIResultCardVisible()
        softAssertTrue(
            search.resultsListIsVisible,
            message: "TK search results list must be visible below the AI card per CLAUDE.md §7.2.1"
        )

        logger.step("Attach screenshot for ai-loaded state") { activity in
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = "ai-loaded"
            attachment.lifetime = .keepAlways
            activity.add(attachment)
        }
    }

    func test_aiSuggestion_loaded_tapCard_reachesPortionScreen_perSchema7_2_1() {
        let calories = CaloriesTabScreen()
        assertHittable(calories.rootElement, message: "Calories tab must be reachable per CLAUDE.md §7.2")

        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(sheet.rootElement, timeout: Wait.defaultTimeout, message: "Sheet must present per CLAUDE.md §7.2")

        let search = sheet.searchScreen()
        search.enterQuery("burger").submitViaKeyboard()
        search.assertAIResultCardVisible()

        let portion = search.tapAIResultCard()
        assertHittable(
            portion.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Portion screen must be reachable by tapping the AI result card per CLAUDE.md §7.2.1 + §7.2.4"
        )
    }
}

final class GeminiSuggestionNotFoundSmokeTests: MockSignedInUITest {

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixture, .mockFoodSearchResults]
    }

    override var extraEnvironment: [UITestLaunchEnvironment: String] {
        [.mockAIState: "notfound"]
    }

    func test_aiSuggestion_notFound_messageVisible_TKListVisible_perSchema7_2_1() {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be reachable per CLAUDE.md §7.2"
        )

        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(
            sheet.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Sheet must present per CLAUDE.md §7.2"
        )

        let search = sheet.searchScreen()
        search.enterQuery("xyzzy").submitViaKeyboard()

        search.assertAIMessageVisible()
        softAssertTrue(
            search.resultsListIsVisible,
            message: "TK search list must still be visible when AI returns notFound per CLAUDE.md §7.2.1"
        )
        softAssertTrue(
            search.aiResultCardIsAbsent,
            message: "AI result card must NOT be visible when AI returns notFound"
        )

        logger.step("Attach screenshot for ai-notfound state") { activity in
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = "ai-notfound"
            attachment.lifetime = .keepAlways
            activity.add(attachment)
        }
    }
}

final class GeminiSuggestionRateLimitedSmokeTests: MockSignedInUITest {

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixture, .mockFoodSearchResults]
    }

    override var extraEnvironment: [UITestLaunchEnvironment: String] {
        [.mockAIState: "ratelimited"]
    }

    func test_aiSuggestion_rateLimited_messageVisible_perSchema7_2_1() {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be reachable per CLAUDE.md §7.2"
        )

        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(
            sheet.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Sheet must present per CLAUDE.md §7.2"
        )

        let search = sheet.searchScreen()
        search.enterQuery("burger").submitViaKeyboard()

        search.assertAIMessageVisible()
        softAssertTrue(
            search.aiResultCardIsAbsent,
            message: "AI result card must NOT be visible when AI is rate-limited"
        )

        logger.step("Attach screenshot for ai-ratelimited state") { activity in
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = "ai-ratelimited"
            attachment.lifetime = .keepAlways
            activity.add(attachment)
        }
    }
}

final class GeminiSuggestionErrorSmokeTests: MockSignedInUITest {

    override var extraArguments: [UITestLaunchArgument] {
        [.seedDiaryFixture, .mockFoodSearchResults]
    }

    override var extraEnvironment: [UITestLaunchEnvironment: String] {
        [.mockAIState: "error"]
    }

    func test_aiSuggestion_error_messageVisible_perSchema7_2_1() {
        let calories = CaloriesTabScreen()
        assertHittable(
            calories.rootElement,
            message: "Calories tab must be reachable per CLAUDE.md §7.2"
        )

        calories.tapAdd(to: .breakfast)

        let sheet = AddFoodSheetScreen()
        assertHittable(
            sheet.rootElement,
            timeout: Wait.defaultTimeout,
            message: "Sheet must present per CLAUDE.md §7.2"
        )

        let search = sheet.searchScreen()
        search.enterQuery("burger").submitViaKeyboard()

        search.assertAIMessageVisible()
        softAssertTrue(
            search.aiResultCardIsAbsent,
            message: "AI result card must NOT be visible on a proxy error state"
        )

        logger.step("Attach screenshot for ai-error state") { activity in
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = "ai-error"
            attachment.lifetime = .keepAlways
            activity.add(attachment)
        }
    }
}
