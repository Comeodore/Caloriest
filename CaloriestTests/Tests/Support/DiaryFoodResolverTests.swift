import XCTest
@testable import Caloriest

@MainActor
final class DiaryFoodResolverTests: BaseTestCase {

    func test_isFresh_unresolved_concretePath_returnsFalse() {
        XCTAssertFalse(
            DiaryFoodResolver.Resolution.unresolved.isFresh(for: "foods/abc"),
            "Spec: .unresolved has never been resolved for any path, so it can never be fresh. Catches: a " +
                "mutant that pattern-matches .unresolved as trivially fresh instead of guarding it out first."
        )
    }

    func test_isFresh_unresolved_nilPath_returnsFalse() {
        XCTAssertFalse(
            DiaryFoodResolver.Resolution.unresolved.isFresh(for: nil),
            "Spec: .unresolved is never fresh regardless of the query, including for a nil path. Catches: a " +
                "mutant that special-cases nil to bypass the .resolved guard."
        )
    }

    func test_isFresh_resolved_matchingPath_returnsTrue() {
        let resolution = DiaryFoodResolver.Resolution.resolved(foodIdPath: "foods/abc", food: Food.makeMock())
        XCTAssertTrue(
            resolution.isFresh(for: "foods/abc"),
            "Spec: a resolution cached for \"foods/abc\" is fresh when queried with the same path — this is " +
                "what lets MealRow.prefetchFood skip a redundant refetch on re-render. Catches: an accidental " +
                "identity/pointer compare or a `!=` typo that would always report stale."
        )
    }

    func test_isFresh_resolved_matchingPath_withNilFood_returnsTrue_honestMissStaysFresh() {
        let resolution = DiaryFoodResolver.Resolution.resolved(foodIdPath: "foods/abc", food: nil)
        XCTAssertTrue(
            resolution.isFresh(for: "foods/abc"),
            "Spec: freshness keys off the path, not whether the food was actually found — an honest miss " +
                "(deleted Food doc) for a given path must still read as fresh for that same path, otherwise " +
                "MealRow.prefetchFood would refetch the same known-missing doc on every re-render. Catches: a " +
                "mutant that additionally requires `food != nil` to call itself fresh."
        )
    }

    func test_isFresh_resolved_differentPath_returnsFalse() {
        let resolution = DiaryFoodResolver.Resolution.resolved(foodIdPath: "foods/abc", food: Food.makeMock())
        XCTAssertFalse(
            resolution.isFresh(for: "foods/other"),
            "Spec: a resolution cached for one path must not be reported fresh for a different path — this is " +
                "what forces MealRow.prefetchFood to refetch when entry.foodId changes (row rebinding to a " +
                "different Food). Catches: an equality check that ignores the argument and always returns true."
        )
    }

    func test_isFresh_resolved_concretePath_queriedWithNil_returnsFalse() {
        let resolution = DiaryFoodResolver.Resolution.resolved(foodIdPath: "foods/abc", food: Food.makeMock())
        XCTAssertFalse(
            resolution.isFresh(for: nil),
            "Spec: a concrete cached path is never equal to a nil query — Optional<String> equality treats " +
                ".some(\"foods/abc\") and .none as distinct. Catches: an unwrap-with-default (e.g. `path == " +
                "(foodIdPath ?? path)`) that would vacuously match any nil query."
        )
    }

    func test_isFresh_resolved_nilPath_queriedWithNil_returnsTrue_unreachableViaPrefetchGuard() {
        let resolution = DiaryFoodResolver.Resolution.resolved(foodIdPath: nil, food: nil)
        XCTAssertTrue(
            resolution.isFresh(for: nil),
            "Derivation: isFresh compares Optional<String> equality, so nil == nil is true by the same rule " +
                "that makes a concrete path fresh for itself — the function has no special-cased nil branch. " +
                "This is provably safe despite looking odd in isolation: MealRow.prefetchFood's own guard " +
                "(`guard let foodId = entry.foodId, !foodId.isEmpty else { return }`) always exits BEFORE " +
                "isFresh is ever consulted when entry.foodId is nil/empty, so isFresh(for: nil) is never actually " +
                "invoked by that call site — a .resolved(foodIdPath: nil, ...) state can only be read via .food, " +
                "never via a live isFresh(for: nil) query. This test pins the pure function's honest behaviour " +
                "(no hidden nil special-case) so a future caller doesn't accidentally rely on nil-query staleness."
        )
    }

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
