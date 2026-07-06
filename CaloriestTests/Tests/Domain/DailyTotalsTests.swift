import CaloriestShared
import XCTest
@testable import Caloriest

@MainActor
final class DailyTotalsTests: BaseTestCase {

    private func makeEntry(kcal: Double, p: Double, f: Double, c: Double, meal: Meal = .breakfast) -> DiaryEntry {
        DiaryEntry(
            id: nil,
            day: "2026-05-27",
            meal: meal,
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

    func test_zero_constant_allFieldsAreZero() {
        let totals = DailyTotals.zero
        XCTAssertEqual(totals.consumedKcal, 0, accuracy: 0.001)
        XCTAssertEqual(totals.consumedProtein, 0, accuracy: 0.001)
        XCTAssertEqual(totals.consumedFat, 0, accuracy: 0.001)
        XCTAssertEqual(totals.consumedCarbs, 0, accuracy: 0.001)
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

    func test_from_meal_filtersToOnlySpecifiedMeal() {
        let breakfast = makeEntry(kcal: 300, p: 20, f: 10, c: 40, meal: .breakfast)
        let lunch = makeEntry(kcal: 500, p: 30, f: 20, c: 60, meal: .lunch)
        let totals = DailyTotals.from(entries: [breakfast, lunch], meal: .breakfast)
        XCTAssertEqual(totals.consumedKcal, 300, accuracy: 0.001)
        XCTAssertEqual(totals.consumedProtein, 20, accuracy: 0.001)
    }

    func test_from_meal_returnsZero_whenNoEntriesForThatMeal() {
        let breakfast = makeEntry(kcal: 300, p: 20, f: 10, c: 40, meal: .breakfast)
        let totals = DailyTotals.from(entries: [breakfast], meal: .dinner)
        XCTAssertEqual(totals.consumedKcal, 0, accuracy: 0.001)
    }

    func test_from_meal_other_aggregatesOtherSlotEntries() {
        let other = makeEntry(kcal: 100, p: 3, f: 2, c: 15, meal: .other)
        let totals = DailyTotals.from(entries: [other], meal: .other)
        XCTAssertEqual(totals.consumedKcal, 100, accuracy: 0.001)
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

    func test_dailyMacroTotals_allNil_constant_allNil() {
        let totals = DailyMacroTotals.allNil
        XCTAssertNil(totals.consumedProtein)
        XCTAssertNil(totals.consumedFat)
        XCTAssertNil(totals.consumedCarbs)
    }
}
