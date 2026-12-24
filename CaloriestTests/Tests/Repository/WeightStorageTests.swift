import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class WeightStorageTests: LocalStoreTestCase {

    private let monday = CalendarDay(year: 2026, month: 12, day: 21)
    private let tuesday = CalendarDay(year: 2026, month: 12, day: 22)
    private let wednesday = CalendarDay(year: 2026, month: 12, day: 23)

    func test_savingTwiceOnOneDay_overwrites() async throws {
        let data = try await makeData()
        let weights = WeightRepository(data: data)

        try await weights.upsert(uid: uid, day: tuesday, kg: 80.4)
        try await weights.upsert(uid: uid, day: tuesday, kg: 79.9)

        let listed = await data.value(.weights)
        XCTAssertEqual(listed.map(\.kg), [79.9], "CLAUDE.md Weight tab: logging overwrites the weight of that day by construction.")
        XCTAssertEqual(listed.map(\.id), ["2026-12-22"], "One day has one weight.")
    }

    func test_list_isByDay_whateverTheOrderOfLogging() async throws {
        let data = try await makeData()
        let weights = WeightRepository(data: data)

        try await weights.upsert(uid: uid, day: wednesday, kg: 79.5)
        try await weights.upsert(uid: uid, day: monday, kg: 80.4)
        try await weights.upsert(uid: uid, day: tuesday, kg: 80.0)

        let listed = await data.value(.weights)
        XCTAssertEqual(listed.map(\.id), ["2026-12-21", "2026-12-22", "2026-12-23"], "The chart reads the weights by day.")
        XCTAssertEqual(listed.map(\.kg), [80.4, 80.0, 79.5])
    }

    func test_latestWeight_isTheOneOfTheLargestDay() async throws {
        let data = try await makeData()
        let weights = WeightRepository(data: data)

        try await weights.upsert(uid: uid, day: wednesday, kg: 79.5)
        try await weights.upsert(uid: uid, day: monday, kg: 80.4)

        let latest = await data.value(.latestWeight)
        XCTAssertEqual(latest?.kg, 79.5, "Design 9: 'Latest weight: the largest day', not the one that was typed last.")
        XCTAssertEqual(latest?.id, "2026-12-23")
    }

    func test_latestWeight_withoutAnyWeight_isNone() async throws {
        let data = try await makeData()

        let latest = await data.value(.latestWeight)

        XCTAssertNil(latest, "No weight is no weight, never 0 kg.")
    }

    func test_hasWeight_isTrueOnlyForThatDay() async throws {
        let data = try await makeData()
        let weights = WeightRepository(data: data)

        try await weights.upsert(uid: uid, day: tuesday, kg: 80.0)

        let onTheDay = await weights.hasWeight(uid: uid, day: tuesday)
        let theDayBefore = await weights.hasWeight(uid: uid, day: monday)
        let theDayAfter = await weights.hasWeight(uid: uid, day: wednesday)
        XCTAssertTrue(onTheDay, "A weighed day stays silent: the reminder asks whether this day has a weight.")
        XCTAssertFalse(theDayBefore, "The day before has none.")
        XCTAssertFalse(theDayAfter, "The day after has none.")
    }

    func test_weight_isKeptToOneDecimal() async throws {
        let data = try await makeData()

        try await WeightRepository(data: data).upsert(uid: uid, day: tuesday, kg: 80.4)

        let listed = await data.value(.weights)
        XCTAssertEqual(listed.first?.kg ?? 0, 80.4, accuracy: 0.0001, "The weight that was typed is the weight that is shown.")
    }
}
