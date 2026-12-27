import XCTest
@testable import Caloriest

@MainActor
final class RecipeImportViewModelTests: BaseTestCase {

    private let repository = MockSharedRecipeRepository()

    private func makeViewModel(_ standings: SharedRecipes.Standing...) -> RecipeImportViewModel {
        let offers = standings.map { SharedRecipes.Offer(standing: $0, dish: .makeMock()) }
        return RecipeImportViewModel(token: "abc", shared: SharedRecipes(offers: offers), repository: repository)
    }

    func test_newRecipe_isAdded() async {
        let vm = makeViewModel(.new)
        XCTAssertEqual(vm.state, .ready)
        XCTAssertNil(vm.note)

        let added = await vm.add()

        XCTAssertTrue(added)
        XCTAssertEqual(vm.state, .done)
        XCTAssertEqual(repository.acceptedTokens, ["abc"])
    }

    func test_nothingNew_saysWhy_andAddsNothing() async {
        let cases: [(vm: RecipeImportViewModel, note: String)] = [
            (makeViewModel(.added), "You already have this recipe."),
            (makeViewModel(.added, .added), "You already have these recipes."),
            (makeViewModel(.yours), "This is your recipe."),
            (makeViewModel(.yours, .yours), "These are your recipes.")
        ]

        for example in cases {
            XCTAssertEqual(example.vm.state, .done)
            XCTAssertEqual(example.vm.note, example.note)
            let added = await example.vm.add()
            XCTAssertFalse(added)
        }
        XCTAssertEqual(repository.acceptedTokens, [])
    }

    func test_failure_isShown_andCanBeTriedAgain() async {
        repository.acceptHandler = { _ in throw SharedRecipeError.request(.offline) }
        let vm = makeViewModel(.new)

        let failed = await vm.add()
        XCTAssertFalse(failed)
        XCTAssertEqual(vm.state, .failed(.request(.offline)))
        XCTAssertEqual(vm.note, "Connect to the internet, then try again.")

        repository.acceptHandler = nil
        let added = await vm.add()
        XCTAssertTrue(added)
        XCTAssertEqual(vm.state, .done)
    }
}
