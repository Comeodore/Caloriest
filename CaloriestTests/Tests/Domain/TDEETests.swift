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
}
