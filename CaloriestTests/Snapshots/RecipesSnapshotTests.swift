import SwiftUI
import XCTest
@testable import Caloriest

final class RecipesSnapshotTests: SnapshotTestCase {

    func test_recipesTab_listsTheRecipesUnderTheHeader() async throws {
        try await seed(.full)
        let imports = ShareImportCoordinator()

        try await expectSnapshot(ofScreen: MainTabView(uid: uid).environment(imports), named: "recipes-list") { window in
            await self.pollUntil(timeout: 10) { !window.descendants(of: UITabBar.self).isEmpty }
            imports.finish()
        }
    }

    func test_recipeWhosePhotoCannotLoad_showsItsNameTheNumbersAndTheIngredients() async throws {
        try await seed(.full)
        let recipes = await LocalData.shared.value(.recipes)
        var omelette = try XCTUnwrap(recipes.first { $0.name == "Omelette" })
        omelette.imageURL = "http://127.0.0.1:9/photo.jpg"
        let detail = RecipeDetailView(dish: omelette, uid: uid, onEdit: {}, onShare: {}, onMissing: {})
        let route = try RecipeRoute.detail(dishId: XCTUnwrap(omelette.id))
        let opened = NavigationStack(path: .constant([route])) {
            Color.clear.navigationDestination(for: RecipeRoute.self) { _ in detail }
        }

        try await expectSnapshot(ofScreen: opened, named: "recipe-detail")
    }
}
