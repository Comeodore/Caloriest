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
}
