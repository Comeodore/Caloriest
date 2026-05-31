import CaloriestShared
import XCTest
@testable import Caloriest

@MainActor
final class RevealMetricsTests: BaseTestCase {

    private func loseExample() -> RevealMetrics {
        RevealMetrics(
            goal: .lose,
            tdee: 2759.0,
            sex: .male,
            activity: .moderate,
            paceFraction: 0.15,
            dailyKcal: 2350,
            pacePerWeekKgDerived: PaceKcal.pacePerWeekKg(fraction: 0.15, tdee: 2759.0),
            currentKg: 80.0,
            targetKg: 75.0,
            macroSplit: .default
        )
    }

    func test_displayedKcal_loseExample_returnsDailyKcal() {
        XCTAssertEqual(loseExample().displayedKcal, 2350,
                       "displayedKcal = dailyKcal. Spec: CLAUDE.md §7.4 daily-target rounding " +
                           "round(tdee × (1 − 0.15) / 10) × 10 = round(2759 × 0.85 / 10) × 10 = 2350.")
    }

    func test_displayedKcal_nilDailyKcal_returnsZero() {
        let metrics = RevealMetrics(
            goal: .lose, tdee: nil, sex: nil, activity: nil, paceFraction: 0.15,
            dailyKcal: nil, pacePerWeekKgDerived: nil, currentKg: nil, targetKg: nil,
            macroSplit: .default
        )
        XCTAssertEqual(metrics.displayedKcal, 0)
    }

    func test_floorKcal_loseExample_returnsTdeeRelativeFloor1655() {
        XCTAssertEqual(loseExample().floorKcal, 1655,
                       "Effective floor = max(NHLBI male 1500, round(0.6 × 2759)) = max(1500, 1655) = 1655. " +
                           "Spec: caloriest-bmr-math §4 KcalFloor.effective; CLAUDE.md §7.4.")
    }

    func test_summaryDailyKcal_loseExample_returns409() {
        XCTAssertEqual(loseExample().summaryDailyKcal, 409,
                       "summaryDailyKcal = |displayedKcal − round(tdee)| = |2350 − 2759| = 409. " +
                           "Spec: CLAUDE.md §5.3 Pace summary daily delta.")
    }

    func test_weeks_loseExample_returns13() {
        XCTAssertEqual(loseExample().weeks, 13,
                       "weeks = max(1, round(|80 − 75| / pacePerWeekKg)); " +
                           "pacePerWeekKg = 0.15 × 2759 × 7 / 7700 ≈ 0.37623; round(5 / 0.37623) = round(13.289) = 13. " +
                           "Spec: caloriest-onboarding-flow §6, Wishnofsky-7700; CLAUDE.md §5.3.")
    }

    func test_weeks_missingTargetKg_returns1() {
        let metrics = RevealMetrics(
            goal: .lose, tdee: 2759.0, sex: .male, activity: .moderate, paceFraction: 0.15,
            dailyKcal: 2350, pacePerWeekKgDerived: 0.37623, currentKg: 80.0, targetKg: nil,
            macroSplit: .default
        )
        XCTAssertEqual(metrics.weeks, 1)
    }

    func test_macros_loseExample_matchesDefaultSplit() {
        let macros = loseExample().macros
        XCTAssertEqual(macros.protein, 176.25, accuracy: 0.01,
                       "protein = 2350 × 0.30 / 4 = 176.25. Spec: caloriest-bmr-math §5; CLAUDE.md §7.4 macro split.")
        XCTAssertEqual(macros.fat, 78.3333, accuracy: 0.01,
                       "fat = 2350 × 0.30 / 9 ≈ 78.333. Spec: caloriest-bmr-math §5.")
        XCTAssertEqual(macros.carbs, 235.0, accuracy: 0.01,
                       "carbs = 2350 × 0.40 / 4 = 235.0. Spec: caloriest-bmr-math §5.")
    }

    func test_directionSign_lose_returnsMinus() {
        XCTAssertEqual(loseExample().directionSign, "−",
                       "Lose shows a minus prefix on the daily delta. Spec: CLAUDE.md §5.3 '~−N kcal/day'.")
    }

    func test_paceFractionPercentString_loseExample_returns15Percent() {
        XCTAssertEqual(loseExample().paceFractionPercentString, "15%",
                       "0.15 fraction renders as 15%. Spec: caloriest-onboarding-flow §6.1 dot labels.")
    }

    func test_paceCardHeader_lose_returnsCalorieDeficit() {
        XCTAssertEqual(loseExample().paceCardHeader, "CALORIE DEFICIT",
                       "Spec: caloriest-onboarding-flow §6.1 'CALORIE DEFICIT for lose / CALORIE SURPLUS for gain'.")
    }

    func test_showsPaceCard_lose_returnsTrue() {
        XCTAssertTrue(loseExample().showsPaceCard)
    }

    func test_showsPaceCard_maintain_returnsFalse() {
        let metrics = RevealMetrics(
            goal: .maintain, tdee: 2000.0, sex: .male, activity: .moderate, paceFraction: 0,
            dailyKcal: 2000, pacePerWeekKgDerived: nil, currentKg: 80.0, targetKg: nil,
            macroSplit: .default
        )
        XCTAssertFalse(metrics.showsPaceCard,
                       "Maintain skips the Pace card. Spec: CLAUDE.md §5.3 'maintain skips Pace'.")
    }

    func test_formulaCopy_lose_includesPace() {
        XCTAssertEqual(loseExample().formulaCopy, "Mifflin–St Jeor × your activity × your pace")
    }

    func test_activityLabel_moderate_returnsModerate() {
        XCTAssertEqual(loseExample().activityLabel, "moderate")
    }
}
