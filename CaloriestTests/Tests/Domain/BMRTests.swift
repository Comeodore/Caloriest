import CaloriestShared
import XCTest
@testable import Caloriest

@MainActor
final class BMRTests: BaseTestCase {

    func test_mifflinStJeor_male80kg_180cm_age30_returns1780() {
        let bmr = BMR.mifflinStJeor(sex: .male, kg: 80, cm: 180, age: 30)
        XCTAssertEqual(bmr, 1780.0, accuracy: 0.5)
    }

    func test_mifflinStJeor_male70kg_175cm_age25_returns1673_75() {
        let bmr = BMR.mifflinStJeor(sex: .male, kg: 70, cm: 175, age: 25)
        XCTAssertEqual(bmr, 1673.75, accuracy: 0.5)
    }

    func test_mifflinStJeor_female60kg_165cm_age30_returns1320_25() {
        let bmr = BMR.mifflinStJeor(sex: .female, kg: 60, cm: 165, age: 30)
        XCTAssertEqual(bmr, 1320.25, accuracy: 0.5)
    }

    func test_mifflinStJeor_female75kg_170cm_age40_returns1451_5() {
        let bmr = BMR.mifflinStJeor(sex: .female, kg: 75, cm: 170, age: 40)
        XCTAssertEqual(bmr, 1451.5, accuracy: 0.5)
    }

    func test_mifflinStJeor_preferNotToSay70kg_170cm_age30_returns1534_5() {
        let bmr = BMR.mifflinStJeor(sex: .preferNotToSay, kg: 70, cm: 170, age: 30)
        XCTAssertEqual(bmr, 1534.5, accuracy: 0.5)
    }

    func test_mifflinStJeor_preferNotToSay_isMidpointOfMaleAndFemale() {
        let male = BMR.mifflinStJeor(sex: .male, kg: 70, cm: 170, age: 30)
        let female = BMR.mifflinStJeor(sex: .female, kg: 70, cm: 170, age: 30)
        let pnts = BMR.mifflinStJeor(sex: .preferNotToSay, kg: 70, cm: 170, age: 30)
        XCTAssertEqual(pnts, (male + female) / 2.0, accuracy: 0.001)
    }

    func test_mifflinStJeor_maleHeavier_yieldsHigherBMR_thanLighter() {
        let heavier = BMR.mifflinStJeor(sex: .male, kg: 90, cm: 175, age: 30)
        let lighter = BMR.mifflinStJeor(sex: .male, kg: 70, cm: 175, age: 30)
        XCTAssertGreaterThan(heavier, lighter)
    }

    func test_mifflinStJeor_maleTaller_yieldsHigherBMR_thanShorter() {
        let taller = BMR.mifflinStJeor(sex: .male, kg: 80, cm: 185, age: 30)
        let shorter = BMR.mifflinStJeor(sex: .male, kg: 80, cm: 165, age: 30)
        XCTAssertGreaterThan(taller, shorter)
    }

    func test_mifflinStJeor_maleYounger_yieldsHigherBMR_thanOlder() {
        let younger = BMR.mifflinStJeor(sex: .male, kg: 80, cm: 175, age: 25)
        let older = BMR.mifflinStJeor(sex: .male, kg: 80, cm: 175, age: 40)
        XCTAssertGreaterThan(younger, older)
    }

    func test_mifflinStJeor_maleConstant_isPositiveFive_matchesMifflin1990() {
        let actual = BMR.mifflinStJeor(sex: .male, kg: 80, cm: 180, age: 30)
        XCTAssertEqual(actual, 1780.0, accuracy: 0.001,
                       "Mifflin-St Jeor male: 10×80 + 6.25×180 − 5×30 + 5 = 800 + 1125 − 150 + 5 = 1780.0. " +
                           "Male constant is +5 per Mifflin et al 1990 (PubMed 2305711). " +
                           "Spec source: caloriest-bmr-math §1 worked-examples table; CLAUDE.md §7.4.")
        let female = BMR.mifflinStJeor(sex: .female, kg: 80, cm: 180, age: 30)
        XCTAssertEqual(actual - female, 166.0, accuracy: 0.001,
                       "Mifflin 1990 male−female constant difference: (+5) − (−161) = 166. " +
                           "This difference is independent of the shared base terms and verifies both constants at once. " +
                           "Spec source: Mifflin et al 1990 (PubMed 2305711); CLAUDE.md §7.4.")
    }

    func test_mifflinStJeor_femaleConstant_isNegative161_matchesMifflin1990() {
        let actual = BMR.mifflinStJeor(sex: .female, kg: 60, cm: 165, age: 30)
        XCTAssertEqual(actual, 1320.25, accuracy: 0.001,
                       "Mifflin-St Jeor female: 10×60 + 6.25×165 − 5×30 − 161 = 600 + 1031.25 − 150 − 161 = 1320.25. " +
                           "Female constant is −161 per Mifflin et al 1990 (PubMed 2305711). " +
                           "Spec source: caloriest-bmr-math §1 worked-examples table; CLAUDE.md §7.4.")
        let male = BMR.mifflinStJeor(sex: .male, kg: 60, cm: 165, age: 30)
        XCTAssertEqual(male - actual, 166.0, accuracy: 0.001,
                       "Mifflin 1990: male constant +5, female constant −161; difference = 166. " +
                           "Asserting the difference independently of any base-term reconstruction.")
    }

    func test_mifflinStJeor_preferNotToSayConstant_isNegative78_midpointOf5AndNeg161() {
        let actual = BMR.mifflinStJeor(sex: .preferNotToSay, kg: 70, cm: 170, age: 30)
        XCTAssertEqual(actual, 1534.5, accuracy: 0.001,
                       "Mifflin-St Jeor preferNotToSay: 10×70 + 6.25×170 − 5×30 − 78 = 700 + 1062.5 − 150 − 78 = 1534.5. " +
                           "preferNotToSay constant is −78, the midpoint of +5 and −161: (5 + (−161)) / 2 = −78. " +
                           "Spec source: caloriest-bmr-math §1 'midpoint of male and female — per prototype data.js'; CLAUDE.md §7.4.")
        let male = BMR.mifflinStJeor(sex: .male, kg: 70, cm: 170, age: 30)
        let female = BMR.mifflinStJeor(sex: .female, kg: 70, cm: 170, age: 30)
        XCTAssertEqual(actual, (male + female) / 2.0, accuracy: 0.001,
                       "preferNotToSay is the arithmetic midpoint of male and female results for the same inputs. " +
                           "Verified independently: male−female offset = 166, so midpoint offset from female = +83; " +
                           "from male = −83. Spec source: caloriest-bmr-math §1 formula comment.")
    }
}
