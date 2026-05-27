@testable import Caloriest
import CaloriestShared
import XCTest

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
        let base = 10.0 * 80 + 6.25 * 180 - 5.0 * 30
        let expected = base + 5.0
        let actual = BMR.mifflinStJeor(sex: .male, kg: 80, cm: 180, age: 30)
        XCTAssertEqual(actual, expected, accuracy: 0.001)
    }

    func test_mifflinStJeor_femaleConstant_isNegative161_matchesMifflin1990() {
        let base = 10.0 * 60 + 6.25 * 165 - 5.0 * 30
        let expected = base - 161.0
        let actual = BMR.mifflinStJeor(sex: .female, kg: 60, cm: 165, age: 30)
        XCTAssertEqual(actual, expected, accuracy: 0.001)
    }

    func test_mifflinStJeor_preferNotToSayConstant_isNegative78_midpointOf5AndNeg161() {
        let midpoint = (5.0 + (-161.0)) / 2.0
        XCTAssertEqual(midpoint, -78.0, accuracy: 0.001)
        let base = 10.0 * 70 + 6.25 * 170 - 5.0 * 30
        let expected = base + midpoint
        let actual = BMR.mifflinStJeor(sex: .preferNotToSay, kg: 70, cm: 170, age: 30)
        XCTAssertEqual(actual, expected, accuracy: 0.001)
    }
}
