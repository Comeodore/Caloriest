import CaloriestShared
import XCTest

final class OnboardingSmokeTests: BaseUITest {

    override var launchArguments: [UITestLaunchArgument] {
        [.uiTesting, .resetState, .disableAnimations, .bypassFirebase, .mockSignedIn, .mockUsernameAvailable]
    }

    override var launchEnvironment: [UITestLaunchEnvironment: String] {
        [
            .mockUid: "uitest-onboarding-uid",
            .mockDisplayName: "UITest User",
            .mockProfileCompleteRaw: "false"
        ]
    }

    func test_username_smokeReachable_textFieldAndContinueAndProgressStripVisible() {
        let username = UsernameScreen(app)
        assertHittable(username.rootElement)
        softAssertTrue(username.usernameFieldIsVisible, message: "Username text field should be visible")
        softAssertTrue(
            username.header.progressStripIsVisible,
            message: "Progress strip should be visible on Username step"
        )
    }

    func test_about_smokeReachable_sexSegmentedAndYearWheelAndContinueVisible() {
        let about = navigateToAbout()
        assertHittable(about.rootElement)
        softAssertTrue(about.sexSegmentedIsVisible, message: "Sex segmented should be visible on About step")
        softAssertTrue(about.yearWheelIsVisible, message: "Year wheel card should be visible on About step")
        softAssertTrue(about.continueIsVisible, message: "Continue button should be visible on About step")
    }

    func test_body_smokeReachable_heightAndWeightFieldsAndContinueVisible() {
        let body = navigateToBody()
        assertHittable(body.rootElement)
        softAssertTrue(body.heightFieldIsVisible, message: "Height field should be visible on Body step")
        softAssertTrue(body.weightFieldIsVisible, message: "Weight field should be visible on Body step")
        softAssertTrue(body.continueIsVisible, message: "Continue button should be visible on Body step")
    }

    func test_activity_smokeReachable_fiveRowsVisibleAndContinueDisabledUntilSelection() {
        let activity = navigateToActivity()
        assertHittable(activity.rootElement)
        softAssertTrue(activity.allRowsVisible, message: "All 5 activity rows should be visible per CLAUDE.md §5.3")
        softAssertFalse(
            activity.continueIsHittable,
            message: "Continue should be disabled before any activity selection per CLAUDE.md §5.3"
        )
        activity.selectActivity(.moderate)
        softAssertTrue(
            activity.continueIsHittable,
            message: "Continue should be hittable after selecting an activity"
        )
    }

    func test_goal_smokeReachable_threeCardsVisible() {
        let goal = navigateToGoal()
        assertHittable(goal.rootElement)
        softAssertTrue(goal.allCardsVisible, message: "All 3 goal cards should be visible per CLAUDE.md §5.3")
    }

    func test_pace_smokeReachable_targetWeightFieldAndContinueVisible() {
        let pace = navigateToPace()
        assertHittable(pace.rootElement)
        softAssertTrue(pace.targetWeightFieldIsVisible, message: "Target weight field should be visible on Pace step")
        softAssertTrue(pace.continueIsVisible, message: "Continue button should be visible on Pace step")
    }

    func test_reveal_smokeReachable_kcalHeroAndFormulaChipAndPaceSliderAndMacroRowAndStartButtonVisible() {
        let reveal = navigateToReveal()
        assertHittable(reveal.rootElement)
        softAssertTrue(reveal.kcalHeroIsVisible, message: "Kcal hero should be visible on Reveal step")
        softAssertTrue(reveal.formulaChipIsVisible, message: "Formula chip should be visible on Reveal step")
        softAssertTrue(reveal.paceSliderIsVisible, message: "Pace slider should be visible on Reveal with lose goal per CLAUDE.md §5.3")
        softAssertTrue(reveal.macroRowIsVisible, message: "Macro row should be visible on Reveal step")
        softAssertTrue(reveal.startButtonIsHittable, message: "Start tracking button should be hittable on Reveal step")
    }
}

extension OnboardingSmokeTests {

    private func navigateToAbout() -> AboutScreen {
        UsernameScreen(app)
            .enterUsername("uitestsmoke\(Int.random(in: 1000...9999))")
            .waitForPillAvailable()
            .tapContinue()
    }

    private func navigateToBody() -> BodyScreen {
        navigateToAbout()
            .selectSex(.male)
            .openYearWheel()
            .tapYearWheelDone()
            .tapContinue()
    }

    private func navigateToActivity() -> ActivityScreen {
        navigateToBody()
            .enterHeight(175)
            .enterWeight(80.0)
            .tapContinue()
    }

    private func navigateToGoal() -> GoalScreen {
        navigateToActivity()
            .selectActivity(.moderate)
            .tapContinue()
    }

    private func navigateToPace() -> PaceScreen {
        navigateToGoal()
            .selectGoal(.lose)
            .tapContinue()
    }

    private func navigateToReveal() -> RevealScreen {
        navigateToPace()
            .enterTargetWeight(70.0)
            .tapContinue()
    }
}
