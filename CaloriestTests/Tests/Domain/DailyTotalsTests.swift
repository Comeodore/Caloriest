import XCTest
@testable import Caloriest

@MainActor
final class DailyTotalsTests: BaseTestCase {

    private func makeEntry(kcal: Double, p: Double, f: Double, c: Double) -> DiaryEntry {
        DiaryEntry(
            id: nil,
            day: "2026-05-27",
            meal: .breakfast,
            foodId: nil,
            dishId: nil,
            grams: 100,
            cachedMacros: CachedMacros(kcal: kcal, p: p, f: f, c: c),
            name: nil,
            brand: nil,
            isLiquid: nil,
            emoji: nil,
            imageURL: nil,
            createdAt: nil,
            updatedAt: nil
        )
    }

    func test_from_emptyEntries_returnsAllZeros_spec7_1() {
        let totals = DailyTotals.from(entries: [])
        XCTAssertEqual(totals.consumedKcal, 0, accuracy: 0.001)
        XCTAssertEqual(totals.consumedProtein, 0, accuracy: 0.001)
        XCTAssertEqual(totals.consumedFat, 0, accuracy: 0.001)
        XCTAssertEqual(totals.consumedCarbs, 0, accuracy: 0.001)
    }

    func test_from_singleEntry_returnsThatEntrysMacros() {
        let entry = makeEntry(kcal: 320, p: 8, f: 4, c: 60)
        let totals = DailyTotals.from(entries: [entry])
        XCTAssertEqual(totals.consumedKcal, 320, accuracy: 0.001)
        XCTAssertEqual(totals.consumedProtein, 8, accuracy: 0.001)
        XCTAssertEqual(totals.consumedFat, 4, accuracy: 0.001)
        XCTAssertEqual(totals.consumedCarbs, 60, accuracy: 0.001)
    }

    func test_from_twoEntries_sumsAllMacros() {
        let a = makeEntry(kcal: 200, p: 10, f: 5, c: 30)
        let b = makeEntry(kcal: 150, p: 6, f: 3, c: 20)
        let totals = DailyTotals.from(entries: [a, b])
        XCTAssertEqual(totals.consumedKcal, 350, accuracy: 0.001)
        XCTAssertEqual(totals.consumedProtein, 16, accuracy: 0.001)
        XCTAssertEqual(totals.consumedFat, 8, accuracy: 0.001)
        XCTAssertEqual(totals.consumedCarbs, 50, accuracy: 0.001)
    }

    func test_dailyMacroTotals_emptyEntries_returnsAllNil() {
        let totals = DailyMacroTotals.from(entries: [])
        XCTAssertNil(totals.consumedProtein)
        XCTAssertNil(totals.consumedFat)
        XCTAssertNil(totals.consumedCarbs)
    }

    func test_dailyMacroTotals_allZeroMacros_returnsAllNil_perSpec7_1() {
        let entry = makeEntry(kcal: 100, p: 0, f: 0, c: 0)
        let totals = DailyMacroTotals.from(entries: [entry])
        XCTAssertNil(totals.consumedProtein)
        XCTAssertNil(totals.consumedFat)
        XCTAssertNil(totals.consumedCarbs)
    }

    func test_dailyMacroTotals_nonZeroMacros_returnsSums() {
        let a = makeEntry(kcal: 200, p: 10, f: 5, c: 25)
        let b = makeEntry(kcal: 100, p: 5, f: 2, c: 15)
        let totals = DailyMacroTotals.from(entries: [a, b])
        XCTAssertEqual(totals.consumedProtein ?? 0, 15, accuracy: 0.001)
        XCTAssertEqual(totals.consumedFat ?? 0, 7, accuracy: 0.001)
        XCTAssertEqual(totals.consumedCarbs ?? 0, 40, accuracy: 0.001)
    }
}
