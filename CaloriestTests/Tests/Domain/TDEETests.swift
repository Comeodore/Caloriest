import CaloriestShared
import XCTest
@testable import Caloriest

@MainActor
final class TDEETests: BaseTestCase {

    func test_tdee_sedentary_matchesPublishedMultiplier_1_2() {
        let tdee = TDEE.tdee(bmr: 1780.0, activity: .sedentary)
        XCTAssertEqual(tdee, 2136.0, accuracy: 0.01,
                       "TDEE = BMR × activity multiplier (caloriest-bmr-math §2). " +
                           "Sedentary multiplier = 1.2 (prototype ACT map). " +
                           "1780.0 × 1.2 = 2136.0 (hand-computed). " +
                           "Spec source: caloriest-bmr-math §2 table.")
    }

    func test_tdee_light_matchesPublishedMultiplier_1_375() {
        let tdee = TDEE.tdee(bmr: 1780.0, activity: .light)
        XCTAssertEqual(tdee, 2447.5, accuracy: 0.01,
                       "TDEE = BMR × activity multiplier (caloriest-bmr-math §2). " +
                           "Light multiplier = 1.375 (prototype ACT map). " +
                           "1780.0 × 1.375 = 2447.5 (hand-computed). " +
                           "Spec source: caloriest-bmr-math §2 table.")
    }

    func test_tdee_moderate_matchesPublishedMultiplier_1_55() {
        let tdee = TDEE.tdee(bmr: 1780.0, activity: .moderate)
        XCTAssertEqual(tdee, 2759.0, accuracy: 0.01,
                       "TDEE = BMR × activity multiplier (caloriest-bmr-math §2). " +
                           "Moderate multiplier = 1.55 (prototype ACT map). " +
                           "1780.0 × 1.55 = 2759.0 (hand-computed). " +
                           "Spec source: caloriest-bmr-math §2 table.")
    }

    func test_tdee_active_matchesPublishedMultiplier_1_725() {
        let tdee = TDEE.tdee(bmr: 1780.0, activity: .active)
        XCTAssertEqual(tdee, 3070.5, accuracy: 0.01,
                       "TDEE = BMR × activity multiplier (caloriest-bmr-math §2). " +
                           "Active multiplier = 1.725 (prototype ACT map). " +
                           "1780.0 × 1.725 = 3070.5 (hand-computed). " +
                           "Spec source: caloriest-bmr-math §2 table.")
    }

    func test_tdee_veryActive_matchesPublishedMultiplier_1_9() {
        let tdee = TDEE.tdee(bmr: 1780.0, activity: .veryActive)
        XCTAssertEqual(tdee, 3382.0, accuracy: 0.01,
                       "TDEE = BMR × activity multiplier (caloriest-bmr-math §2). " +
                           "Very active multiplier = 1.9 (prototype ACT map). " +
                           "1780.0 × 1.9 = 3382.0 (hand-computed). " +
                           "Spec source: caloriest-bmr-math §2 table.")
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
        let tdee = TDEE.tdee(bmr: 1780.0, activity: .moderate)
        XCTAssertEqual(tdee, 2759.0, accuracy: 1.0,
                       "Worked example from caloriest-bmr-math §1 + §2: " +
                           "BMR(male, 80 kg, 180 cm, 30 yr) = 10×80 + 6.25×180 − 5×30 + 5 = 1780.0. " +
                           "TDEE = 1780.0 × 1.55 (moderate) = 2759.0. " +
                           "Spec sources: Mifflin et al 1990 (PubMed 2305711); caloriest-bmr-math §1 worked-examples table.")
    }
}
