import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class LoggedDaysTests: LocalStoreTestCase {

    private let apple = CachedMacros(kcal: 50, p: 0.5, f: 0.5, c: 11)

    private func log(on days: [String], in data: LocalData) async throws {
        let foods = FoodRepository(data: data)
        let id = try await foods.saveCustomFood(.makeMock(name: "Apple", per100g: apple), uid: uid)
        try await foods.commitCart(items: days.map { .library(id, grams: 100, logged: apple, day: $0) }, uid: uid)
    }

    func test_onlyDaysWithEntries_areReported_withinTheAskedRange() async throws {
        let data = try await makeData()
        try await log(on: ["2026-11-30", "2026-12-01", "2026-12-10", "2026-12-10", "2026-12-31", "2027-01-01"], in: data)

        let december = await data.value(.loggedDays(
            from: CalendarDay(year: 2026, month: 12, day: 1),
            through: CalendarDay(year: 2026, month: 12, day: 31)
        ))

        XCTAssertEqual(december, [
            CalendarDay(year: 2026, month: 12, day: 1),
            CalendarDay(year: 2026, month: 12, day: 10),
            CalendarDay(year: 2026, month: 12, day: 31)
        ], "The month grid dots only the days that have food. Both ends of the range belong to it; the neighbours do not.")
    }

    func test_emptyDiary_reportsNoDays() async throws {
        let data = try await makeData()

        let december = await data.value(.loggedDays(
            from: CalendarDay(year: 2026, month: 12, day: 1),
            through: CalendarDay(year: 2026, month: 12, day: 31)
        ))

        XCTAssertTrue(december.isEmpty)
    }

    func test_dayWhoseOnlyEntryWasDeleted_isNoLongerReported() async throws {
        let data = try await makeData()
        try await log(on: ["2026-12-10", "2026-12-11"], in: data)
        let only = try await unwrapped(entries(on: "2026-12-10", in: data).first?.id)

        try await DiaryRepository(data: data).deleteEntry(id: only, uid: uid)

        let december = await data.value(.loggedDays(
            from: CalendarDay(year: 2026, month: 12, day: 1),
            through: CalendarDay(year: 2026, month: 12, day: 31)
        ))
        XCTAssertEqual(december, [CalendarDay(year: 2026, month: 12, day: 11)], "A day without food has no dot.")
    }

    func test_observedDays_areTheSameDays() async throws {
        let data = try await makeData()
        try await log(on: ["2026-12-10"], in: data)

        let stream = DiaryRepository(data: data).observeLoggedDays(
            from: CalendarDay(year: 2026, month: 12, day: 1),
            through: CalendarDay(year: 2026, month: 12, day: 31)
        )
        let observed = await first(of: stream)

        XCTAssertEqual(observed, [CalendarDay(year: 2026, month: 12, day: 10)], "The date sheet observes the same days.")
    }

    func test_observedEntries_areTheEntriesOfThatDay() async throws {
        let data = try await makeData()
        try await log(on: ["2026-12-10", "2026-12-11"], in: data)

        let stream = DiaryRepository(data: data).observeEntries(day: CalendarDay(year: 2026, month: 12, day: 10))
        let observed = await first(of: stream)

        XCTAssertEqual(observed?.map(\.day), ["2026-12-10"], "A day's stream shows that day only.")
        XCTAssertEqual(observed?.map(\.name), ["Apple"])
    }
}
