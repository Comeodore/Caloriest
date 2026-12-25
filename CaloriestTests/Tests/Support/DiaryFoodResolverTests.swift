import XCTest
@testable import Caloriest

@MainActor
final class DiaryFoodResolverTests: BaseTestCase {

    func test_food_unresolved_returnsNil() {
        XCTAssertNil(
            DiaryFoodResolver.Resolution.unresolved.food,
            "Spec: .unresolved has no cached Food. Catches: a default-constructed placeholder Food leaking " +
                "through the accessor instead of nil."
        )
    }

    func test_food_resolved_withFood_returnsFood() {
        let food = Food.makeMock(name: "Oatmeal")
        let resolution = DiaryFoodResolver.Resolution.resolved(foodIdPath: "foods/abc", food: food)
        XCTAssertEqual(
            resolution.food,
            food,
            "Spec: .resolved carries the fetched Food through unchanged. Catches: the accessor returning a " +
                "different associated value or dropping it."
        )
    }

    func test_food_resolved_withNilFood_returnsNil_honestMiss() {
        let resolution = DiaryFoodResolver.Resolution.resolved(foodIdPath: "foods/abc", food: nil)
        XCTAssertNil(
            resolution.food,
            "Spec: an honest miss (Food doc deleted/missing) stores nil and .food must surface nil, never a " +
                "fabricated placeholder. Catches: a `?? Food.makeMock()`-style fallback that would hide the miss."
        )
    }
}
