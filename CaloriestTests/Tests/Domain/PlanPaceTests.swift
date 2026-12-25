import XCTest
@testable import Caloriest

@MainActor
final class PlanPaceTests: BaseTestCase {

    private func makeDraft(
        heightCm: Double,
        currentKg: Double,
        activity: ActivityLevel,
        targetKg: Double,
        pace: Double,
        age: Int = 56
    ) throws -> OnboardingDraftViewModel {
        let draft = OnboardingDraftViewModel()
        draft.sex = .male
        draft.dateOfBirth = try TestDates.dateOfBirth(age: age)
        draft.heightCm = heightCm
        draft.currentKg = currentKg
        draft.activity = activity
        draft.goal = .lose
        draft.targetKg = targetKg
        draft.paceFraction = pace
        return draft
    }

    func test_forecast_losing6kg_at2380of2797() throws {
        let forecast = try XCTUnwrap(PlanForecast(dailyKcal: 2380, tdee: 2797.75, currentKg: 84, targetKg: 78))

        XCTAssertEqual(forecast.kgPerWeek, -0.3798, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(forecast.weeksToTarget), 15.80, accuracy: 0.01)
        XCTAssertEqual(
            forecast.targetDay(from: CalendarDay(year: 2026, month: 12, day: 22)),
            CalendarDay(year: 2027, month: 4, day: 12)
        )
    }

    func test_forecast_hasNoDate_whenTheTargetLeadsTheOtherWay() throws {
        let forecast = try XCTUnwrap(PlanForecast(dailyKcal: 1500, tdee: 1362, currentKg: 55, targetKg: 52))

        XCTAssertEqual(forecast.kgPerWeek, 0.1255, accuracy: 0.0001)
        XCTAssertNil(forecast.weeksToTarget)
    }

    func test_forecast_hasNoDate_whenTheWeightHardlyChanges() throws {
        let forecast = try XCTUnwrap(PlanForecast(dailyKcal: 2800, tdee: 2797.75, currentKg: 84, targetKg: 85))

        XCTAssertNil(forecast.weeksToTarget)
    }

    func test_weeks_followTheRaisedTarget_notTheWantedPace() throws {
        let draft = try makeDraft(heightCm: 165, currentKg: 58, activity: .sedentary, targetKg: 55, pace: 0.10)

        XCTAssertEqual(draft.tdee ?? 0, 1603.5, accuracy: 0.01)
        XCTAssertEqual(draft.dailyKcal, 1500)
        XCTAssertEqual(try XCTUnwrap(draft.forecast?.weeksToTarget), 31.88, accuracy: 0.01)
    }

    func test_onlyASafeMinimumAboveWhatIsBurned_makesLosingImpossible() throws {
        let raised = try makeDraft(heightCm: 165, currentKg: 58, activity: .sedentary, targetKg: 55, pace: 0.10)
        let impossible = try makeDraft(heightCm: 150, currentKg: 45, activity: .sedentary, targetKg: 43, pace: 0.10)

        XCTAssertFalse(raised.cannotLoseSafely)
        XCTAssertTrue(impossible.cannotLoseSafely)
    }

    func test_theDifferenceToWhatIsBurned_keepsItsSign() throws {
        let raised = try makeDraft(
            heightCm: 160, currentKg: 55, activity: .sedentary, targetKg: 52, pace: 0.10, age: 84
        )
        XCTAssertEqual(raised.tdee ?? 0, 1362, accuracy: 0.01)
        XCTAssertEqual(raised.maintenanceDeltaKcal, 140)

        let losing = try makeDraft(heightCm: 175, currentKg: 80, activity: .sedentary, targetKg: 75, pace: 0.15)
        XCTAssertEqual(losing.maintenanceDeltaKcal, -290)
    }

    func test_maintenance_isTheRoundedNumber() throws {
        let draft = try makeDraft(heightCm: 175, currentKg: 80, activity: .sedentary, targetKg: 75, pace: 0.15)

        XCTAssertEqual(draft.tdee ?? 0, 1942.5, accuracy: 0.01)
        XCTAssertEqual(draft.maintenanceKcal, 1940)
    }

    func test_shareOverMaintenance_whenTheTargetWasRaised_isTheRealShare_notTheChosenPace() throws {
        let draft = try makeDraft(heightCm: 165, currentKg: 58, activity: .sedentary, targetKg: 55, pace: 0.10)

        XCTAssertEqual(draft.dailyKcal, 1500, "1603.5 less 10 % is 1440, raised to 1500")
        XCTAssertEqual(draft.maintenanceKcal, 1600)
        XCTAssertEqual(draft.shareOverMaintenance, -0.0625, accuracy: 0.0001, "-100 of 1600")
    }

    func test_shareOverMaintenance_whenTheTargetWasRaisedAboveWhatIsBurned_isPositive() throws {
        let draft = try makeDraft(
            heightCm: 160, currentKg: 55, activity: .sedentary, targetKg: 52, pace: 0.10, age: 84
        )

        XCTAssertEqual(draft.dailyKcal, 1500)
        XCTAssertEqual(draft.maintenanceKcal, 1360)
        XCTAssertEqual(draft.shareOverMaintenance, 0.1029, accuracy: 0.0001, "140 of 1360")
    }

    func test_shareOverMaintenance_whenTheTargetWasNotRaised_isTheChosenPace() throws {
        let draft = try makeDraft(heightCm: 175, currentKg: 80, activity: .sedentary, targetKg: 75, pace: 0.15)

        XCTAssertEqual(draft.dailyKcal, 1650)
        XCTAssertEqual(draft.shareOverMaintenance, -0.15, accuracy: 0.0001)
    }

    func test_aPaceThatWasNotPossibleForAMoment_comesBack() throws {
        let draft = try makeDraft(heightCm: 165, currentKg: 75, activity: .moderate, targetKg: 65, pace: 0.20)

        draft.activity = .sedentary
        XCTAssertEqual(draft.paceFraction, 0.15, accuracy: 0.0001)

        draft.activity = .moderate
        XCTAssertEqual(draft.paceFraction, 0.20, accuracy: 0.0001)
    }
}
