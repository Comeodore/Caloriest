import CaloriestShared
import XCTest

final class RecipeCreateRescaledFlowTests: MockSignedInUITest {

    override var extraArguments: [UITestLaunchArgument] {
        [.seedIngredientHistoryFixture]
    }

    func test_createRescaledRecipe_multiSelectFromHistory_cooked1100_listShows206Per100() {
        let nameStep = RecipesTabScreen()
            .open()
            .tapEmptyStateNewRecipe()

        nameStep.typeName("Sheet-Pan Garlic Chicken")
        let step2 = nameStep.tapNext()

        let selection = step2.tapAddIngredient()
        assertExists(
            selection.rootElement,
            message: "recipes.md §5.3: '+ Add ingredient' pushes the level-1 selection page over the seeded history"
        )
        selection
            .toggleIngredient(named: "Chicken Thigh Raw")
            .toggleIngredient(named: "Yellow Onion")
            .toggleIngredient(named: "Sweet Potato Raw")
            .toggleIngredient(named: "Olive Oil")
        softAssertTrue(
            selection.addIsEnabled,
            message: "PROTOTYPE_SPEC.md selection: a non-zero multi-select enables the header Add CTA"
        )
        selection.tapAdd()

        softAssertTrue(
            step2.rowNamedIsVisible("Chicken Thigh Raw", timeout: Wait.longTimeout),
            message: "recipes.md §5.3: Add appends ALL selected ingredients to the draft and pops back to step 2"
        )
        softAssertTrue(
            step2.rowNamedIsVisible("Olive Oil"),
            message: "recipes.md §5.3: the whole multi-selection lands, in history order"
        )

        step2
            .typeGrams("800", atRow: 0)
            .typeGrams("350", atRow: 1)
            .typeGrams("220", atRow: 2)
            .typeGrams("30", atRow: 3)
        softAssertTrue(
            step2.runningTotalContains("1400"),
            message: "recipes.md §4 Sheet-Pan fixture: raw weight 800 + 350 + 220 + 30 = 1400 g"
        )

        let review = step2.tapNext()
        review.typeCookedWeight("1100")
        softAssertTrue(
            review.deltaChipIsVisible("−300 g"),
            message: "PROTOTYPE_SPEC.md Step 3: cooked 1100 vs raw 1400 shows the SIGNED amber delta chip '−300 g' " +
                "(copy never presumes loss)"
        )
        softAssertTrue(
            review.previewOverlineIs("PER 100 G"),
            message: "recipes.md §5.2: a plausible cooked weight flips the preview from WHOLE PORTION to PER 100 G live"
        )
        softAssertTrue(
            review.previewHeroKcalIs("206"),
            message: "recipes.md §4 Sheet-Pan fixture: hero = 2266.4 × 100 / 1100 = 206.036… → '206', hand-computed " +
                "from the spec before running the app (UI TEST RULE #1)"
        )

        let list = review.tapSave()
        assertHittable(
            list.rootElement,
            message: "recipes.md §5.2: Save commits and returns to the list"
        )
        softAssertTrue(
            list.recipeNameIsVisible("Sheet-Pan Garlic Chicken"),
            message: "recipes.md §5.1: the saved rescaled recipe appears in the list"
        )
        softAssertTrue(
            list.recipeSublineIsVisible("206 kcal / 100 g"),
            message: "recipes.md §5.1: a rescaled recipe's subline reads '206 kcal / 100 g' per the §4 fixture"
        )
    }

    func test_keyboardIsolation_nameStepQwerty_ingredientsStepNumberPadOnly_perSpec5_0() {
        let nameStep = RecipesTabScreen()
            .open()
            .tapEmptyStateNewRecipe()
        nameStep.typeName("Keyboard Probe")
        softAssertTrue(
            nameStep.keyboardHasLetterKeys,
            message: "recipes.md §5.0: the Name leaf is QWERTY-only — letter keys must be present while typing the name"
        )

        let step2 = nameStep.tapNext()
        let selection = step2.tapAddIngredient()
        selection.toggleIngredient(named: "Olive Oil")
        selection.tapAdd()
        softAssertTrue(
            step2.rowNamedIsVisible("Olive Oil", timeout: Wait.longTimeout),
            message: "Precondition: the selected ingredient lands as a step-2 row"
        )

        step2.focusGramsField(atRow: 0)
        softAssertTrue(
            step2.keyboardIsNumberPadOnly,
            message: "recipes.md §5.0 keyboard isolation: 'Step 2 · Ingredients — numberPad only' — focusing a grams " +
                "chip must present digit keys and NO letter keys (one screen, at most one keyboard type)"
        )
    }
}
