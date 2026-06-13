import CaloriestShared
import XCTest

final class RecipeDeleteUndoFlowTests: MockSignedInUITest {

    override var extraArguments: [UITestLaunchArgument] {
        [.seedRecipesFixture]
    }

    override var extraEnvironment: [UITestLaunchEnvironment: String] {
        [.undoWindowMs: "8000"]
    }

    func test_swipeDeleteConfirm_thenUndo_restoresRecipeRow_perSpec5_1() {
        let recipes = RecipesTabScreen().open()
        softAssertTrue(
            recipes.recipeNameIsVisible("Sheet-Pan Garlic Chicken"),
            message: "Precondition: the seeded Sheet-Pan recipe renders at row 0 (name-ordered list)"
        )

        recipes.swipeRowAndTapDelete(at: 0)
        softAssertTrue(
            recipes.deleteAlertIsVisible,
            message: "recipes.md §5.1: trailing swipe → Delete asks for confirmation before scheduling"
        )
        softAssertTrue(
            recipes.deleteAlertKeepsHistoryMessageIsVisible,
            message: "recipes.md §5.1: the confirm copy is 'Past diary entries are kept.' — snapshots make deletion " +
                "orphan nothing"
        )
        recipes.confirmDeleteAlert()

        softAssertTrue(
            recipes.undoToastIsDisplayed,
            message: "recipes.md §5.1: confirming starts the 4-second undo toast"
        )
        softAssertTrue(
            recipes.recipeNameIsAbsent("Sheet-Pan Garlic Chicken", timeout: Wait.shortTimeout),
            message: "caloriest-undo-delete pattern: the row hides immediately while the deletion is pending"
        )

        recipes.tapUndo()
        softAssertTrue(
            recipes.recipeNameIsVisible("Sheet-Pan Garlic Chicken"),
            message: "recipes.md §5.1: Undo within the window restores the recipe row"
        )
        softAssertTrue(
            recipes.undoToastIsAbsent,
            message: "caloriest-undo-delete pattern: the toast dismisses once Undo consumes the pending deletion"
        )
        softAssertTrue(
            recipes.recipeSublineIsVisible("206 kcal / 100 g"),
            message: "The restored row keeps its spec-derived per-100 subline — nothing was committed to the store"
        )
    }

}

final class RecipeDeleteExpiryFlowTests: MockSignedInUITest {

    override var extraArguments: [UITestLaunchArgument] {
        [.seedRecipesFixture]
    }

    override var extraEnvironment: [UITestLaunchEnvironment: String] {
        [.undoWindowMs: "1500"]
    }

    func test_swipeDeleteConfirm_windowExpires_recipeStaysGone_perSpec5_1() {
        let recipes = RecipesTabScreen().open()
        softAssertTrue(
            recipes.recipeNameIsVisible("Sheet-Pan Garlic Chicken"),
            message: "Precondition: the seeded Sheet-Pan recipe renders"
        )

        recipes
            .swipeRowAndTapDelete(at: 0)
            .confirmDeleteAlert()
        softAssertTrue(
            recipes.undoToastIsDisplayed,
            message: "recipes.md §5.1: the undo toast appears right after confirmation"
        )

        softAssertTrue(
            recipes.undoToastIsAbsent,
            message: "recipes.md §5.1: with no Undo tap the toast dismisses when the (shortened 1.5 s) window expires"
        )
        softAssertTrue(
            recipes.recipeNameIsAbsent("Sheet-Pan Garlic Chicken"),
            message: "recipes.md §5.1: the expired window commits the deletion — the row never comes back"
        )
        softAssertTrue(
            recipes.recipeNameIsVisible("Vanilla latte"),
            message: "Only the deleted recipe is removed — the remaining fixture row survives the commit"
        )
    }
}
