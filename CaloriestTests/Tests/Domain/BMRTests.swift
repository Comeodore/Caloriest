import XCTest
@testable import Caloriest

@MainActor
final class BMRTests: BaseTestCase {

    func test_mifflinStJeor_male70kg_175cm_age25_returns1673_75() {
        let bmr = BMR.mifflinStJeor(sex: .male, kg: 70, cm: 175, age: 25)
        assertKcalEqual(bmr, 1673.75)
    }

    func test_mifflinStJeor_female75kg_170cm_age40_returns1451_5() {
        let bmr = BMR.mifflinStJeor(sex: .female, kg: 75, cm: 170, age: 40)
        assertKcalEqual(bmr, 1451.5)
    }

    func test_mifflinStJeor_preferNotToSay_isHalfwayBetweenMaleAndFemale() {
        let actual = BMR.mifflinStJeor(sex: .preferNotToSay, kg: 70, cm: 170, age: 30)
        XCTAssertEqual(actual, 1534.5, accuracy: 0.001,
                       "Mifflin-St Jeor preferNotToSay: 10×70 + 6.25×170 − 5×30 − 78 = 700 + 1062.5 − 150 − 78 = " +
                           "1534.5. preferNotToSay constant is −78, the midpoint of +5 and −161: (5 + (−161)) / 2 = " +
                           "−78.")
        let male = BMR.mifflinStJeor(sex: .male, kg: 70, cm: 170, age: 30)
        let female = BMR.mifflinStJeor(sex: .female, kg: 70, cm: 170, age: 30)
        XCTAssertEqual(actual, (male + female) / 2.0, accuracy: 0.001,
                       "preferNotToSay is the arithmetic midpoint of male and female results for the same inputs. " +
                           "Verified independently: male−female offset = 166, so midpoint offset from female = +83; " +
                           "from male = −83.")
    }
}
