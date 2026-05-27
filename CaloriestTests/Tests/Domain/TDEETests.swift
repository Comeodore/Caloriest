@testable import Caloriest
import CaloriestShared
import XCTest

@MainActor
final class TDEETests: BaseTestCase {

    func test_tdee_sedentary_matchesPublishedMultiplier_1_2() {
        let bmr = 1780.0
        let tdee = TDEE.tdee(bmr: bmr, activity: .sedentary)
        XCTAssertEqual(tdee, bmr * 1.2, accuracy: 0.01)
    }

    func test_tdee_light_matchesPublishedMultiplier_1_375() {
        let bmr = 1780.0
        let tdee = TDEE.tdee(bmr: bmr, activity: .light)
        XCTAssertEqual(tdee, bmr * 1.375, accuracy: 0.01)
    }

    func test_tdee_moderate_matchesPublishedMultiplier_1_55() {
        let bmr = 1780.0
        let tdee = TDEE.tdee(bmr: bmr, activity: .moderate)
        XCTAssertEqual(tdee, bmr * 1.55, accuracy: 0.01)
    }

    func test_tdee_active_matchesPublishedMultiplier_1_725() {
        let bmr = 1780.0
        let tdee = TDEE.tdee(bmr: bmr, activity: .active)
        XCTAssertEqual(tdee, bmr * 1.725, accuracy: 0.01)
    }

    func test_tdee_veryActive_matchesPublishedMultiplier_1_9() {
        let bmr = 1780.0
        let tdee = TDEE.tdee(bmr: bmr, activity: .veryActive)
        XCTAssertEqual(tdee, bmr * 1.9, accuracy: 0.01)
    }

    func test_tdee_isMonotonicWithActivity_sedentaryLowest_veryActiveHighest() {
        let bmr = 1780.0
        let sedentary = TDEE.tdee(bmr: bmr, activity: .sedentary)
        let light = TDEE.tdee(bmr: bmr, activity: .light)
        let moderate = TDEE.tdee(bmr: bmr, activity: .moderate)
        let active = TDEE.tdee(bmr: bmr, activity: .active)
        let veryActive = TDEE.tdee(bmr: bmr, activity: .veryActive)
        XCTAssertLessThan(sedentary, light)
        XCTAssertLessThan(light, moderate)
        XCTAssertLessThan(moderate, active)
        XCTAssertLessThan(active, veryActive)
    }

    func test_activityMultiplier_sedentary_returns1_2() {
        XCTAssertEqual(ActivityLevel.sedentary.multiplier, 1.2, accuracy: 0.001)
    }

    func test_activityMultiplier_light_returns1_375() {
        XCTAssertEqual(ActivityLevel.light.multiplier, 1.375, accuracy: 0.001)
    }

    func test_activityMultiplier_moderate_returns1_55() {
        XCTAssertEqual(ActivityLevel.moderate.multiplier, 1.55, accuracy: 0.001)
    }

    func test_activityMultiplier_active_returns1_725() {
        XCTAssertEqual(ActivityLevel.active.multiplier, 1.725, accuracy: 0.001)
    }

    func test_activityMultiplier_veryActive_returns1_9() {
        XCTAssertEqual(ActivityLevel.veryActive.multiplier, 1.9, accuracy: 0.001)
    }

    func test_tdee_concreteExample_male80kg180cm30yr_moderate_returns2759() {
        let bmr = BMR.mifflinStJeor(sex: .male, kg: 80, cm: 180, age: 30)
        let tdee = TDEE.tdee(bmr: bmr, activity: .moderate)
        XCTAssertEqual(tdee, 1780.0 * 1.55, accuracy: 1.0)
    }
}
