import CaloriestShared
import XCTest
@testable import Caloriest

@MainActor
final class OnboardingRouterTests: BaseTestCase {

    func test_init_defaultPath_isUsernameStep() {
        let router = OnboardingRouter()
        XCTAssertEqual(router.currentStep, .username,
                       "CLAUDE.md §5.3: onboarding path begins at username (step 1/6)")
    }

    func test_goNext_fromUsername_advancesToAbout() {
        let router = OnboardingRouter()
        router.goNext(from: .username, goal: nil)
        XCTAssertEqual(router.currentStep, .about,
                       "CLAUDE.md §5.3: goNext from username advances to about (step 2/6)")
    }

    func test_goBack_fromAbout_returnsTrueAndPopsToUsername() {
        let router = OnboardingRouter()
        router.goNext(from: .username, goal: nil)
        XCTAssertEqual(router.currentStep, .about)
        let result = router.goBack(currentGoal: nil)
        XCTAssertTrue(result,
                      "CLAUDE.md §5.3: goBack() from a non-root step returns true (pop succeeded)")
        XCTAssertEqual(router.currentStep, .username,
                       "CLAUDE.md §5.3: after goBack from about the current step reverts to username")
    }

    func test_goNext_fromGoalMaintain_skipsTargetWeightGoesToReveal_perSchema5_3() {
        let router = OnboardingRouter()
        router.goNext(from: .username, goal: nil)
        router.goNext(from: .about, goal: nil)
        router.goNext(from: .body, goal: nil)
        router.goNext(from: .activity, goal: nil)
        router.goNext(from: .goal, goal: .maintain)

        XCTAssertEqual(router.currentStep, .reveal,
                       "CLAUDE.md §5.3: 'Goal == maintain skips Pace' — goNext from goal with maintain goes to reveal, not targetWeight")
    }

    func test_goNext_fromGoalLose_goesToTargetWeight_perSchema5_3() {
        let router = OnboardingRouter()
        router.goNext(from: .goal, goal: .lose)

        XCTAssertEqual(router.currentStep, .targetWeight,
                       "CLAUDE.md §5.3: goal != maintain → goNext from goal goes to targetWeight (Pace step)")
    }

    func test_goNext_fromGoalGain_goesToTargetWeight_perSchema5_3() {
        let router = OnboardingRouter()
        router.goNext(from: .goal, goal: .gain)

        XCTAssertEqual(router.currentStep, .targetWeight,
                       "CLAUDE.md §5.3: goal != maintain → goNext from goal goes to targetWeight")
    }

    func test_goBack_fromReveal_withMaintainGoal_goesToGoal_perSchema5_3() {
        let router = OnboardingRouter()
        router.goNext(from: .username, goal: nil)
        router.goNext(from: .about, goal: nil)
        router.goNext(from: .body, goal: nil)
        router.goNext(from: .activity, goal: nil)
        router.goNext(from: .goal, goal: .maintain)

        XCTAssertEqual(router.currentStep, .reveal)

        _ = router.goBack(currentGoal: .maintain)

        XCTAssertEqual(router.currentStep, .goal,
                       "CLAUDE.md §5.3: 'goBack() from Reveal with Goal=maintain lands on Goal' — " +
                           "maintain skipped Pace both forward AND backward")
    }

    func test_goBack_fromReveal_withLoseGoal_goesToTargetWeight_perSchema5_3() {
        let router = OnboardingRouter()
        router.goNext(from: .goal, goal: .lose)
        router.goNext(from: .targetWeight, goal: .lose)

        XCTAssertEqual(router.currentStep, .reveal)

        _ = router.goBack(currentGoal: .lose)

        XCTAssertEqual(router.currentStep, .targetWeight,
                       "CLAUDE.md §5.3: goBack from Reveal with goal=lose goes to targetWeight (Pace step), not goal")
    }

    func test_stepCounterIndex_allCases_matchSpec_perSchema5_3() {
        XCTAssertEqual(OnboardingStep.username.counterIndex, 1,
                       "CLAUDE.md §5.3: 'username (1/6)'")
        XCTAssertEqual(OnboardingStep.about.counterIndex, 2,
                       "CLAUDE.md §5.3: 'about (2/6)'")
        XCTAssertEqual(OnboardingStep.body.counterIndex, 3,
                       "CLAUDE.md §5.3: 'body (3/6)'")
        XCTAssertEqual(OnboardingStep.activity.counterIndex, 4,
                       "CLAUDE.md §5.3: 'activity (4/6)'")
        XCTAssertEqual(OnboardingStep.goal.counterIndex, 5,
                       "CLAUDE.md §5.3: 'goal (5/6)'")
        XCTAssertEqual(OnboardingStep.targetWeight.counterIndex, 6,
                       "CLAUDE.md §5.3: 'pace (6/6)' — targetWeight is the Pace step in OnboardingStep enum")
        XCTAssertNil(OnboardingStep.reveal.counterIndex,
                     "CLAUDE.md §5.3: 'Welcome and Reveal uncounted' — reveal has no counter index")
    }

    func test_countedStepCount_is6_perSchema5_3() {
        XCTAssertEqual(OnboardingStep.countedStepCount, 6,
                       "CLAUDE.md §5.3: '6 are counted (username / about / body / activity / goal / pace)'")
    }

    func test_goBack_fromUsernameRoot_returnsFalse_perSchema5_3() {
        let router = OnboardingRouter()
        XCTAssertEqual(router.currentStep, .username)
        let result = router.goBack(currentGoal: nil)
        XCTAssertFalse(result,
                       "CLAUDE.md §5.3: 'On Username (the first counted step) only, the back chevron signs out' — " +
                           "goBack returns false to signal the caller must sign out")
    }
}
