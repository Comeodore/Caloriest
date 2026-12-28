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

    private func targetEditor(in data: LocalData) async throws -> DailyTargetEditorViewModel {
        try await DailyTargetEditorViewModel(
            profile: unwrapped(data.value(.profile)),
            latestWeightKg: data.value(.latestWeight)?.kg,
            today: today,
            repository: ProfileRepository(data: data)
        )
    }

    private func phoneOfAManOnboardedAWeekAgo(born birthday: Date? = nil) async throws -> LocalData {
        let data = try await makeData()
        try await onboardAMan(on: today.adding(days: -7), born: birthday, in: data)
        let target = try await remainingKcal(on: yesterday, in: data)
        XCTAssertEqual(target, 2350, "The fixture: 1780 at rest, times 1.55, less 15 %.")
        return data
    }

    private func weighIn(_ kg: String, in data: LocalData) async {
        let log = WeightLogViewModel(initialKg: 80, day: today, repository: WeightRepository(data: data))
        log.setText(kg)
        let isSaved = await log.save(uid: uid)
        XCTAssertTrue(isSaved, "The fixture: the weight is in the log.")
    }

    private func setTargetByHand(_ kcal: Int, in data: LocalData) async throws {
        let editor = try await targetEditor(in: data)
        editor.setTargetKcal(kcal)
        let isSaved = await editor.save(uid: uid)
        XCTAssertTrue(isSaved, "The fixture: the target is set by hand.")
    }

    private func startTheApp(on data: LocalData) async throws {
        let start = Task { await ProfileRepository(data: data).fillCalculationWeight() }
        await pollUntil(timeout: 5) { (try? await data.store.read(.lacksCalculationWeight())) == false }
        try await Task.sleep(for: .milliseconds(200))
        start.cancel()
    }

    private func calculatedForKg(in data: LocalData) async -> Double? {
        await data.value(.profile)?.calculatedForKg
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

    func test_aWeighIn_leavesTheTargetAlone() async throws {
        let data = try await phoneOfAManOnboardedAWeekAgo()

        await weighIn("78", in: data)
        try await startTheApp(on: data)

        try await assertTargets(today: 2350, in: data)
        let kg = await calculatedForKg(in: data)
        XCTAssertEqual(kg, 80)
    }

    func test_aBirthday_leavesTheTargetAlone() async throws {
        let birthday = try unwrapped(AppCalendar.shared.date(byAdding: .year, value: -31, to: unwrapped(today.adding(days: -3).date())))
        let data = try await phoneOfAManOnboardedAWeekAgo(born: birthday)
        let age = await data.value(.profile)?.age(on: today)
        XCTAssertEqual(age, 31, "The fixture: 31 since three days ago, and 1775 at rest would give 2340.")

        try await startTheApp(on: data)

        try await assertTargets(today: 2350, in: data)
    }

    func test_newActivity_givesTodayTheTargetTheEditorShowed_forTheLatestWeight_andLeavesYesterday() async throws {
        let data = try await phoneOfAManOnboardedAWeekAgo()
        await weighIn("78", in: data)
        let editor = try await planEditor(in: data)
        XCTAssertEqual(editor.calculatedKcal, 2350, "Nothing is changed yet.")
        editor.draft.activity = .light
        XCTAssertEqual(editor.calculatedKcal, 2060, "1760 at rest with 78 kg, times 1.375, less 15 %.")

        let waiting = await data.value(.unsentChanges)
        XCTAssertTrue(editor.save(uid: uid))

        await pollUntil(timeout: 5) { await data.value(.profile)?.activity == .light }
        let sent = await data.value(.unsentChanges)
        XCTAssertEqual(sent, waiting + 1)
        try await assertTargets(today: 2060, in: data)
        let kg = await calculatedForKg(in: data)
        XCTAssertEqual(kg, 78)
        let recorded = await data.value(.profile)?.targetHistory?.target(on: today)?.kcal
        XCTAssertEqual(recorded, 2060, "Tomorrow this day still shows the target it had.")
    }

    func test_aNewDesiredWeight_leavesTheTargetAndItsWeight_inOneChange() async throws {
        let data = try await phoneOfAManOnboardedAWeekAgo()
        await weighIn("78", in: data)
        let targets = try await data.store.read(.dailyTargets())
        let waiting = await data.value(.unsentChanges)
        let editor = try await planEditor(in: data)
        editor.draft.targetKg = 72

        XCTAssertTrue(editor.save(uid: uid))

        await pollUntil(timeout: 5) { await data.value(.profile)?.targetKg == 72 }
        try await assertTargets(today: 2350, in: data)
        let kg = await calculatedForKg(in: data)
        XCTAssertEqual(kg, 80)
        let targetsAfter = try await data.store.read(.dailyTargets())
        XCTAssertEqual(targetsAfter, targets)
        let sent = await data.value(.unsentChanges)
        XCTAssertEqual(sent, waiting + 1)
    }

    func test_recalculating_takesTheLatestWeight_inOneChange() async throws {
        let data = try await phoneOfAManOnboardedAWeekAgo()
        await weighIn("78", in: data)
        let editor = try await targetEditor(in: data)
        XCTAssertEqual(editor.targetKcal, 2350)
        XCTAssertEqual(editor.calculatedForKg, 80)
        XCTAssertEqual(editor.recalculationKg, 78)

        editor.recalculate()
        XCTAssertEqual(editor.targetKcal, 2320, "1760 at rest, times 1.55, less 15 %.")
        try await assertTargets(today: 2350, in: data)
        let waiting = await data.value(.unsentChanges)
        let isSaved = await editor.save(uid: uid)

        XCTAssertTrue(isSaved)
        try await assertTargets(today: 2320, in: data)
        let kg = await calculatedForKg(in: data)
        XCTAssertEqual(kg, 78)
        let sent = await data.value(.unsentChanges)
        XCTAssertEqual(sent, waiting + 1)
    }

    func test_targetSetByHand_staysThroughAWeighIn_aNewPlanAndAnUpdateOfTheApp_untilTheUserGivesItUp() async throws {
        let data = try await phoneOfAManOnboardedAWeekAgo()
        try await setTargetByHand(2000, in: data)
        try changeFile("UPDATE profiles SET calculatedForKg = NULL")

        await weighIn("78", in: data)
        let waiting = await data.value(.unsentChanges)
        try await startTheApp(on: data)
        let afterTheStart = await data.value(.unsentChanges)
        XCTAssertEqual(afterTheStart, waiting, "The update writes nothing while the target is set by hand.")
        let editor = try await planEditor(in: data)
        XCTAssertEqual(editor.manualKcal, 2000)
        editor.draft.activity = .light
        XCTAssertTrue(editor.save(uid: uid))

        await pollUntil(timeout: 5) { await data.value(.profile)?.activity == .light }
        try await assertTargets(today: 2000, in: data)
        let unknown = await calculatedForKg(in: data)
        XCTAssertNil(unknown)

        let reopened = try await targetEditor(in: data)
        XCTAssertEqual(reopened.mode, .auto, "The macros were left to the app.")
        XCTAssertFalse(reopened.hasChanges)

        let secondEditor = try await planEditor(in: data)
        secondEditor.usesCalculatedTarget = true
        XCTAssertEqual(secondEditor.calculatedKcal, 2060, "1760 at rest with 78 kg, times 1.375, less 15 %.")
        XCTAssertTrue(secondEditor.save(uid: uid))

        await pollUntil(timeout: 5) { await data.value(.profile)?.manualDailyKcal == nil }
        try await assertTargets(today: 2060, in: data)
        let kg = await calculatedForKg(in: data)
        XCTAssertEqual(kg, 78)
    }

    func test_backToCalculated_countsForTheWeightOfThePlan() async throws {
        let data = try await phoneOfAManOnboardedAWeekAgo()
        try await setTargetByHand(2000, in: data)
        await weighIn("78", in: data)
        let editor = try await targetEditor(in: data)
        XCTAssertNil(editor.recalculationKg, "A target set by hand has nothing to recalculate.")

        editor.useCalculated()
        let isSaved = await editor.save(uid: uid)

        XCTAssertTrue(isSaved)
        try await assertTargets(today: 2350, in: data)
        let kg = await calculatedForKg(in: data)
        XCTAssertEqual(kg, 80)
    }

    func test_anAccountOfTheOlderApp_keepsItsNumber_andLearnsItsWeightOnce() async throws {
        let old = try await phoneOfAManOnboardedAWeekAgo()
        await weighIn("78", in: old)
        try changeFile("""
        UPDATE profiles SET calculatedForKg = NULL;
        INSERT INTO dailyTargets (firstDay, kcal, proteinG, fatG, carbsG) VALUES ('\(today.iso)', 2320, 174, 77.333, 232);
        """)
        let data = try relaunched(old)
        try await assertTargets(today: 2320, in: data)
        let waiting = await data.value(.unsentChanges)

        try await startTheApp(on: data)
        try await startTheApp(on: data)

        try await assertTargets(today: 2320, in: data)
        let kg = await calculatedForKg(in: data)
        XCTAssertEqual(kg, 78)
        let sent = await data.value(.unsentChanges)
        XCTAssertEqual(sent, waiting + 1)
    }

    func test_aWeighInBeforeTheUpdatedAppGotItsCopy_leavesTheTargetAndItsWeight() async throws {
        let data = try await phoneOfAManOnboardedAWeekAgo()
        try changeFile("UPDATE profiles SET calculatedForKg = NULL")
        await weighIn("78", in: data)

        try await startTheApp(on: data)

        try await assertTargets(today: 2350, in: data)
        let editor = try await targetEditor(in: data)
        XCTAssertEqual(editor.targetKcal, 2350)
        XCTAssertEqual(editor.calculatedForKg, 80)
        XCTAssertEqual(editor.recalculationKg, 78)
    }

    func test_aBirthdayBeforeTheUpdateOfTheApp_leavesTheTarget_andTakesTheLatestWeight() async throws {
        let birthday = try unwrapped(AppCalendar.shared.date(byAdding: .year, value: -31, to: unwrapped(today.adding(days: -3).date())))
        let data = try await phoneOfAManOnboardedAWeekAgo(born: birthday)
        try changeFile("UPDATE profiles SET calculatedForKg = NULL")
        await weighIn("79", in: data)

        try await startTheApp(on: data)

        try await assertTargets(today: 2350, in: data)
        let kg = await calculatedForKg(in: data)
        XCTAssertEqual(kg, 79, "At 31 the formula gives 2340 for 80 kg and 2330 for 79 kg.")
    }

    func test_recalculatingAfterAFlightWest_isTheTargetOfToday() async throws {
        let old = try await phoneOfAManOnboardedAWeekAgo()
        await weighIn("78", in: old)
        try changeFile("""
        INSERT INTO dailyTargets (firstDay, kcal, proteinG, fatG, carbsG)
        VALUES ('\(today.adding(days: 1).iso)', 2330, 174.75, 77.667, 233);
        """)
        let data = try relaunched(old)
        try await assertTargets(today: 2330, in: data)

        let editor = try await targetEditor(in: data)
        editor.recalculate()
        let isSaved = await editor.save(uid: uid)

        XCTAssertTrue(isSaved)
        try await assertTargets(today: 2320, in: data)
    }

    func test_aNumberTheOlderAppRecordedOnAnotherPhone_isShownAsItIs_andCanBeRecalculated() async throws {
        let old = try await phoneOfAManOnboardedAWeekAgo()
        await weighIn("78", in: old)
        try changeFile("""
        INSERT INTO dailyTargets (firstDay, kcal, proteinG, fatG, carbsG) VALUES ('\(today.iso)', 2330, 174.75, 77.667, 233);
        """)
        let data = try relaunched(old)
        try await startTheApp(on: data)
        try await assertTargets(today: 2330, in: data)

        let editor = try await targetEditor(in: data)
        XCTAssertEqual(editor.targetKcal, 2330)
        XCTAssertTrue(editor.isCalculated)
        XCTAssertFalse(editor.hasChanges)
        editor.recalculate()
        let isSaved = await editor.save(uid: uid)

        XCTAssertTrue(isSaved)
        try await assertTargets(today: 2320, in: data)
        let kg = await calculatedForKg(in: data)
        XCTAssertEqual(kg, 78)
    }

    func test_keepingTheReachedWeight_givesWhatThisWeightBurns() async throws {
        let data = try await phoneOfAManOnboardedAWeekAgo()
        try await WeightRepository(data: data).upsert(uid: uid, day: today, kg: 75)
        let keeping = try await PlanEditorViewModel.keepingWeight(
            75,
            profile: unwrapped(data.value(.profile)),
            repository: ProfileRepository(data: data)
        )
        XCTAssertEqual(keeping.draft.dailyKcal, 2680, "1730 at rest with 75 kg, times 1.55.")

        XCTAssertTrue(keeping.save(uid: uid))

        await pollUntil(timeout: 5) { await data.value(.profile)?.goal == .maintain }
        try await assertTargets(today: 2680, in: data)
        let kg = await calculatedForKg(in: data)
        XCTAssertEqual(kg, 75)
    }
}
