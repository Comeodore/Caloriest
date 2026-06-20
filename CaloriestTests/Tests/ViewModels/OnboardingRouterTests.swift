import CaloriestShared
import XCTest
@testable import Caloriest

@MainActor
final class OnboardingRouterTests: BaseTestCase {

    func test_init_defaultPath_startsAtAbout_perSchema5_3() {
        let router = OnboardingRouter()
        XCTAssertEqual(router.currentStep, .about,
                       "CLAUDE.md §5.3: onboarding begins at About (1/5); username removed 2026-06-20")
    }

    func test_init_path_containsOnlyAbout_perSchema5_3() {
        let router = OnboardingRouter()
        XCTAssertEqual(router.path, [.about],
                       "CLAUDE.md §5.3: initial path is [.about]; catches inserting a username step")
    }

    func test_goNext_fromAbout_advancesToBody_perSchema5_3() {
        let router = OnboardingRouter()
        router.goNext(from: .about, goal: nil)
        XCTAssertEqual(router.currentStep, .body,
                       "CLAUDE.md §5.3: goNext from About → Body (step 2/5)")
    }

    func test_goNext_fromBody_advancesToActivity_perSchema5_3() {
        let router = OnboardingRouter()
        router.goNext(from: .about, goal: nil)
        router.goNext(from: .body, goal: nil)
        XCTAssertEqual(router.currentStep, .activity,
                       "CLAUDE.md §5.3: goNext from Body → Activity (step 3/5)")
    }

    func test_goBack_fromBody_returnsTrueAndPopsToAbout_perSchema5_3() {
        let router = OnboardingRouter()
        router.goNext(from: .about, goal: nil)
        XCTAssertEqual(router.currentStep, .body)
        let result = router.goBack(currentGoal: nil)
        XCTAssertTrue(result,
                      "CLAUDE.md §5.3: goBack() from a non-root step returns true (pop succeeded)")
        XCTAssertEqual(router.currentStep, .about,
                       "CLAUDE.md §5.3: goBack from Body reverts to About")
    }

    func test_goNext_fromGoalMaintain_skipsTargetWeightGoesToReveal_perSchema5_3() {
        let router = OnboardingRouter()
        router.goNext(from: .about, goal: nil)
        router.goNext(from: .body, goal: nil)
        router.goNext(from: .activity, goal: nil)
        router.goNext(from: .goal, goal: .maintain)

        XCTAssertEqual(router.currentStep, .reveal,
                       "CLAUDE.md §5.3: maintain skips TargetWeight — goNext from goal → reveal")
    }

    func test_goNext_fromGoalLose_goesToTargetWeight_perSchema5_3() {
        let router = OnboardingRouter()
        router.goNext(from: .goal, goal: .lose)

        XCTAssertEqual(router.currentStep, .targetWeight,
                       "CLAUDE.md §5.3: goal != maintain → goNext from goal → targetWeight")
    }

    func test_goNext_fromGoalGain_goesToTargetWeight_perSchema5_3() {
        let router = OnboardingRouter()
        router.goNext(from: .goal, goal: .gain)

        XCTAssertEqual(router.currentStep, .targetWeight,
                       "CLAUDE.md §5.3: goal != maintain → goNext from goal → targetWeight")
    }

    func test_goBack_fromReveal_withMaintainGoal_goesToGoal_perSchema5_3() {
        let router = OnboardingRouter()
        router.goNext(from: .about, goal: nil)
        router.goNext(from: .body, goal: nil)
        router.goNext(from: .activity, goal: nil)
        router.goNext(from: .goal, goal: .maintain)
        XCTAssertEqual(router.currentStep, .reveal)

        _ = router.goBack(currentGoal: .maintain)

        XCTAssertEqual(router.currentStep, .goal,
                       "CLAUDE.md §5.3: goBack from Reveal with maintain lands on Goal (skipped TargetWeight both ways)")
    }

    func test_goBack_fromReveal_withLoseGoal_goesToTargetWeight_perSchema5_3() {
        let router = OnboardingRouter()
        router.goNext(from: .goal, goal: .lose)
        router.goNext(from: .targetWeight, goal: .lose)
        XCTAssertEqual(router.currentStep, .reveal)

        _ = router.goBack(currentGoal: .lose)

        XCTAssertEqual(router.currentStep, .targetWeight,
                       "CLAUDE.md §5.3: goBack from Reveal with lose → targetWeight, not goal")
    }

    func test_stepCounterIndex_allCases_matchSpec_perSchema5_3() {
        XCTAssertEqual(OnboardingStep.about.counterIndex, 1,
                       "CLAUDE.md §5.3: about = 1/5")
        XCTAssertEqual(OnboardingStep.body.counterIndex, 2,
                       "CLAUDE.md §5.3: body = 2/5")
        XCTAssertEqual(OnboardingStep.activity.counterIndex, 3,
                       "CLAUDE.md §5.3: activity = 3/5")
        XCTAssertEqual(OnboardingStep.goal.counterIndex, 4,
                       "CLAUDE.md §5.3: goal = 4/5")
        XCTAssertEqual(OnboardingStep.targetWeight.counterIndex, 5,
                       "CLAUDE.md §5.3: targetWeight = 5/5")
        XCTAssertNil(OnboardingStep.reveal.counterIndex,
                     "CLAUDE.md §5.3: reveal is uncounted (Welcome and Reveal are not counted)")
    }

    func test_countedStepCount_is5_perSchema5_3() {
        XCTAssertEqual(OnboardingStep.countedStepCount, 5,
                       "CLAUDE.md §5.3: 5 counted steps (about/body/activity/goal/targetWeight); catches returning 6")
    }

    func test_goBack_fromAboutRoot_returnsFalse_perSchema5_3() {
        let router = OnboardingRouter()
        XCTAssertEqual(router.currentStep, .about)
        let result = router.goBack(currentGoal: nil)
        XCTAssertFalse(result,
                       "CLAUDE.md §5.3: goBack from About (root) → false; caller signs out; catches returning true")
    }

    func test_reset_restoresPathToAbout_perSchema5_3() {
        let router = OnboardingRouter()
        router.goNext(from: .about, goal: nil)
        router.goNext(from: .body, goal: nil)
        XCTAssertEqual(router.currentStep, .activity)
        router.reset()
        XCTAssertEqual(router.path, [.about],
                       "CLAUDE.md §5.3: reset() returns path to [.about]; catches reset returning to empty path or old username step")
    }
}
