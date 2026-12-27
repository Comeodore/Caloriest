import XCTest
@testable import Caloriest

@MainActor
final class RecipeShareViewModelTests: BaseTestCase {

    private let repository = MockSharedRecipeRepository()
    private let dishes: [Dish] = [.makeMock(name: "Soup"), .makeMock(name: "Stew")]

    func test_publish_givesTheLinkAndItsQRCode_forAllRecipes() async throws {
        let link = try XCTUnwrap(RecipeShareLinkBuilder.universalLink(token: "abc"))
        repository.inviteHandler = { _ in link }
        let vm = RecipeShareViewModel(dishes: dishes, repository: repository)
        XCTAssertEqual(vm.phase, .publishing)

        await vm.publish()

        XCTAssertEqual(vm.phase, .ready)
        XCTAssertEqual(vm.shareURL, link)
        XCTAssertNotNil(vm.qrImage)
        XCTAssertEqual(repository.invitedDishes.map(\.name), ["Soup", "Stew"])
    }

    func test_publish_offline_saysSo_andGivesNoLink() async {
        repository.inviteHandler = { _ in throw SharedRecipeError.request(.offline) }
        let vm = RecipeShareViewModel(dishes: dishes, repository: repository)

        await vm.publish()

        XCTAssertEqual(vm.phase, .failed(.request(.offline)))
        XCTAssertNil(vm.shareURL)
    }
}
