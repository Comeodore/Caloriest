import XCTest
@testable import Caloriest

@MainActor
final class DailyTargetMaintenanceKcalTests: BaseTestCase {

    func test_maintenanceKcal_male80kg_180cm_age30_moderate_returns2760_expectedFromSpec() {
        let inputs = DailyTarget.Inputs(
            sex: .male,
            weightKg: 80,
            heightCm: 180,
            age: 30,
            activity: .moderate,
            goal: .maintain,
            deficitPct: nil
        )
        XCTAssertEqual(
            DailyTarget.maintenanceKcal(inputs),
            2760,
            "Mifflin-St Jeor male (caloriest-bmr-math §1 worked table): 10×80+6.25×180−5×30+5 = 1780.0. " +
                "TDEE = 1780.0×1.55 (moderate multiplier, §2) = 2759.0. " +
                "maintenanceKcal = round(2759.0/10)×10 = round(275.9)×10 = 2760, NO deficit applied. " +
                "Catches: a deficit accidentally applied (would yield <2760), wrong activity multiplier, " +
                "or a rounding-to-nearest-10 error."
        )
    }

    func test_maintenanceKcal_female60kg_165cm_age30_sedentary_returns1580_expectedFromSpec() {
        let inputs = DailyTarget.Inputs(
            sex: .female,
            weightKg: 60,
            heightCm: 165,
            age: 30,
            activity: .sedentary,
            goal: .lose,
            deficitPct: -0.20
        )
        XCTAssertEqual(
            DailyTarget.maintenanceKcal(inputs),
            1580,
            "Mifflin-St Jeor female (caloriest-bmr-math §1 worked table): 10×60+6.25×165−5×30−161 = 1320.25. " +
                "TDEE = 1320.25×1.2 (sedentary multiplier, §2) = 1584.3. " +
                "maintenanceKcal = round(1584.3/10)×10 = round(158.43)×10 = 1580. " +
                "The goal is .lose with a −0.20 deficitPct on the SAME Inputs, yet maintenanceKcal must ignore " +
                "goal/deficitPct entirely — it is a pure BMR→TDEE→round(÷10)×10 pipeline. " +
                "Catches: maintenanceKcal accidentally threading deficitPct/goal through PaceKcal like DailyTarget.kcal does."
        )
    }

    func test_maintenanceKcal_ignoresGoalAndDeficitPct_sameAsMaintainInputs_expectedFromSpec() {
        let base = (sex: Sex.male, weightKg: 75.0, heightCm: 178.0, age: 28, activity: ActivityLevel.active)
        let maintainInputs = DailyTarget.Inputs(
            sex: base.sex, weightKg: base.weightKg, heightCm: base.heightCm,
            age: base.age, activity: base.activity, goal: .maintain, deficitPct: nil
        )
        let loseInputs = DailyTarget.Inputs(
            sex: base.sex, weightKg: base.weightKg, heightCm: base.heightCm,
            age: base.age, activity: base.activity, goal: .lose, deficitPct: -0.20
        )
        let gainInputs = DailyTarget.Inputs(
            sex: base.sex, weightKg: base.weightKg, heightCm: base.heightCm,
            age: base.age, activity: base.activity, goal: .gain, deficitPct: 0.15
        )
        XCTAssertEqual(
            DailyTarget.maintenanceKcal(maintainInputs),
            DailyTarget.maintenanceKcal(loseInputs),
            "Spec: maintenanceKcal is BMR→TDEE→round(tdee/10)×10 with NO deficit applied — " +
                "changing goal/deficitPct on otherwise-identical Inputs must not move the result. " +
                "Catches maintenanceKcal silently applying PaceKcal.dailyTargetKcal's deficit math."
        )
        XCTAssertEqual(
            DailyTarget.maintenanceKcal(maintainInputs),
            DailyTarget.maintenanceKcal(gainInputs),
            "Same invariant against the gain goal/positive deficitPct."
        )
    }

    func test_maintenanceKcal_isGreaterThanOrEqualTo_loseTargetKcal_forSameInputs_expectedFromSpec() {
        let inputs = DailyTarget.Inputs(
            sex: .male,
            weightKg: 90,
            heightCm: 185,
            age: 35,
            activity: .light,
            goal: .lose,
            deficitPct: -0.15
        )
        let maintenance = DailyTarget.maintenanceKcal(inputs)
        let loseTarget = DailyTarget.kcal(inputs)
        XCTAssertGreaterThanOrEqual(
            maintenance, loseTarget,
            "Spec: DailyTarget.kcal applies a lose deficit (tdee×(1−paceFraction)) then floors; " +
                "DailyTarget.maintenanceKcal applies no deficit. For the same Inputs, the undiscounted " +
                "maintenance figure must be ≥ the deficit-discounted daily target " +
                "(floor clamping can only narrow the gap, never invert it). " +
                "Catches maintenanceKcal accidentally reusing the deficit-applying code path."
        )
    }

    func test_maintenanceKcal_fromWhatIsBurned_isRoundedToTheNearestTen() {
        XCTAssertEqual(DailyTarget.maintenanceKcal(tdee: 2801), 2800)
        XCTAssertEqual(DailyTarget.maintenanceKcal(tdee: 2224), 2220)
        XCTAssertEqual(DailyTarget.maintenanceKcal(tdee: 1943), 1940)
        XCTAssertEqual(DailyTarget.maintenanceKcal(tdee: 1626), 1630)
        XCTAssertEqual(DailyTarget.maintenanceKcal(tdee: 2805), 2810, "half goes up, as in the daily target")
    }

    func test_maintenanceKcal_resultIsMultipleOf10_expectedFromSpec() {
        let inputs = DailyTarget.Inputs(
            sex: .preferNotToSay,
            weightKg: 68,
            heightCm: 172,
            age: 41,
            activity: .veryActive,
            goal: .maintain,
            deficitPct: nil
        )
        let result = DailyTarget.maintenanceKcal(inputs)
        XCTAssertEqual(
            result % 10, 0,
            "Spec: 'round(tdee/10)×10' always yields a multiple of 10. " +
                "Catches a rounding implementation that skips the ×10 re-scale step."
        )
    }
}
