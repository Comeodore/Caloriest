import CaloriestShared
@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class FoodRepositoryTests: BaseTestCase {

    func test_assembleQuickAddInputs_assignsDocIDsToBothCopies_perSchema6() {
        let food = Food.makeMock()
        let entry = DiaryEntry.makeMock()

        let assembled = FoodRepository.assembleQuickAddInputs(
            food: food,
            foodId: "abc-food-id",
            diaryEntry: entry,
            diaryId: "xyz-diary-id"
        )

        XCTAssertEqual(assembled.food.id, "abc-food-id",
                       "CLAUDE.md §6: foods/{foodId} document layout — the FoodRepository must assign the " +
                           "Firestore-generated documentID to the Food's @DocumentID property BEFORE the " +
                           "WriteBatch.setData call so the round-tripped Food carries the same id as the doc ref.")
        XCTAssertEqual(assembled.diaryEntry.id, "xyz-diary-id",
                       "CLAUDE.md §6: diary/{entryId} document layout — same invariant for DiaryEntry's @DocumentID.")
    }

    func test_assembleQuickAddInputs_stitchesFoodIdWithFoodsPrefix_perSchema6() {
        let food = Food.makeMock()
        let entry = DiaryEntry.makeMock(foodId: nil)

        let assembled = FoodRepository.assembleQuickAddInputs(
            food: food,
            foodId: "abc-food-id",
            diaryEntry: entry,
            diaryId: "xyz-diary-id"
        )

        XCTAssertEqual(assembled.diaryEntry.foodId, "foods/abc-food-id",
                       "CLAUDE.md §7.2.6: 'WriteBatch creates both users/{uid}/foods/{newFoodId} and " +
                           "users/{uid}/diary/{newEntryId} — atomicity prevents the half-state diary points at a " +
                           "non-existent food'. The diary entry's foodId field carries the relative reference " +
                           "'foods/{foodId}' so future reads can resolve the food without knowing the uid scope. " +
                           "Spec source: FoodRepository.assembleQuickAddInputs line `diaryCopy.foodId = " +
                           "\"foods/\\(foodId)\"`. Without the 'foods/' prefix, the foodId would be ambiguous when " +
                           "Firestore later adds sibling subcollections (dishes/ingredients).")
    }

    func test_assembleQuickAddInputs_doesNotMutateInputArgs_perValueSemantics() {
        let originalFood = Food.makeMock()
        let originalEntry = DiaryEntry.makeMock(foodId: "old-food-ref")

        _ = FoodRepository.assembleQuickAddInputs(
            food: originalFood,
            foodId: "new-food-id",
            diaryEntry: originalEntry,
            diaryId: "new-diary-id"
        )

        XCTAssertNil(originalFood.id,
                     "Food is a value-type struct (CLAUDE.md §6 'Pure Swift structs with @DocumentID var id: String?'). " +
                         "assembleQuickAddInputs must not mutate the caller's Food — the production materializeAndLog " +
                         "still uses the original `food` parameter for logging after the assemble call.")
        XCTAssertNil(originalEntry.id,
                     "DiaryEntry value semantics — same invariant as Food.")
        XCTAssertEqual(originalEntry.foodId, "old-food-ref",
                       "Caller's diary entry's foodId stays untouched; only the assembled COPY carries the new " +
                           "'foods/new-food-id' value. A regression that mutated `inout` would silently corrupt " +
                           "callers that reuse the input variable.")
    }
}
