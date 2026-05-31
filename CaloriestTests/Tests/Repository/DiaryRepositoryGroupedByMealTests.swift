import CaloriestShared
import XCTest
@testable import Caloriest

@MainActor
final class DiaryRepositoryGroupedByMealTests: FirestoreTestCase {

    private var repo: DiaryRepository {
        DiaryRepository(db: testFirestore)
    }

    func test_groupedByMeal_emptyInput_returnsAllFourMealsWithEmptyBuckets_perSchema6() {
        let result = repo.groupedByMeal([])

        XCTAssertEqual(result.count, 4,
                       "CLAUDE.md §6: 'The fourth meal slot is named \"other\", not \"snacks\"' — the four meal " +
                           "slots are breakfast/lunch/dinner/other (Meal enum has 4 cases per CaloriestShared/Meal.swift). " +
                           "groupedByMeal must return one bucket per meal even when no entries exist, so the View can " +
                           "render the four MealSection rows unconditionally per CLAUDE.md §7.1 'date strip + " +
                           "morphing nutrition ring + 4 meal sections … in fixed order'.")
        XCTAssertEqual(result.map(\.meal), [.breakfast, .lunch, .dinner, .other],
                       "CLAUDE.md §7.1: 'in fixed order' — Meal.sortOrder defines breakfast=0, lunch=1, dinner=2, " +
                           "other=3 (CaloriestShared/Meal.swift:37-44). The DiaryRepository.groupedByMeal sort follows that order.")
        for bucket in result {
            XCTAssertTrue(bucket.entries.isEmpty,
                          "Empty input → every meal bucket is empty. Spec source: DiaryRepository.groupedByMeal " +
                              "line `(meal: meal, entries: buckets[meal] ?? [])` — the `?? []` provides the empty " +
                              "fallback for any meal absent from the input.")
        }
    }

    func test_groupedByMeal_threeEntries_oneInEachOfThreeMeals_returnsFourBucketsWithCorrectEntries_perSchema6() {
        let breakfast = DiaryEntry.makeMock(meal: .breakfast)
        let lunch = DiaryEntry.makeMock(meal: .lunch)
        let dinner = DiaryEntry.makeMock(meal: .dinner)

        let result = repo.groupedByMeal([breakfast, lunch, dinner])

        XCTAssertEqual(result.count, 4,
                       "CLAUDE.md §7.1: groupedByMeal always returns four buckets even when only three meals " +
                           "have entries — the View's empty-section rendering depends on this contract.")
        XCTAssertEqual(result[0].meal, .breakfast)
        XCTAssertEqual(result[0].entries.count, 1, "Breakfast bucket carries the one breakfast entry.")
        XCTAssertEqual(result[1].meal, .lunch)
        XCTAssertEqual(result[1].entries.count, 1, "Lunch bucket carries the one lunch entry.")
        XCTAssertEqual(result[2].meal, .dinner)
        XCTAssertEqual(result[2].entries.count, 1, "Dinner bucket carries the one dinner entry.")
        XCTAssertEqual(result[3].meal, .other)
        XCTAssertTrue(result[3].entries.isEmpty,
                      "CLAUDE.md §6: 'The fourth meal slot is named \"other\"' — with no .other entry in the input, " +
                          "the .other bucket is empty (not missing). Spec source: " +
                          "`buckets[meal] ?? []` fallback in groupedByMeal.")
    }

    func test_groupedByMeal_multipleEntriesInSameMeal_areAllInTheirBucket() {
        let breakfast1 = DiaryEntry.makeMock(meal: .breakfast, foodId: "f1")
        let breakfast2 = DiaryEntry.makeMock(meal: .breakfast, foodId: "f2")
        let breakfast3 = DiaryEntry.makeMock(meal: .breakfast, foodId: "f3")
        let lunch = DiaryEntry.makeMock(meal: .lunch, foodId: "f4")

        let result = repo.groupedByMeal([breakfast1, breakfast2, breakfast3, lunch])

        XCTAssertEqual(result[0].meal, .breakfast)
        XCTAssertEqual(result[0].entries.count, 3,
                       "CLAUDE.md §6: multiple diary entries per meal are common (a user logging breakfast " +
                           "across multiple foods). groupedByMeal must collect ALL entries with the same meal " +
                           "into one bucket. Spec source: `Dictionary(grouping: entries, by: \\.meal)`.")
        XCTAssertEqual(result[1].entries.count, 1,
                       "Lunch bucket carries only its one entry.")
        XCTAssertEqual(result[2].entries.count, 0, "Dinner bucket empty when no dinner entries in input.")
        XCTAssertEqual(result[3].entries.count, 0, "Other bucket empty when no other entries in input.")

        let breakfastFoodIds = Set(result[0].entries.compactMap(\.foodId))
        XCTAssertEqual(breakfastFoodIds, Set(["f1", "f2", "f3"]),
                       "groupedByMeal preserves all three breakfast entries by foodId — no dedupe, no loss.")
    }
}
