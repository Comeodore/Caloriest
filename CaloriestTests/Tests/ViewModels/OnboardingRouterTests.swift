import XCTest
@testable import Caloriest

@MainActor
final class OnboardingRouterTests: BaseTestCase {

    func test_keepingTheWeight_skipsTheTargetWeight() {
        let router = OnboardingRouter()
        router.goNext(from: .about, goal: nil)
        router.goNext(from: .body, goal: nil)
        router.goNext(from: .activity, goal: nil)
        router.goNext(from: .goal, goal: .maintain)

        XCTAssertEqual(router.currentStep, .reveal,
                       "maintain skips TargetWeight — goNext from goal → reveal")
    }

    func test_backFromReveal_whenKeepingTheWeight_opensTheGoal() {
        let router = OnboardingRouter()
        router.goNext(from: .about, goal: nil)
        router.goNext(from: .body, goal: nil)
        router.goNext(from: .activity, goal: nil)
        router.goNext(from: .goal, goal: .maintain)
        XCTAssertEqual(router.currentStep, .reveal)

        _ = router.goBack(currentGoal: .maintain)

        XCTAssertEqual(router.currentStep, .goal,
                       "goBack from Reveal with maintain lands on Goal (skipped TargetWeight both ways)")
    }
}
