import CaloriestShared
import XCTest

final class RecipesSmokeTests: MockSignedInUITest {

    func test_recipesTab_isReachable_showsEmptyStateWithNewRecipeCTA() {
        let recipes = RecipesTabScreen().open()
        assertHittable(
            recipes.rootElement,
            message: "recipes.md §5.1: Recipes is the third main tab — it must be reachable from the native tab bar"
        )
        softAssertTrue(
            recipes.titleIsVisible,
            message: "recipes.md §5.1: the tab carries the 'Recipes' title"
        )
        softAssertTrue(
            recipes.emptyStateIsVisible,
            message: "recipes.md §5.1: with no recipes the full-tab hero empty state renders"
        )
        softAssertTrue(
            recipes.emptyNewRecipeCTAIsHittable,
            message: "recipes.md §5.1: the empty state carries a hittable 'New recipe' CTA"
        )
        softAssertTrue(
            recipes.keyboardIsAbsent,
            message: "recipes.md §5.0 keyboard isolation: the Recipes tab (list) presents NO keyboard"
        )
    }

    func test_recipesBuilder_nameStep_opensWithNameFieldAndLiquidToggle() {
        let nameStep = RecipesTabScreen()
            .open()
            .tapEmptyStateNewRecipe()
        assertExists(
            nameStep.rootElement,
            message: "PROTOTYPE_SPEC.md: 'New recipe' opens Step 1 · Name of the 3-step builder"
        )
        softAssertTrue(
            nameStep.nameFieldIsVisible,
            message: "PROTOTYPE_SPEC.md Step 1: the name field (60-char cap) is the screen's primary control"
        )
        softAssertTrue(
            nameStep.liquidToggleIsVisible,
            message: "recipes.md §1.2: 'isLiquid is in v1 as a switcher on the recipe-name screen'"
        )
        softAssertTrue(
            nameStep.nextIsDisabled,
            message: "PROTOTYPE_SPEC.md Step 1: 'Next needs a non-empty name' — fresh draft starts gated"
        )
        nameStep.typeName("Smoke")
        softAssertTrue(
            nameStep.nextIsEnabled,
            message: "PROTOTYPE_SPEC.md Step 1: a typed name unlocks Next"
        )
    }

    func test_recipesBuilder_ingredientsStep_reachable_withAddIngredientRow() {
        let step2 = RecipesTabScreen()
            .open()
            .tapEmptyStateNewRecipe()
            .typeName("Smoke")
            .tapNext()
        assertExists(
            step2.rootElement,
            message: "PROTOTYPE_SPEC.md: Next on Step 1 pushes Step 2 · Ingredients"
        )
        softAssertTrue(
            step2.addIngredientIsHittable,
            message: "recipes.md §5.2: the dashed '+ Add ingredient' row is the step's entry to selection"
        )
        softAssertFalse(
            step2.nextIsEnabled,
            message: "recipes.md §5.4: 'A recipe cannot be saved with zero ingredients' — Next stays gated"
        )
    }

    func test_ingredientSelection_opens_withFindNewRow_andEmptyHistoryState() {
        let selection = RecipesTabScreen()
            .open()
            .tapEmptyStateNewRecipe()
            .typeName("Smoke")
            .tapNext()
            .tapAddIngredient()
        assertExists(
            selection.rootElement,
            message: "recipes.md §5.3: '+ Add ingredient' pushes the level-1 ingredient selection page"
        )
        softAssertTrue(
            selection.findNewRowIsHittable,
            message: "PROTOTYPE_SPEC.md selection: 'Find new ingredient' is pinned and present in every state"
        )
        softAssertTrue(
            selection.emptyStateIsVisible,
            message: "recipes.md §5.3 empty states: empty history shows 'Nothing here yet' and keeps the Find-new row"
        )
        softAssertFalse(
            selection.addIsEnabled,
            message: "PROTOTYPE_SPEC.md selection: header CTA Add is disabled at zero selection"
        )
    }

    func test_ingredientScan_onSimulator_showsUnsupportedState() {
        let scan = RecipesTabScreen()
            .open()
            .tapEmptyStateNewRecipe()
            .typeName("Smoke")
            .tapNext()
            .tapAddIngredient()
            .tapFindNew()
            .tapScanChip()
        assertExists(
            scan.rootElement,
            message: "recipes.md §5.3 level 2: the scan chip pushes the camera screen"
        )
        softAssertTrue(
            scan.unsupportedStateIsVisible,
            message: "CLAUDE.md §7.2.2 pattern: DataScannerViewController.isSupported is false on Simulator — " +
                "the scan screen shows its unsupported state instead of a dead viewfinder"
        )
        softAssertTrue(
            scan.searchInsteadIsHittable,
            message: "The unsupported state offers the search-instead escape hatch"
        )
    }
}
