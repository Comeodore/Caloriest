import XCTest
@testable import Caloriest

@MainActor
final class EditEntryViewModelTests: BaseTestCase {

    private func makeEntry(
        id: String = "entry-1",
        grams: Double = 100,
        cachedMacros: CachedMacros = CachedMacros(kcal: 200, p: 10, f: 5, c: 25),
        name: String = "Mock Food",
        foodId: String? = "foods/food-1"
    ) -> DiaryEntry {
        var entry = DiaryEntry.makeMock(
            foodId: foodId,
            grams: grams,
            cachedMacros: cachedMacros,
            name: name
        )
        entry.id = id
        return entry
    }

    func test_failedSave_isShown_andTheEditorStaysOpen() async {
        XCTContext.runActivity(named: "repo throws → commit returns false + saveError set") { _ in }
        let diaryRepo = MockDiaryRepository()
        diaryRepo.updateEntryHandler = { throw NSError(domain: "test", code: 500) }
        let entry = makeEntry(id: "e1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: diaryRepo, foodRepository: MockFoodRepository())

        let committed = await vm.commit(uid: "uid-1")

        XCTAssertFalse(committed,
                       "When updateEntry throws, commit must return false so the sheet stays open.")
        XCTAssertNotNil(vm.saveError,
                        "saveError must be set after failure so the View can surface an error state.")
    }

    func test_servingThatCouldNotBeSaved_doesNotFailTheEntry() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 100) }
        struct MetadataError: Error, LocalizedError {
            var errorDescription: String? {
                "metadata write failed"
            }
        }
        foodRepo.updateDefaultServingHandler = { _, _, _ in throw MetadataError() }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        await vm.loadPortion(uid: "u1")
        vm.setPortionText("300")

        let committed = await vm.commit(uid: "u1")
        await vm.portionPersistTask?.value

        XCTAssertTrue(committed,
                      "A failed portion write still returns overall success — a thrown updateDefaultServing must not " +
                          "fail commit(). Catches: the metadata error propagating and flipping the overall result to " +
                          "false after the diary entry was already saved.")
        XCTAssertNil(vm.saveError,
                     "The swallowed portion-write error must not surface as saveError — that surface is reserved " +
                         "for updateEntry failures. Catches: the portion error leaking into " +
                         "saveError and confusing the user about which write actually failed.")
    }

    func test_untouchedServing_isNotWritten() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 150000) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        await vm.loadPortion(uid: "u1")

        let committed = await vm.commit(uid: "u1")
        await vm.portionPersistTask?.value

        XCTAssertTrue(committed,
                      "Saving unrelated fields (name/grams unchanged here) must still succeed via updateEntry.")
        XCTAssertEqual(foodRepo.updateDefaultServingCallCount, 0,
                       "An untouched portion field never persists. Opening the screen for " +
                           "a food with defaultServingG=150000 seeds the display text clamped to 99999; saving WITHOUT " +
                           "ever touching the portion field must never call updateDefaultServing — otherwise every " +
                           "unrelated save (e.g. just fixing a typo in the name) would silently truncate the user's " +
                           "150000 g serving down to 99999. Catches: persistPortionEdit firing off " +
                           "portionLoad == .ready && !sameGrams(...) alone, without requiring portionEdited.")
    }

    func test_editedServing_isSavedAlsoWhenTheEditorIsGone() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 100) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        var vm: EditEntryViewModel? = EditEntryViewModel(
            entry: entry,
            diaryRepository: MockDiaryRepository(),
            foodRepository: foodRepo
        )
        await vm?.loadPortion(uid: "u1")
        vm?.setPortionText("300")

        _ = await vm?.commit(uid: "u1")
        let task = vm?.portionPersistTask
        XCTAssertNotNil(task, "Sanity precondition: an edit was made, so a task must have been spawned.")

        vm = nil

        await task?.value

        XCTAssertEqual(
            foodRepo.updateDefaultServingCallCount, 1,
            "The portion-persist Task captures plain values + the repository, NEVER self — releasing the VM must not " +
                "lose the in-flight write. Catches: the task closure capturing self (even weakly), which would make " +
                "the write silently vanish once the VM deallocates before the task runs."
        )
        XCTAssertEqual(foodRepo.updateDefaultServingLastFoodIdPath, "foods/food-1",
                       "The write that survives deallocation still carries the right foodIdPath.")
        XCTAssertEqual(foodRepo.updateDefaultServingLastGrams ?? -1, 300, accuracy: 0.001,
                       "...and the right (live clamped) grams.")
    }

    func test_clearedServing_isRemovedFromTheProduct_alsoAfterOtherEdits() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 330) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        await vm.loadPortion(uid: "u1")
        vm.setPortionText("250")
        _ = vm.commitPortionText()
        XCTAssertEqual(vm.committedPortion, 250, "Sanity: the valid edit 330→250 committed.")
        vm.setPortionText("0")
        _ = vm.commitPortionText()
        XCTAssertTrue(vm.portionChanged,
                      "Sanity (already covered): 250 ≠ seed 330, so the revert stays marked and portionChanged " +
                          "reads true.")

        vm.setPortionText("")
        _ = vm.commitPortionText()

        XCTAssertNil(vm.committedPortion,
                     "The explicit clear branch (the empty-text guard clause in commitPortionText) sets " +
                         "committedPortion to nil regardless of the prior revert history.")
        XCTAssertTrue(vm.portionChanged,
                      "The committed portion goes nil WITHOUT the clear branch touching portionEdited — " +
                          "portionChanged still reads edited && ready && !sameGrams(nil, 330) → true. Catches: the " +
                          "clear branch accidentally un-marking the edit, which would silently swallow the pending " +
                          "delete on commit.")

        let committed = await vm.commit(uid: "u1")
        await vm.portionPersistTask?.value

        XCTAssertTrue(committed, "Commit succeeds via updateEntry.")
        XCTAssertEqual(foodRepo.updateDefaultServingCallCount, 1,
                       "On Save/Add the delete must still fire — exactly one call, not zero (swallowed) and not more " +
                           "than one (double-fired).")
        XCTAssertNil(foodRepo.updateDefaultServingLastGrams,
                     "The write carries grams: nil, which clears the serving.")
    }
}
