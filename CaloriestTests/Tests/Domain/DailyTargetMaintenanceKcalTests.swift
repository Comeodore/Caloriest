import XCTest
@testable import Caloriest

@MainActor
final class DailyTargetMaintenanceKcalTests: BaseTestCase {

    func test_maintenanceKcal_female60kg_165cm_age30_sedentary_is1580_whateverTheGoal() {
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
            "Mifflin-St Jeor female: 10×60+6.25×165−5×30−161 = 1320.25. TDEE = 1320.25×1.2 (sedentary multiplier) = " +
                "1584.3. maintenanceKcal = round(1584.3/10)×10 = round(158.43)×10 = 1580. The goal is .lose with a " +
                "−0.20 deficitPct on the SAME Inputs, yet maintenanceKcal must ignore goal/deficitPct entirely — it " +
                "is a pure BMR→TDEE→round(÷10)×10 pipeline. Catches: maintenanceKcal accidentally threading " +
                "deficitPct/goal through PaceKcal like DailyTarget.kcal does."
        )
    }

    func test_maintenanceKcal_fromWhatIsBurned_isRoundedToTheNearestTen() {
        XCTAssertEqual(DailyTarget.maintenanceKcal(tdee: 2801), 2800)
        XCTAssertEqual(DailyTarget.maintenanceKcal(tdee: 2224), 2220)
        XCTAssertEqual(DailyTarget.maintenanceKcal(tdee: 1943), 1940)
        XCTAssertEqual(DailyTarget.maintenanceKcal(tdee: 1626), 1630)
        XCTAssertEqual(DailyTarget.maintenanceKcal(tdee: 2805), 2810, "half goes up, as in the daily target")
    }
}
