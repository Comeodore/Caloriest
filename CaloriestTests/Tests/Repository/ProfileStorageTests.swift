import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class ProfileStorageTests: LocalStoreTestCase {

    private final class Seen {
        var answers: [ProfileAnswer] = []
    }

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
            targetHistory: nil
        )
    }

    private var maintaining: PrivateProfile {
        PrivateProfile(
            displayName: nil,
            sex: .female,
            dateOfBirth: CalendarDay(year: 1990, month: 5, day: 17),
            heightCm: 165,
            activity: .moderate,
            goal: .maintain,
            targetKg: nil,
            deficitPct: nil,
            macroSplit: .default,
            manualDailyKcal: nil,
            manualMacrosG: nil,
            targetHistory: nil
        )
    }

    private func onboard(
        _ profile: PrivateProfile,
        name: String? = "Anna",
        weightKg: Double = 82,
        today: CalendarDay,
        in data: LocalData
    ) async throws {
        try await ProfileRepository(data: data).commitOnboarding(
            uid: uid,
            displayName: name,
            profile: profile,
            currentWeightKg: weightKg,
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
        XCTAssertEqual(stored.displayName, "Anna", "AC-2: the name shown in Profile is the one Apple gave.")
        XCTAssertEqual(stored.sex, .male)
        XCTAssertEqual(stored.dateOfBirth, CalendarDay(year: 1990, month: 5, day: 17))
        XCTAssertEqual(stored.heightCm, 175)
        XCTAssertEqual(stored.activity, .moderate)
        XCTAssertEqual(stored.goal, .lose)
        XCTAssertEqual(stored.targetKg, 75)
        try assertFractionEqual(XCTUnwrap(stored.deficitPct), -0.15)
        XCTAssertNil(stored.manualDailyKcal, "The onboarding sets no manual target.")
        XCTAssertNil(stored.manualMacrosG)
        XCTAssertEqual(stored.macroSplit, .default, "CLAUDE.md Kcal math: macro default 30P/30F/40C.")
    }

    func test_onboardingCommit_withoutAName_storesNoName() async throws {
        let data = try await makeData()

        try await onboard(losing, name: nil, today: onboardingDay, in: data)

        let stored = try await storedProfile(in: data)
        XCTAssertNil(stored.displayName, "AC-2: without a name from Apple the profile has none.")
    }

    func test_onboardingCommit_storesTheFirstWeightOnThatDay() async throws {
        let data = try await makeData()

        try await onboard(losing, weightKg: 82, today: onboardingDay, in: data)

        let weights = await data.value(.weights)
        XCTAssertEqual(weights, [WeightEntry(id: "2026-12-23", kg: 82, updatedAt: nil)],
                       "Reveal commits the first weight with the profile, on the day of the onboarding.")
    }

    func test_onboardingCommit_recordsTodaysTarget() async throws {
        let data = try await makeData()

        try await onboard(losing, weightKg: 82, today: onboardingDay, in: data)

        let stored = try await storedProfile(in: data)
        let target = try XCTUnwrap(stored.targetHistory?.target(on: onboardingDay),
                                   "CLAUDE.md: targetHistory keeps the target a day had. Reveal records today's.")
        XCTAssertEqual(target.kcal, 2290,
                       "Mifflin-St Jeor, male 82 kg 175 cm 36 y: BMR 1738.75; × 1.55 = 2695.06; × 0.85 = 2290.8 → 2290.")
        XCTAssertEqual(target.protein, 171.75, accuracy: 0.51, "30 % of 2290 kcal at 4 kcal/g.")
        XCTAssertEqual(target.fat, 76.33, accuracy: 0.51, "30 % of 2290 kcal at 9 kcal/g.")
        XCTAssertEqual(target.carbs, 229, accuracy: 0.51, "40 % of 2290 kcal at 4 kcal/g.")
        XCTAssertEqual(stored.target(weightKg: 82, on: onboardingDay)?.kcal, 2290,
                       "The profile that was read back calculates the same target.")
    }

    func test_onboardingCommit_ofMaintain_hasNeitherPaceNorTargetWeight() async throws {
        let data = try await makeData()

        try await onboard(maintaining, weightKg: 60, today: onboardingDay, in: data)

        let stored = try await storedProfile(in: data)
        XCTAssertEqual(stored.goal, .maintain)
        XCTAssertNil(stored.deficitPct, "Maintain has no pace.")
        XCTAssertNil(stored.targetKg, "CLAUDE.md: maintain skips TargetWeight.")
        XCTAssertEqual(stored.targetHistory?.target(on: onboardingDay)?.kcal, 2000,
                       "Mifflin-St Jeor, female 60 kg 165 cm 36 y: BMR 1290.25; × 1.55 = 1999.9 → 2000.")
    }

    func test_onboardingCommit_isOneAtomicChange() async throws {
        let data = try await makeData()

        try await onboard(losing, today: onboardingDay, in: data)

        let waiting = await data.value(.unsentChanges)
        XCTAssertEqual(waiting, 1, "CLAUDE.md: Reveal commits one atomic batch: profile, first weight and target together.")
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
        XCTAssertEqual(stored.target(weightKg: 82, on: today)?.kcal, 1800,
                       "CLAUDE.md: manualDailyKcal takes read-path precedence over the computed target.")
        XCTAssertEqual(stored.targetHistory?.target(on: today)?.kcal, 1800, "Today's recorded target is the manual one.")
        XCTAssertEqual(stored.targetHistory?.target(on: today)?.protein ?? 0, 135, accuracy: 0.05)
        XCTAssertEqual(stored.targetHistory?.target(on: today)?.fat ?? 0, 60, accuracy: 0.05)
        XCTAssertEqual(stored.targetHistory?.target(on: today)?.carbs ?? 0, 180, accuracy: 0.05)
    }

    func test_newTarget_leavesTheTargetOfPastDaysAsItWas() async throws {
        let data = try await makeData()
        let today = CalendarDay.today()
        let earlier = today.adding(days: -22)
        try await onboard(losing, today: earlier, in: data)
        let before = try await unwrapped(storedProfile(in: data).targetHistory?.target(on: earlier)?.kcal)
        XCTAssertNotEqual(before, 1800, "The test needs a manual number that differs from the calculated one.")

        try await ProfileRepository(data: data).updateDailyTarget(
            uid: uid,
            dailyKcal: 1800,
            macrosG: manualMacros,
            macroSplit: .default
        )

        let history = try await unwrapped(storedProfile(in: data).targetHistory)
        XCTAssertEqual(history.target(on: today)?.kcal, 1800, "From today on the target is the new one.")
        XCTAssertEqual(history.target(on: today.adding(days: -1))?.kcal, before,
                       "CLAUDE.md: targetHistory keeps the target a past day had. Yesterday keeps its number.")
        XCTAssertEqual(history.target(on: earlier)?.kcal, before, "The day of the onboarding keeps its number.")
    }

    func test_manualDailyTarget_neverTouchesGoalOrPace() async throws {
        let data = try await makeData()
        try await onboard(losing, today: .today(), in: data)

        try await ProfileRepository(data: data).updateDailyTarget(
            uid: uid,
            dailyKcal: 1800,
            macrosG: manualMacros,
            macroSplit: .default
        )

        let stored = try await storedProfile(in: data)
        XCTAssertEqual(stored.goal, .lose, "CLAUDE.md: the manual target never touches goal.")
        try assertFractionEqual(XCTUnwrap(stored.deficitPct), -0.15)
        XCTAssertEqual(stored.targetKg, 75)
        XCTAssertEqual(stored.heightCm, 175)
    }

    func test_manualDailyTarget_isAllFourNumbersInTheStore() async throws {
        let data = try await makeData()
        try await onboard(losing, today: .today(), in: data)

        try await ProfileRepository(data: data).updateDailyTarget(
            uid: uid,
            dailyKcal: 1800,
            macrosG: manualMacros,
            macroSplit: .default
        )

        let row = try await unwrapped(data.store.read(.profile()))
        XCTAssertEqual(row.manualTarget, CaloriestStore.DayTarget(kcal: 1800, macros: Macros(protein: 135, fat: 60, carbs: 180)),
                       "Design 4.1: the manual target is all four fields or none.")
    }

    func test_backToCalculated_removesTheManualTarget() async throws {
        let data = try await makeData()
        let today = CalendarDay.today()
        let profiles = ProfileRepository(data: data)
        try await onboard(losing, today: today, in: data)
        let calculated = try await unwrapped(storedProfile(in: data).targetHistory?.target(on: today)?.kcal)
        try await profiles.updateDailyTarget(uid: uid, dailyKcal: 1800, macrosG: manualMacros, macroSplit: .default)

        try await profiles.resetDailyTarget(uid: uid)

        let stored = try await storedProfile(in: data)
        XCTAssertNil(stored.manualDailyKcal, "CLAUDE.md: 'Back to calculated' removes the manual numbers.")
        XCTAssertNil(stored.manualMacrosG, "All four numbers go together.")
        XCTAssertEqual(stored.macroSplit, .default, "Without manual grams the split is the default 30/30/40 again.")
        XCTAssertEqual(stored.target(weightKg: 82, on: today)?.kcal, calculated,
                       "The target is the calculated one of before the manual number.")
        XCTAssertEqual(stored.targetHistory?.target(on: today)?.kcal, calculated, "Today's recorded target is calculated again.")
        let row = try await unwrapped(data.store.read(.profile()))
        XCTAssertNil(row.manualTarget, "Design 4.1: all four fields or none.")
    }

    func test_backToCalculated_withoutAProfile_doesNothing() async throws {
        let data = try await makeData()

        try await ProfileRepository(data: data).resetDailyTarget(uid: uid)

        let stored = await data.value(.profile)
        XCTAssertNil(stored, "There is no profile to change before the onboarding.")
    }

    func test_observeProfile_beforeOnboarding_answersMissing() async throws {
        let data = try await makeData()

        let answer = await first(of: ProfileRepository(data: data).observeProfile())

        XCTAssertEqual(answer, .missing, "A downloaded copy without a profile is a new user: the onboarding opens.")
    }

    func test_observeProfile_afterOnboarding_answersFound() async throws {
        let data = try await makeData()
        try await onboard(losing, today: onboardingDay, in: data)

        let answer = await first(of: ProfileRepository(data: data).observeProfile())

        XCTAssertEqual(answer, .found, "AC-4: with a copy on the phone a launch opens the diary.")
    }

    func test_observeProfile_onAStoreThatWasNeverStarted_answersNotDownloadedYet() async throws {
        let data = try await makeData(started: false)

        let answer = await first(of: ProfileRepository(data: data).observeProfile())

        XCTAssertEqual(answer, .notDownloadedYet,
                       "AC-5: before the first download the app waits; it is never the onboarding and never an empty diary.")
    }

    func test_observeProfile_movesFromMissingToFound_whenTheOnboardingIsCommitted() async throws {
        let data = try await makeData()
        let seen = Seen()
        let stream = ProfileRepository(data: data).observeProfile()
        let watching = Task {
            for await answer in stream {
                seen.answers.append(answer)
            }
        }
        defer { watching.cancel() }
        await pollUntil(timeout: 3) { seen.answers == [.missing] }

        try await onboard(losing, today: onboardingDay, in: data)

        await pollUntil(timeout: 3) { seen.answers.last == .found }
        XCTAssertEqual(seen.answers, [.missing, .found], "AC-2: 'Start tracking' opens the diary: the gate hears the commit.")
    }
}
