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
            "Mifflin-St Jeor male: 10×80+6.25×180−5×30+5 = 1780.0. TDEE = 1780×1.55 = 2759.0. paceFraction = " +
                "abs(-0.10) = 0.10. raw = round(2759×0.90/10)×10 = round(248.31)×10 = 2480. floor = max(1500, " +
                "round(2759×0.6)) = max(1500,1655) = 1655. result = max(2480,1655) = 2480. Source: Mifflin 1990 " +
                "(PubMed 2305711)."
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
            "Mifflin-St Jeor female: 10×65+6.25×165−5×35−161 = 1345.25. TDEE = 1345.25×1.55 = 2085.1375. maintain: " +
                "paceFraction = 0, raw = round(2085.1375/10)×10 = round(208.514)×10 = 2090. floor = max(1200, " +
                "round(2085.1375×0.6)) = max(1200,1251) = 1251. result = max(2090,1251) = 2090."
        )
    }

    func test_kcal_male55kg_160cm_age50_sedentary_lose20pct_isRaisedToTheFloorOf1500() {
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
            "Mifflin-St Jeor male: 10×55+6.25×160−5×50+5 = 1305.0. TDEE = 1305×1.2 = 1566.0. paceFraction = " +
                "abs(-0.20) = 0.20. raw = round(1566×0.80/10)×10 = round(125.28)×10 = 1250. floor = max(1500, " +
                "round(1566×0.6)) = max(1500,940) = 1500. result = max(1250,1500) = 1500 — NHLBI floor clamps the " +
                "raw target. The safety floor is mandatory (NHLBI NBK2004)."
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
            "Mifflin-St Jeor preferNotToSay: 10×70+6.25×170−5×35−78 = 1509.5. TDEE = 1509.5×1.725 = 2603.8875. " +
                "paceFraction = abs(0.05) = 0.05. raw = round(2603.8875×1.05/10)×10 = round(273.408)×10 = 2730. " +
                "floor = max(1200, round(2603.8875×0.6)) = max(1200,1562) = 1562. result = max(2730,1562) = 2730. " +
                "preferNotToSay constant = −78, midpoint of +5 and −161."
        )
    }
}
