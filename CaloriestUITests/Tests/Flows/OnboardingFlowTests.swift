import CaloriestShared
import XCTest

final class OnboardingFlowTests: BaseUITest {

    override var launchArguments: [UITestLaunchArgument] {
        [.uiTesting, .resetState, .disableAnimations, .bypassFirebase, .mockSignedIn, .mockUsernameAvailable]
    }

    override var launchEnvironment: [UITestLaunchEnvironment: String] {
        [
            .mockUid: "uitest-flow-uid",
            .mockDisplayName: "UITest Flow User",
            .mockProfileCompleteRaw: "false"
        ]
    }

    func test_onboarding_loseFlow_endsOnCaloriesTab_perSchema5_3_5_4() {
        let calories = UsernameScreen(app)
            .enterUsername("uitestflow1")
            .waitForPillAvailable()
            .tapContinue()
            .selectSex(.male)
            .openYearWheel()
            .tapYearWheelDone()
            .tapContinue()
            .enterHeight(175)
            .enterWeight(80.0)
            .tapContinue()
            .selectActivity(.moderate)
            .tapContinue()
            .selectGoal(.lose)
            .tapContinue()
            .enterTargetWeight(70.0)
            .tapContinue()
            .tapStartTracking()

        assertHittable(
            calories.rootElement,
            timeout: Wait.longTimeout,
            message: "Calories tab must be visible after Start tracking per CLAUDE.md §5.3 §5.4"
        )
        softAssertTrue(
            calories.heroIsDisplayed,
            message: "Hero card must be visible on Calories tab per CLAUDE.md §7.1"
        )
        softAssertTrue(
            calories.revealRootIsAbsent,
            message: "Reveal screen must not be in hierarchy after onboarding commit per CLAUDE.md §5.4"
        )
        softAssertTrue(
            calories.undoToastIsAbsent,
            message: "Undo toast must be absent on fresh onboarding completion per CLAUDE.md §7.1"
        )
    }

    func test_onboarding_maintainSkipsPaceForwardAndBackward_perSchema5_3() {
        let goal = UsernameScreen(app)
            .enterUsername("uitestflow2")
            .waitForPillAvailable()
            .tapContinue()
            .selectSex(.female)
            .openYearWheel()
            .tapYearWheelDone()
            .tapContinue()
            .enterHeight(165)
            .enterWeight(65.0)
            .tapContinue()
            .selectActivity(.moderate)
            .tapContinue()

        let reveal = goal
            .selectGoal(.maintain)
            .tapContinueToReveal()

        assertHittable(
            reveal.rootElement,
            timeout: Wait.longTimeout,
            message: "Reveal must appear directly after maintain goal per CLAUDE.md §5.3 'maintain skips Pace'"
        )

        let pace = PaceScreen(app)
        softAssertTrue(
            pace.rootIsAbsent,
            message: "Pace screen must NOT be in hierarchy when goal is maintain per CLAUDE.md §5.3"
        )

        let goalAfterBack = reveal.tapBackToGoal()

        assertHittable(
            goalAfterBack.rootElement,
            timeout: Wait.longTimeout,
            message: "Back from Reveal with maintain must return to Goal per CLAUDE.md §5.3 router.goBack"
        )
        softAssertTrue(
            PaceScreen(app).rootIsAbsent,
            message: "Pace screen must remain absent after back-navigation from Reveal with maintain per CLAUDE.md §5.3"
        )
    }

    func test_onboarding_gainFlow_endsOnCaloriesTab_perSchema5_3() {
        let calories = UsernameScreen(app)
            .enterUsername("uitestflow3")
            .waitForPillAvailable()
            .tapContinue()
            .selectSex(.male)
            .openYearWheel()
            .tapYearWheelDone()
            .tapContinue()
            .enterHeight(180)
            .enterWeight(70.0)
            .tapContinue()
            .selectActivity(.moderate)
            .tapContinue()
            .selectGoal(.gain)
            .tapContinue()
            .enterTargetWeight(75.0)
            .tapContinue()
            .tapStartTracking()

        assertHittable(
            calories.rootElement,
            timeout: Wait.longTimeout,
            message: "Calories tab must be visible after gain-goal onboarding per CLAUDE.md §5.3 §5.4"
        )
        softAssertTrue(
            calories.heroIsDisplayed,
            message: "Hero card must be visible on Calories tab per CLAUDE.md §7.1"
        )
        softAssertTrue(
            calories.revealRootIsAbsent,
            message: "Reveal screen must not be in hierarchy after onboarding commit per CLAUDE.md §5.4"
        )
        softAssertTrue(
            calories.undoToastIsAbsent,
            message: "Undo toast must be absent on fresh onboarding completion per CLAUDE.md §7.1"
        )
    }
}
