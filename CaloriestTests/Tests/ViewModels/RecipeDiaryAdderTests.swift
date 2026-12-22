import XCTest
@testable import Caloriest

@MainActor
final class RecipeDiaryAdderTests: BaseTestCase {

    private let day = CalendarDay(year: 2026, month: 12, day: 22)
    private let dish = Dish.makeMock(
        id: "dish-1",
        name: "Borscht",
        rawWeightG: 1500,
        totals: CachedMacros(kcal: 900, p: 40, f: 30, c: 110)
    )

    func test_wholeRecipe_landsInTheChosenMealAndDay() async {
        let repository = MockFoodRepository()
        let adder = RecipeDiaryAdder(foodRepository: repository)

        await adder.addWholeRecipe(dish, to: .dinner, on: day, uid: "user-1")

        let entry = repository.commitCartLastItems?.first
        XCTAssertEqual(repository.commitCartLastUid, "user-1")
        XCTAssertEqual(entry?.meal, .dinner)
        XCTAssertEqual(entry?.day, "2026-12-22")
        XCTAssertEqual(entry?.name, "Borscht")
        XCTAssertEqual(entry?.cachedMacros.kcal, 900)
        XCTAssertEqual(adder.addedMeal, .dinner)
        XCTAssertFalse(adder.isAdding)
    }

    func test_secondTap_whileTheFirstIsConfirmed_addsNothing() async {
        let repository = MockFoodRepository()
        let adder = RecipeDiaryAdder(foodRepository: repository)

        await adder.addWholeRecipe(dish, to: .dinner, on: day, uid: "user-1")
        await adder.addWholeRecipe(dish, to: .dinner, on: day, uid: "user-1")

        XCTAssertEqual(repository.commitCartCallCount, 1)
    }

    func test_failure_isTold_andCanBeTriedAgain() async {
        let repository = MockFoodRepository()
        repository.commitCartError = URLError(.notConnectedToInternet)
        let adder = RecipeDiaryAdder(foodRepository: repository)

        await adder.addWholeRecipe(dish, to: .lunch, on: day, uid: "user-1")

        XCTAssertNotNil(adder.failure)
        XCTAssertNil(adder.addedMeal)
        XCTAssertTrue(adder.isIdle)
    }
}
