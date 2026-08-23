import XCTest
@testable import Caloriest

@MainActor
final class RecipeRouteTests: BaseTestCase {

    private func makeDraft() -> RecipeDraftViewModel {
        RecipeDraftViewModel(dishRepository: MockDishRepository(), imageRepository: MockRecipeImageRepository())
    }

    func test_isDetail_detailCase_isTrue() {
        XCTAssertTrue(
            RecipeRoute.detail(dishId: "dish-1").isDetail,
            "RecipeRoute.isDetail must be true for the .detail(dishId:) case — this drives " +
                "RecipesTabBody.detailRouteActive, which gates the tab-bar visibility and top scrim on the " +
                "recipe detail page. Catches: the pattern match failing to recognise the associated-value case."
        )
    }

    func test_isDetail_nameStepCase_isFalse() {
        XCTAssertFalse(
            RecipeRoute.nameStep(makeDraft()).isDetail,
            "Every builder route must report isDetail false; the builder and the detail page are mutually " +
                "exclusive routes on the same NavigationStack path. Catches: isDetail returning true unconditionally."
        )
    }

    func test_isDetail_ingredientsStepCase_isFalse() {
        XCTAssertFalse(RecipeRoute.ingredientsStep(makeDraft()).isDetail,
                       "Builder step .ingredientsStep is not the detail route.")
    }

    func test_isDetail_reviewStepCase_isFalse() {
        XCTAssertFalse(RecipeRoute.reviewStep(makeDraft()).isDetail,
                       "Builder step .reviewStep is not the detail route.")
    }

    func test_isDetail_ingredientSelectCase_isFalse() {
        XCTAssertFalse(RecipeRoute.ingredientSelect(makeDraft()).isDetail,
                       "Builder step .ingredientSelect is not the detail route.")
    }

    func test_isDetail_ingredientSearchCase_isFalse() {
        XCTAssertFalse(RecipeRoute.ingredientSearch(makeDraft(), seed: "espresso").isDetail,
                       "Builder step .ingredientSearch (with an associated seed string) is not the detail route — " +
                           "catches a pattern match that only matches the zero-payload cases.")
    }

    func test_isDetail_scanCase_isFalse() {
        XCTAssertFalse(RecipeRoute.scan(makeDraft()).isDetail,
                       "Builder step .scan is not the detail route.")
    }

    func test_pathContainsDetail_emptyPath_isFalse_mirrorsRecipesTabBodyDetailRouteActive() {
        let path: [RecipeRoute] = []
        XCTAssertFalse(
            path.contains(where: \.isDetail),
            "RecipesTabBody.detailRouteActive is 'path.contains(where: \\.isDetail)' — an empty path (root " +
                "recipe list) must never report the detail route as active."
        )
    }

    func test_pathContainsDetail_singleNameStepRoute_isFalse_mirrorsRecipesTabBodyDetailRouteActive() {
        let path: [RecipeRoute] = [.nameStep(makeDraft())]
        XCTAssertFalse(
            path.contains(where: \.isDetail),
            "Mirrors RecipesTabBody.detailRouteActive = path.contains(where: \\.isDetail): a path holding only " +
                "the builder's name step must not activate the detail-presented state (which would hide the " +
                "tab bar's top scrim per MainTabView.recipeDetailPresented)."
        )
    }

    func test_pathContainsDetail_singleDetailRoute_isTrue_mirrorsRecipesTabBodyDetailRouteActive() {
        let path: [RecipeRoute] = [.detail(dishId: "x")]
        XCTAssertTrue(
            path.contains(where: \.isDetail),
            "Mirrors RecipesTabBody.detailRouteActive: pushing exactly one .detail(dishId:) route must flip " +
                "detailRouteActive true, which onDetailPresented(true) forwards to MainTabView to suppress the " +
                "top scrim while the detail page is on screen."
        )
    }

    func test_pathContainsDetail_detailBehindBuilderRoute_isTrue_perContainsSemantics() {
        let path: [RecipeRoute] = [.nameStep(makeDraft()), .detail(dishId: "x")]
        XCTAssertTrue(
            path.contains(where: \.isDetail),
            "contains(where:) must scan the WHOLE path, not just its first or last element — a detail route " +
                "anywhere on the stack (not only when it is the sole entry) still activates detailRouteActive. " +
                "Catches: a mutant that checks only path.first?.isDetail or path.last?.isDetail."
        )
    }
}
