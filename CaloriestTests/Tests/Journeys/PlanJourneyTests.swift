import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class PlanJourneyTests: JourneyTestCase {

    private func planEditor(in data: LocalData) async throws -> PlanEditorViewModel {
        try await PlanEditorViewModel(
            profile: unwrapped(data.value(.profile)),
            weightKg: data.value(.latestWeight)?.kg,
            repository: ProfileRepository(data: data)
        )
    }

    private func phoneOfAManOnboardedAWeekAgo() async throws -> LocalData {
        let data = try await makeData()
        try await onboardAMan(on: today.adding(days: -7), in: data)
        let target = try await remainingKcal(on: today, in: data)
        XCTAssertEqual(target, 2350, "The fixture: 1780 at rest, times 1.55, less 15 %.")
        return data
    }

    private func assertTargets(
        today expectedToday: Double,
        in data: LocalData,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        let todays = try await remainingKcal(on: today, in: data)
        let yesterdays = try await remainingKcal(on: yesterday, in: data)
        XCTAssertEqual(todays, expectedToday, "The empty day of today.", file: file, line: line)
        XCTAssertEqual(yesterdays, 2350, "Yesterday keeps the target it had.", file: file, line: line)
    }

    func test_newActivity_givesTodayTheTargetTheEditorShowed_andLeavesYesterday() async throws {
        let data = try await phoneOfAManOnboardedAWeekAgo()
        let editor = try await planEditor(in: data)
        editor.draft.activity = .light
        XCTAssertEqual(editor.draft.dailyKcal, 2080, "1780 at rest, times 1.375, less 15 %.")

        XCTAssertTrue(editor.save(uid: uid))

        await pollUntil(timeout: 5) { await data.value(.profile)?.activity == .light }
        try await assertTargets(today: 2080, in: data)
        let recorded = await data.value(.profile)?.targetHistory?.target(on: today)?.kcal
        XCTAssertEqual(recorded, 2080, "Tomorrow this day still shows the target it had.")
    }

    func test_targetSetByHand_staysThroughANewPlan_untilTheUserGivesItUp() async throws {
        let data = try await phoneOfAManOnboardedAWeekAgo()
        try await ProfileRepository(data: data).updateDailyTarget(
            uid: uid,
            dailyKcal: 2000,
            macrosG: MacroTargetsG(protein: 150, fat: 200.0 / 3, carbs: 200),
            macroSplit: .default
        )
        let editor = try await planEditor(in: data)
        XCTAssertEqual(editor.manualKcal, 2000)
        editor.draft.activity = .light

        XCTAssertTrue(editor.save(uid: uid))

        await pollUntil(timeout: 5) { await data.value(.profile)?.activity == .light }
        try await assertTargets(today: 2000, in: data)

        let secondEditor = try await planEditor(in: data)
        secondEditor.usesCalculatedTarget = true
        XCTAssertTrue(secondEditor.save(uid: uid))

        await pollUntil(timeout: 5) { await data.value(.profile)?.manualDailyKcal == nil }
        try await assertTargets(today: 2080, in: data)
    }
}
