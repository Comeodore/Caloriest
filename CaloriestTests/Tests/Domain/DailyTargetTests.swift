import CaloriestShared
import XCTest
@testable import Caloriest

@MainActor
final class DailyTargetTests: BaseTestCase {

    func test_kcal_male80kg_180cm_age30_moderate_lose10pct_returns2480() {
        let inputs = DailyTarget.Inputs(
            sex: .male,
            weightKg: 80,
            heightCm: 180,
            age: 30,
            activity: .moderate,
            goal: .lose,
            deficitPct: -0.10
        )
        XCTAssertEqual(
            DailyTarget.kcal(inputs),
            2480,
            "Mifflin-St Jeor male: 10×80+6.25×180−5×30+5 = 1780.0. " +
                "TDEE = 1780×1.55 = 2759.0. " +
                "paceFraction = abs(-0.10) = 0.10. " +
                "raw = round(2759×0.90/10)×10 = round(248.31)×10 = 2480. " +
                "floor = max(1500, round(2759×0.6)) = max(1500,1655) = 1655. " +
                "result = max(2480,1655) = 2480. " +
                "Spec: caloriest-bmr-math §1/§2/§3, CLAUDE.md §7.4, Mifflin 1990 PubMed 2305711."
        )
    }

    func test_kcal_female65kg_165cm_age35_moderate_maintain_returns2090() {
        let inputs = DailyTarget.Inputs(
            sex: .female,
            weightKg: 65,
            heightCm: 165,
            age: 35,
            activity: .moderate,
            goal: .maintain,
            deficitPct: nil
        )
        XCTAssertEqual(
            DailyTarget.kcal(inputs),
            2090,
            "Mifflin-St Jeor female: 10×65+6.25×165−5×35−161 = 1345.25. " +
                "TDEE = 1345.25×1.55 = 2085.1375. " +
                "maintain: paceFraction = 0, raw = round(2085.1375/10)×10 = round(208.514)×10 = 2090. " +
                "floor = max(1200, round(2085.1375×0.6)) = max(1200,1251) = 1251. " +
                "result = max(2090,1251) = 2090. " +
                "Spec: caloriest-bmr-math §1/§2/§3, CLAUDE.md §7.4."
        )
    }

    func test_kcal_male55kg_160cm_age50_sedentary_lose20pct_clampedToNhlbiFloor1500() {
        let inputs = DailyTarget.Inputs(
            sex: .male,
            weightKg: 55,
            heightCm: 160,
            age: 50,
            activity: .sedentary,
            goal: .lose,
            deficitPct: -0.20
        )
        XCTAssertEqual(
            DailyTarget.kcal(inputs),
            1500,
            "Mifflin-St Jeor male: 10×55+6.25×160−5×50+5 = 1305.0. " +
                "TDEE = 1305×1.2 = 1566.0. " +
                "paceFraction = abs(-0.20) = 0.20. " +
                "raw = round(1566×0.80/10)×10 = round(125.28)×10 = 1250. " +
                "floor = max(1500, round(1566×0.6)) = max(1500,940) = 1500. " +
                "result = max(1250,1500) = 1500 — NHLBI floor clamps the raw target. " +
                "Spec: caloriest-bmr-math §4 NHLBI NBK2004; CLAUDE.md §7.4 'Safety floor (mandatory)'."
        )
    }

    func test_kcal_preferNotToSay70kg_170cm_age35_active_gain5pct_returns2730() {
        let inputs = DailyTarget.Inputs(
            sex: .preferNotToSay,
            weightKg: 70,
            heightCm: 170,
            age: 35,
            activity: .active,
            goal: .gain,
            deficitPct: 0.05
        )
        XCTAssertEqual(
            DailyTarget.kcal(inputs),
            2730,
            "Mifflin-St Jeor preferNotToSay: 10×70+6.25×170−5×35−78 = 1509.5. " +
                "TDEE = 1509.5×1.725 = 2603.8875. " +
                "paceFraction = abs(0.05) = 0.05. " +
                "raw = round(2603.8875×1.05/10)×10 = round(273.408)×10 = 2730. " +
                "floor = max(1200, round(2603.8875×0.6)) = max(1200,1562) = 1562. " +
                "result = max(2730,1562) = 2730. " +
                "preferNotToSay constant = −78, midpoint of +5 and −161. " +
                "Spec: caloriest-bmr-math §1 'preferNotToSay midpoint'; CLAUDE.md §7.4."
        )
    }

    func test_kcal_absOfDeficitPct_symmetricForLoseGoal_negativeAndPositiveSameResult() {
        let inputsNegative = DailyTarget.Inputs(
            sex: .male, weightKg: 80, heightCm: 175, age: 30,
            activity: .moderate, goal: .lose, deficitPct: -0.15
        )
        let inputsPositive = DailyTarget.Inputs(
            sex: .male, weightKg: 80, heightCm: 175, age: 30,
            activity: .moderate, goal: .lose, deficitPct: 0.15
        )
        XCTAssertEqual(
            DailyTarget.kcal(inputsNegative),
            DailyTarget.kcal(inputsPositive),
            "DailyTarget.Inputs.deficitPct is processed via abs(), so −0.15 and +0.15 must produce " +
                "identical daily-target kcal for the lose goal. " +
                "Spec: DailyTarget.swift 'paceFraction = abs(inputs.deficitPct ?? 0)'; CLAUDE.md §6 " +
                "'deficitPct == ±paceFraction (negative for lose, positive for gain)'."
        )
    }

    func test_kcal_maintainGoal_nilDeficitPctAndZeroDeficitPctProduceSameResult() {
        let inputsNil = DailyTarget.Inputs(
            sex: .female, weightKg: 60, heightCm: 165, age: 30,
            activity: .light, goal: .maintain, deficitPct: nil
        )
        let inputsZero = DailyTarget.Inputs(
            sex: .female, weightKg: 60, heightCm: 165, age: 30,
            activity: .light, goal: .maintain, deficitPct: 0.0
        )
        XCTAssertEqual(
            DailyTarget.kcal(inputsNil),
            DailyTarget.kcal(inputsZero),
            "For maintain goal the pace fraction is irrelevant: paceFraction = abs(nil ?? 0) = 0.0. " +
                "A nil and a zero deficitPct must produce identical targets. " +
                "Spec: DailyTarget.swift 'paceFraction = abs(inputs.deficitPct ?? 0)'; CLAUDE.md §7.4."
        )
    }

    func test_kcal_loseGoal_isLessThan_maintain_forSameProfile() {
        let base = (sex: Sex.male, weightKg: 75.0, heightCm: 175.0, age: 30, activity: ActivityLevel.moderate)
        let lose = DailyTarget.kcal(DailyTarget.Inputs(
            sex: base.sex, weightKg: base.weightKg, heightCm: base.heightCm,
            age: base.age, activity: base.activity, goal: .lose, deficitPct: -0.10
        ))
        let maintain = DailyTarget.kcal(DailyTarget.Inputs(
            sex: base.sex, weightKg: base.weightKg, heightCm: base.heightCm,
            age: base.age, activity: base.activity, goal: .maintain, deficitPct: nil
        ))
        XCTAssertLessThanOrEqual(
            lose, maintain,
            "A lose target must be ≤ the maintain target for the same profile. " +
                "Spec: caloriest-bmr-math §3 'tdee×(1−paceFraction)' for lose. " +
                "Floor may bring a deep deficit back up to the maintain level, hence ≤ not strict <."
        )
    }

    func test_kcal_gainGoal_isGreaterThan_maintain_forSameProfile() {
        let base = (sex: Sex.female, weightKg: 55.0, heightCm: 160.0, age: 25, activity: ActivityLevel.active)
        let gain = DailyTarget.kcal(DailyTarget.Inputs(
            sex: base.sex, weightKg: base.weightKg, heightCm: base.heightCm,
            age: base.age, activity: base.activity, goal: .gain, deficitPct: 0.10
        ))
        let maintain = DailyTarget.kcal(DailyTarget.Inputs(
            sex: base.sex, weightKg: base.weightKg, heightCm: base.heightCm,
            age: base.age, activity: base.activity, goal: .maintain, deficitPct: nil
        ))
        XCTAssertGreaterThan(
            gain, maintain,
            "A gain target must be strictly greater than the maintain target for the same profile. " +
                "Spec: caloriest-bmr-math §3 'tdee×(1+paceFraction)' for gain; gain has no floor filter."
        )
    }

    func test_kcal_resultIsMultipleOf10_losePath() {
        let inputs = DailyTarget.Inputs(
            sex: .male, weightKg: 83, heightCm: 177, age: 32,
            activity: .light, goal: .lose, deficitPct: -0.10
        )
        let result = DailyTarget.kcal(inputs)
        XCTAssertEqual(
            result % 10, 0,
            "Daily target must be rounded to the nearest 10 kcal per the formula " +
                "'round(tdee×(1−pace)/10)×10'. " +
                "Spec: caloriest-bmr-math §3 rounding rule; CLAUDE.md §7.4."
        )
    }

    func test_kcal_resultIsMultipleOf10_gainPath() {
        let inputs = DailyTarget.Inputs(
            sex: .female, weightKg: 58, heightCm: 163, age: 27,
            activity: .veryActive, goal: .gain, deficitPct: 0.05
        )
        let result = DailyTarget.kcal(inputs)
        XCTAssertEqual(
            result % 10, 0,
            "Daily target must be rounded to the nearest 10 kcal per 'round(tdee×(1+pace)/10)×10'. " +
                "Spec: caloriest-bmr-math §3 rounding rule; CLAUDE.md §7.4."
        )
    }

    func test_kcal_male_tdee3500_lose50pct_clampedToTdeeRelativeFloor() {
        let inputs = DailyTarget.Inputs(
            sex: .male,
            weightKg: 110,
            heightCm: 195,
            age: 30,
            activity: .veryActive,
            goal: .lose,
            deficitPct: -0.50
        )
        let result = DailyTarget.kcal(inputs)
        let bmr = BMR.mifflinStJeor(sex: .male, kg: 110, cm: 195, age: 30)
        let tdee = TDEE.tdee(bmr: bmr, activity: .veryActive)
        let expectedFloor = KcalFloor.effective(for: .male, tdee: tdee)
        XCTAssertEqual(
            result, expectedFloor,
            "A 50 % deficit for a high-TDEE male triggers the TDEE-relative floor (0.6×TDEE), " +
                "not the flat NHLBI 1500. " +
                "Spec: caloriest-bmr-math §4 'max(NHLBI, 0.6×TDEE)'; CLAUDE.md §7.4 'tall/athletic edge case'."
        )
    }
}
