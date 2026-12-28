@testable import CaloriestStore
import GRDB
import XCTest

final class TargetTests: StoreTestCase {

    private let shown = DayTarget(kcal: 2050, macros: Macros(protein: 153.75, fat: 68.333, carbs: 205))

    private var yesterday: CalendarDay {
        today.adding(days: -1)
    }

    private func profile(calculatedForKg: Double?) -> Profile {
        var profile = SyntheticData.profile
        profile.calculatedForKg = calculatedForKg
        return profile
    }

    private func fill(_ kcalByWeight: [Double: Int] = [79.5: 2050]) async throws {
        let macros = shown.macros
        try await store.fillCalculationWeight { _, weight in
            kcalByWeight[weight.kg].map { DayTarget(kcal: $0, macros: macros) }
        }
    }

    private func weightFilled(for weighIns: [Double], calculatedAs kcalByWeight: [Double: Int]) async throws -> Double? {
        try await startOver(server: makeServer())
        let weights = weighIns.enumerated().map { Weight(day: today.adding(days: $0 - weighIns.count), kg: $1) }
        try await writeOnTheServer(inserts: [
            .profiles: [SyntheticData.profile.wire()], .weights: weights.map { try $0.wire() },
            .dailyTargets: [DailyTarget(firstDay: today.adding(days: -9), target: shown).wire()]
        ])
        try await signIn()

        try await fill(kcalByWeight)

        let targets = try await store.read(.dailyTargets())
        XCTAssertEqual(targets.map(\.target.kcal), [2050], "only the user's hand changes the target")
        try await syncAndCompare()
        return try await store.read(.profile())?.calculatedForKg
    }

    func testTheFilledWeightIsTheLatestOneThatGivesTheTargetInForce() async throws {
        let ofTheTarget = try await weightFilled(for: [80, 79.9, 78], calculatedAs: [80: 2050, 79.9: 2050, 78: 2030])
        XCTAssertEqual(ofTheTarget, 79.9)
        let latest = try await weightFilled(for: [80, 79.9, 78], calculatedAs: [80: 2040, 79.9: 2040, 78: 2020])
        XCTAssertEqual(latest, 78, "after a birthday no weight gives the old number")
    }

    func testAFileOfContract3GetsItsCalculationWeightOnceAndOnlyAfterTheDownload() async throws {
        let old = DailyTarget(firstDay: today.adding(days: -9), target: DayTarget(kcal: 2060, macros: shown.macros))
        let weights = [Weight(day: yesterday, kg: 80), Weight(day: today, kg: 79.5)]
        let kcalByWeight = [80: 2060, 79.5: 2050]
        try await writeOnTheServer(inserts: [
            .profiles: [SyntheticData.profile.wire()], .weights: weights.map { try $0.wire() }, .dailyTargets: [old.wire()]
        ])
        var newActivity = Change()
        newActivity.updates = [.profiles: [["activity": .text("active")]]]
        let withoutTheField = try SyntheticData.profile.wire().filter { $0.key != "calculatedForKg" }
        let queued = PendingChange(id: UUID(), subject: .plan, change: newActivity, before: [
            RowBefore(table: .profiles, key: OnlyRow().wire, row: withoutTheField)
        ])
        try writeFile(ofContract: 3, queue: [queued], knownRevision: 1) { db in
            try SyntheticData.insertProfileOfContract3(in: db)
            try db.execute(sql: "UPDATE profiles SET activity = 'active'")
            try old.insert(in: db)
            for weight in weights {
                try weight.insert(in: db)
            }
        }

        try open()
        try await fill(kcalByWeight)
        let waiting = try await queue()
        XCTAssertEqual(waiting.map(\.id), [queued.id], "nothing is written into a copy that will be replaced")
        XCTAssertEqual(waiting[0].before[0].row, try SyntheticData.profile.wire())

        try await client.refresh()
        try await fill(kcalByWeight)
        try await fill(kcalByWeight)

        let filled = try await queue()
        XCTAssertEqual(filled.count, 1)
        var expected = Change()
        expected.updates = [.profiles: [["calculatedForKg": .number(80)]]]
        XCTAssertEqual(filled.first?.change, expected, "the target stays, though the latest weight would give 2050")
        let stored = try await store.read(.profile())
        XCTAssertEqual(stored?.activity, .active, "the change that waited is kept")
        let targets = try await store.read(.dailyTargets())
        XCTAssertEqual(targets, [old])
        try await syncAndCompare()
    }

    func testAnOnboardingQueuedBeforeTheUpdateIsSentWholeAndThenGetsItsWeight() async throws {
        let withoutTheField = try SyntheticData.profile.wire().filter { $0.key != "calculatedForKg" }
        let target = DailyTarget(firstDay: yesterday, target: shown)
        let weight = Weight(day: today, kg: 79.5)
        var onboarding = Change()
        onboarding.inserts = try [.profiles: [withoutTheField], .dailyTargets: [target.wire()], .weights: [weight.wire()]]
        let queued = PendingChange(id: UUID(), subject: .profile, change: onboarding, before: [
            RowBefore(table: .profiles, key: OnlyRow().wire, row: nil),
            RowBefore(table: .dailyTargets, key: yesterday.wire, row: nil),
            RowBefore(table: .weights, key: today.wire, row: nil)
        ])
        try writeFile(ofContract: 3, queue: [queued], knownRevision: 0) { db in
            try SyntheticData.insertProfileOfContract3(in: db)
            try target.insert(in: db)
            try weight.insert(in: db)
        }

        try open()
        let report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished))
        XCTAssertEqual(network.refusals, [])
        let sent = network.changes.first?.inserts[.profiles]?.first
        XCTAssertEqual(sent?.keys.sorted(), [
            "activity", "calculatedForKg", "dateOfBirth", "displayName", "goal", "heightCm", "manualCarbsG", "manualFatG",
            "manualKcal", "manualProteinG", "pacePercent", "sex", "targetWeightKg"
        ])
        XCTAssertEqual(sent?["calculatedForKg"], .null)

        try await fill()

        let stored = try await store.read(.profile())
        XCTAssertEqual(stored, profile(calculatedForKg: 79.5))
        try await syncAndCompare()
    }

    func testTwoPhonesThatFillItAtOnceEndWithTheSameRows() async throws {
        try await writeOnTheServer(inserts: [
            .profiles: [SyntheticData.profile.wire()], .weights: [Weight(day: today, kg: 79.5).wire()],
            .dailyTargets: [DailyTarget(firstDay: yesterday, target: shown).wire()]
        ])
        try await signIn()
        try await fill()
        try await writeOnTheServer(updates: [.profiles: [["calculatedForKg": .number(79.5)]]])

        try await syncAndCompare()

        let stored = try await store.read(.profile())
        XCTAssertEqual(stored, profile(calculatedForKg: 79.5))
        let targets = try await store.read(.dailyTargets())
        XCTAssertEqual(targets.map(\.target), [shown])
    }

    func testAManualTargetIsLeftAloneByAPlanAndByTheMissingWeight() async throws {
        try await writeOnTheServer(inserts: [
            .profiles: [SyntheticData.profile.wire()], .weights: [Weight(day: today, kg: 79.5).wire()]
        ])
        try await signIn()
        let manual = DayTarget(kcal: 1800, macros: Macros(protein: 120, fat: 60, carbs: 195))
        try await store.setManualTarget(manual, today: today)

        try await fill()
        var plan = SyntheticData.profile
        plan.activity = .active
        try await store.updatePlan(plan, calculated: nil, today: today)

        let changes = try await queue().map(\.change)
        XCTAssertEqual(changes.count, 2)
        XCTAssertEqual(changes.last?.updates, [.profiles: [["activity": .text("active")]]])
        XCTAssertEqual(changes.last?.inserts, [:])
        let stored = try await store.read(.profile())
        XCTAssertEqual(stored?.manualTarget, manual)
        XCTAssertNil(stored?.calculatedForKg)
        try await syncAndCompare()
    }

    func testATargetSetAfterFlyingWestTakesTheDayAheadWithIt() async throws {
        try await signIn()
        try await store.finishOnboarding(SyntheticData.profile, weightKg: 80, target: shown, today: today.adding(days: -9))
        let manual = DayTarget(kcal: 1800, macros: Macros(protein: 120, fat: 60, carbs: 195))
        try await store.setManualTarget(manual, today: today)

        try await store.setCalculatedTarget(CalculatedTarget(target: DayTarget(kcal: 2000, macros: .zero), forKg: 79), today: yesterday)

        let targets = try await store.read(.dailyTargets())
        XCTAssertEqual(targets.map(\.firstDay), [today.adding(days: -10), today])
        XCTAssertEqual(targets.map(\.target.kcal), [2050, 2000], "the day that comes shows what the user set last")
        try await syncAndCompare()
    }

    func testATargetSetWithTheClockSetBackKeepsTheHistoryBeforeTheLatestTarget() async throws {
        try await signIn()
        try await store.finishOnboarding(SyntheticData.profile, weightKg: 80, target: shown, today: today.adding(days: -9))
        let macros = Macros(protein: 120, fat: 60, carbs: 195)
        try await store.setManualTarget(DayTarget(kcal: 1800, macros: macros), today: today.adding(days: -5))
        try await store.setManualTarget(DayTarget(kcal: 1850, macros: macros), today: today)

        try await store.setManualTarget(DayTarget(kcal: 1900, macros: macros), today: today.adding(days: -12))

        let targets = try await store.read(.dailyTargets())
        XCTAssertEqual(targets.map(\.firstDay), [-10, -5, 0].map(today.adding))
        XCTAssertEqual(targets.map(\.target.kcal), [2050, 1800, 1900])
        try await syncAndCompare()
    }
}
