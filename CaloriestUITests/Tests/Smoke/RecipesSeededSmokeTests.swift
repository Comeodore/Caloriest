import CaloriestShared
import XCTest

final class RecipesSeededSmokeTests: MockSignedInUITest {

    override var extraArguments: [UITestLaunchArgument] {
        [.seedRecipesFixture]
    }

    func test_recipesList_showsRafRow_withWholePortionSubline_perSpec4Fixture() {
        let recipes = RecipesTabScreen().open()
        assertHittable(
            recipes.rootElement,
            message: "recipes.md §5.1: seeded Recipes tab must render the list"
        )
        softAssertTrue(
            recipes.recipeNameIsVisible("Vanilla latte"),
            message: "recipes.md §4: the fixed-liquid raf-fixture row (seeded as 'Vanilla latte') must be listed"
        )
        softAssertTrue(
            recipes.recipeSublineIsVisible("269 kcal · whole portion"),
            message: "recipes.md §5.1: a FIXED recipe's subline is '269 kcal · whole portion' — 269 is the §4 " +
                "hand-computed totals (2 + 207 + 60), never the per-100 figure"
        )
    }

    func test_recipesList_showsSheetPanRow_withPer100Subline_perSpec4Fixture() {
        let recipes = RecipesTabScreen().open()
        assertHittable(
            recipes.rootElement,
            message: "recipes.md §5.1: seeded Recipes tab must render the list"
        )
        softAssertTrue(
            recipes.recipeNameIsVisible("Sheet-Pan Garlic Chicken"),
            message: "recipes.md §4: the rescaled Sheet-Pan fixture row must be listed"
        )
        softAssertTrue(
            recipes.recipeSublineIsVisible("206 kcal / 100 g"),
            message: "recipes.md §5.1: a RESCALED recipe's subline is '206 kcal / 100 g' — 206 is the §4 " +
                "hand-computed 2266.4 × 100 / 1100, labelled per-100, never the whole-portion figure"
        )
        softAssertTrue(
            recipes.newRecipeCTAIsHittable,
            message: "recipes.md §5.1: the pinned 'New recipe' CTA tops the populated list"
        )
    }
}
