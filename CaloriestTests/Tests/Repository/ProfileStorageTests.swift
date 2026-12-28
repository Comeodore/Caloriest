import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class ProfileStorageTests: LocalStoreTestCase {

    private let onboardingDay = CalendarDay(year: 2026, month: 12, day: 23)
    private let manualMacros = MacroTargetsG(protein: 135, fat: 60, carbs: 180)

    private var losing: PrivateProfile {
        PrivateProfile(
            displayName: nil,
            sex: .male,
            dateOfBirth: CalendarDay(year: 1990, month: 5, day: 17),
            heightCm: 175,
            activity: .moderate,
            goal: .lose,
            targetKg: 75,
            deficitPct: -0.15,
            macroSplit: .default,
            manualDailyKcal: nil,
            manualMacrosG: nil,
            calculatedForKg: nil,
            targetHistory: nil
        )
    }

    private func onboard(
        _ profile: PrivateProfile,
        today: CalendarDay,
        in data: LocalData
    ) async throws {
        try await ProfileRepository(data: data).commitOnboarding(
            uid: uid,
            displayName: "Anna",
            profile: profile,
            currentWeightKg: 82,
            today: today
        )
    }

    private func storedProfile(in data: LocalData) async throws -> PrivateProfile {
        try await unwrapped(data.value(.profile), "After the onboarding the profile must be readable.")
    }

    func test_onboardingCommit_makesTheProfileReadableWithTheSameAnswers() async throws {
        let data = try await makeData()

        try await onboard(losing, today: onboardingDay, in: data)

        let stored = try await storedProfile(in: data)
        XCTAssertEqual(stored.displayName, "Anna", "The name shown in Profile is the one Apple gave.")
        XCTAssertEqual(stored.sex, .male)
        XCTAssertEqual(stored.dateOfBirth, CalendarDay(year: 1990, month: 5, day: 17))
        XCTAssertEqual(stored.heightCm, 175)
        XCTAssertEqual(stored.activity, .moderate)
        XCTAssertEqual(stored.goal, .lose)
        XCTAssertEqual(stored.targetKg, 75)
        try assertFractionEqual(XCTUnwrap(stored.deficitPct), -0.15)
        XCTAssertNil(stored.manualDailyKcal, "The onboarding sets no manual target.")
        XCTAssertNil(stored.manualMacrosG)
        XCTAssertEqual(stored.macroSplit, .default, "Macro default 30P/30F/40C.")
        XCTAssertEqual(stored.calculatedForKg, 82, "The first target is calculated for the weight of the onboarding.")
    }

    func test_onboardingCommit_isOneAtomicChange() async throws {
        let data = try await makeData()

        try await onboard(losing, today: onboardingDay, in: data)

        let waiting = await data.value(.unsentChanges)
        XCTAssertEqual(waiting, 1, "Reveal commits one atomic batch: profile, first weight and target together.")
    }

    func test_manualDailyTarget_winsOverTheCalculatedOne() async throws {
        let data = try await makeData()
        let today = CalendarDay.today()
        try await onboard(losing, today: today, in: data)
        let calculated = try await storedProfile(in: data).targetHistory?.target(on: today)?.kcal
        XCTAssertNotEqual(calculated, 1800, "The test needs a manual number that differs from the calculated one.")

        try await ProfileRepository(data: data).updateDailyTarget(
            uid: uid,
            dailyKcal: 1800,
            macrosG: manualMacros,
            macroSplit: .default
        )

        let stored = try await storedProfile(in: data)
        XCTAssertEqual(stored.manualDailyKcal, 1800)
        XCTAssertEqual(stored.manualMacrosG, manualMacros, "A manual target carries all four numbers.")
        XCTAssertEqual(stored.currentTarget?.kcal, 1800,
                       "manualDailyKcal takes read-path precedence over the computed target.")
        XCTAssertEqual(stored.targetHistory?.target(on: today)?.kcal, 1800, "Today's recorded target is the manual one.")
        XCTAssertEqual(stored.targetHistory?.target(on: today)?.protein ?? 0, 135, accuracy: 0.05)
        XCTAssertEqual(stored.targetHistory?.target(on: today)?.fat ?? 0, 60, accuracy: 0.05)
        XCTAssertEqual(stored.targetHistory?.target(on: today)?.carbs ?? 0, 180, accuracy: 0.05)
    }

    func test_backToCalculated_removesTheManualTarget() async throws {
        let data = try await makeData()
        let today = CalendarDay.today()
        let profiles = ProfileRepository(data: data)
        try await onboard(losing, today: today, in: data)
        let calculated = try await unwrapped(storedProfile(in: data).targetHistory?.target(on: today)?.kcal)
        try await profiles.updateDailyTarget(uid: uid, dailyKcal: 1800, macrosG: manualMacros, macroSplit: .default)

        try await profiles.useCalculatedTarget(uid: uid, forKg: 82)

        let stored = try await storedProfile(in: data)
        XCTAssertNil(stored.manualDailyKcal, "'Back to calculated' removes the manual numbers.")
        XCTAssertNil(stored.manualMacrosG, "All four numbers go together.")
        XCTAssertEqual(stored.macroSplit, .default, "Without manual grams the split is the default 30/30/40 again.")
        XCTAssertEqual(stored.currentTarget?.kcal, calculated,
                       "The target is the calculated one of before the manual number.")
        XCTAssertEqual(stored.targetHistory?.target(on: today)?.kcal, calculated, "Today's recorded target is calculated again.")
        let row = try await unwrapped(data.store.read(.profile()))
        XCTAssertNil(row.manualTarget, "All four fields or none.")
    }
}
