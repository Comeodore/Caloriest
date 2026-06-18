import XCTest
@testable import Caloriest

@MainActor
final class RecipeImportViewModelTests: BaseTestCase {

    private func makeDish(name: String = "Test Dish") -> Dish {
        Dish.makeMock(name: name)
    }

    func test_recipeImportVM_happyPath_stateIsDoneWithCorrectAddedAndTotal_expectedFromSpec() async {
        let mock = MockDishRepository()
        mock.importDishesHandler = { _, _, _ in 1 }
        let vm = RecipeImportViewModel(repository: mock)
        let incoming = [makeDish(name: "Borscht"), makeDish(name: "Varenyky")]

        await vm.importDishes(incoming, existing: [], uid: "uid-test")

        if case let .done(added, total) = vm.state {
            XCTAssertEqual(
                total,
                2,
                "Spec §7.8 RecipeImportViewModel: total == dishes.count (the decoded count passed in). " +
                    "This is the denominator for '2 of N already in library'. " +
                    "Mutant: total set to added instead of dishes.count → skipped count always shown as 0."
            )
            XCTAssertEqual(
                added,
                1,
                "Spec §7.8: added == importDishes return value (post-dedupe written count). " +
                    "The mock is configured to return 1 (one dish already in library, one written). " +
                    "Mutant: added set to total → '1 already in library' never shown."
            )
        } else {
            XCTFail("Expected .done after successful import; got \(vm.state)")
        }
    }

    func test_recipeImportVM_happyPath_allAdded_stateIsDoneAddedEqualsTotal_expectedFromSpec() async {
        let mock = MockDishRepository()
        mock.importDishesHandler = { dishes, _, _ in dishes.count }
        let vm = RecipeImportViewModel(repository: mock)
        let incoming = [makeDish(name: "A"), makeDish(name: "B"), makeDish(name: "C")]

        await vm.importDishes(incoming, existing: [], uid: "uid-test")

        if case let .done(added, total) = vm.state {
            XCTAssertEqual(
                added,
                3,
                "Spec §7.8: when all dishes are new (no dedupe collision), added == total == 3. " +
                    "Mutant: added hard-coded to 0 → result text always shows 'already in library'."
            )
            XCTAssertEqual(
                total,
                3,
                "Spec §7.8: total is always dishes.count regardless of deduplication result. " +
                    "Mutant: total decremented by skipped count inside VM (should happen only in UI text)."
            )
        } else {
            XCTFail("Expected .done after import with no collisions; got \(vm.state)")
        }
    }

    func test_recipeImportVM_allAlreadyInLibrary_stateIsDoneAddedZero_expectedFromSpec() async {
        let mock = MockDishRepository()
        mock.importDishesHandler = { _, _, _ in 0 }
        let vm = RecipeImportViewModel(repository: mock)
        let incoming = [makeDish(name: "Existing Dish")]

        await vm.importDishes(incoming, existing: [makeDish(name: "Existing Dish")], uid: "uid-test")

        if case let .done(added, total) = vm.state {
            XCTAssertEqual(
                added,
                0,
                "Spec §7.8: when all incoming dishes collide with the library, importDishes returns 0; " +
                    "the VM must propagate this as added=0 (not silently upgrade to 1). " +
                    "Mutant: added = max(result, 1) to avoid 'Added 0' → spec violation."
            )
            XCTAssertEqual(
                total,
                1,
                "Spec §7.8: total == dishes.count == 1 even though nothing was written. " +
                    "Mutant: total set to added (0) → result text shows '0 already in library' instead of '1 already'."
            )
        } else {
            XCTFail("Expected .done(added: 0, total: 1); got \(vm.state)")
        }
    }

    func test_recipeImportVM_repositoryThrows_stateIsFailed_expectedFromSpec() async {
        struct FakeImportError: Error {}
        let mock = MockDishRepository()
        mock.importDishesHandler = { _, _, _ in throw FakeImportError() }
        let vm = RecipeImportViewModel(repository: mock)

        await vm.importDishes([makeDish()], existing: [], uid: "uid-test")

        XCTAssertEqual(
            vm.state,
            .failed,
            "Spec §7.8: any thrown error from importDishes must result in state == .failed. " +
                "The VM catches and maps it so the UI can surface a retry option. " +
                "Mutant: error is swallowed → state stays .importing, sheet spinner never resolves."
        )
    }

    func test_recipeImportVM_emptyDishesInput_stateIsFailed_expectedFromSpec() async {
        let mock = MockDishRepository()
        let vm = RecipeImportViewModel(repository: mock)

        await vm.importDishes([], existing: [], uid: "uid-test")

        XCTAssertEqual(
            vm.state,
            .failed,
            "Spec §7.8: calling importDishes with an empty array is a caller error — the VM guards against it " +
                "and sets state .failed (the import sheet has no dishes to show). " +
                "Mutant: guard removed → repository called with [] → state .done(added:0, total:0) is misleading."
        )
        XCTAssertEqual(
            mock.importDishesCallCount,
            0,
            "Spec §7.8: when dishes is empty the repository must NOT be called — guard fires first. " +
                "Mutant: repository.importDishes([]) called → an empty Firestore WriteBatch is dispatched."
        )
    }

    func test_recipeImportVM_initialState_isReady_expectedFromSpec() {
        let mock = MockDishRepository()
        let vm = RecipeImportViewModel(repository: mock)

        XCTAssertEqual(
            vm.state,
            .ready,
            "Spec §7.8: RecipeImportViewModel starts in .ready so the import sheet renders the Add button " +
                "as enabled before the user taps it. " +
                "Mutant: initial state .importing → Add button is disabled from the start."
        )
    }

    func test_recipeImportVM_repositoryCalledOnce_expectedFromSpec() async {
        let mock = MockDishRepository()
        mock.importDishesHandler = { _, _, _ in 1 }
        let vm = RecipeImportViewModel(repository: mock)

        await vm.importDishes([makeDish()], existing: [], uid: "uid-test")

        XCTAssertEqual(
            mock.importDishesCallCount,
            1,
            "Spec §7.8: a single importDishes call on the VM must invoke repository.importDishes exactly once. " +
                "Mutant: VM retries on success → importDishes called twice, writing duplicates."
        )
    }

    func test_recipeImportVM_repositoryReceivesCorrectUID_expectedFromSpec() async {
        let mock = MockDishRepository()
        mock.importDishesHandler = { _, _, _ in 0 }
        let vm = RecipeImportViewModel(repository: mock)

        await vm.importDishes([makeDish()], existing: [], uid: "uid-abc")

        XCTAssertEqual(
            mock.importDishesLastUid,
            "uid-abc",
            "Spec §7.8: the uid scopes the Firestore write to the correct user. " +
                "Mutant: VM passes a hard-coded uid → dishes written to wrong user's collection."
        )
    }

    func test_recipeImportVM_addedIsLessThanTotal_skippedMathIsCorrect_expectedFromSpec() async {
        let mock = MockDishRepository()
        mock.importDishesHandler = { _, _, _ in 2 }
        let vm = RecipeImportViewModel(repository: mock)
        let incoming = [makeDish(name: "A"), makeDish(name: "B"), makeDish(name: "C"), makeDish(name: "D"), makeDish(name: "E")]

        await vm.importDishes(incoming, existing: [], uid: "uid-test")

        if case let .done(added, total) = vm.state {
            let skipped = total - added
            XCTAssertEqual(
                skipped,
                3,
                "Spec §7.8: 5 incoming, 2 written → skipped = total − added = 5 − 2 = 3. " +
                    "The view renders 'Added 2 · 3 already in your library'. " +
                    "Mutant: total set to added instead of dishes.count → skipped = 0, misleading UI."
            )
        } else {
            XCTFail("Expected .done; got \(vm.state)")
        }
    }
}
