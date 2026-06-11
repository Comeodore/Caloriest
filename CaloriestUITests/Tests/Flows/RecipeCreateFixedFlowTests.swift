import CaloriestShared
import XCTest

final class RecipeCreateFixedFlowTests: MockSignedInUITest {

    override var extraArguments: [UITestLaunchArgument] {
        [.mockFoodSearchResults]
    }

    func test_createFixedLiquidRecipe_viaNewIngredientSearch_listShows269WholePortion() {
        let nameStep = RecipesTabScreen()
            .open()
            .tapEmptyStateNewRecipe()

        nameStep
            .typeName("Raf")
            .setLiquidOn()
        let step2 = nameStep.tapNext()
        assertExists(
            step2.rootElement,
            message: "PROTOTYPE_SPEC.md: Next pushes Step 2 · Ingredients"
        )

        addIngredientViaSearch(from: step2, query: "Espresso", resultName: "Espresso")
        softAssertTrue(
            step2.rowNamedIsVisible("Espresso"),
            message: "recipes.md §5.3: a search pick unwinds straight to step 2 and inserts the row"
        )
        addIngredientViaSearch(from: step2, query: "Cream", resultName: "Cream 20%")
        softAssertTrue(
            step2.rowNamedIsVisible("Cream 20%"),
            message: "recipes.md §5.3: the second pick lands as its own row"
        )
        addIngredientViaSearch(from: step2, query: "Vanilla", resultName: "Vanilla Sugar")
        softAssertTrue(
            step2.rowNamedIsVisible("Vanilla Sugar"),
            message: "recipes.md §5.3: the third pick lands as its own row"
        )

        step2
            .typeGrams("40", atRow: 0)
            .typeGrams("100", atRow: 1)
            .typeGrams("15", atRow: 2)
        softAssertTrue(
            step2.runningTotalContains("269"),
            message: "recipes.md §4 Раф fixture: the running total reflects the hand-computed 269 kcal " +
                "(2 + 207 + 60) once all grams are typed"
        )
        softAssertTrue(
            step2.runningTotalContains("155"),
            message: "recipes.md §4 Раф fixture: the raw weight 40 + 100 + 15 = 155 shows in the running total"
        )

        let review = step2.tapNext()
        assertExists(
            review.rootElement,
            message: "PROTOTYPE_SPEC.md: Next pushes Step 3 · Review"
        )
        softAssertTrue(
            review.previewOverlineIs("WHOLE PORTION · 155 ML"),
            message: "recipes.md §5.2 + PROTOTYPE_SPEC.md Step 3: a FIXED liquid recipe previews " +
                "'WHOLE PORTION · <raw> ML' — the Liquid switcher drives ml units everywhere the dish quantity shows"
        )
        softAssertTrue(
            review.previewHeroKcalIs("269"),
            message: "recipes.md §4: the fixed-mode hero is the whole-portion 269 kcal, decided from the spec " +
                "fixture before running the app (UI TEST RULE #1)"
        )

        let list = review.tapSave()
        assertHittable(
            list.rootElement,
            message: "recipes.md §5.2: Save commits the batch and closes the builder back to the list"
        )
        softAssertTrue(
            list.recipeNameIsVisible("Raf"),
            message: "recipes.md §5.1: the saved recipe appears in the list"
        )
        softAssertTrue(
            list.recipeSublineIsVisible("269 kcal · whole portion"),
            message: "recipes.md §5.1: a fixed recipe's row subline reads '269 kcal · whole portion' — " +
                "the §4 hand-computed headline, not a per-100 figure"
        )
    }

    private func addIngredientViaSearch(
        from step2: RecipeIngredientsStepScreen,
        query: String,
        resultName: String
    ) {
        let search = step2
            .tapAddIngredient()
            .tapFindNew()
        search.search(query)
        softAssertTrue(
            search.dbResultIsListed(resultName),
            message: "recipes.md §5.3 level 2: the proxy search lists '\(resultName)' in the database section"
        )
        search.tapDBResult(named: resultName)
        softAssertTrue(
            step2.rowNamedIsVisible(resultName, timeout: Wait.longTimeout),
            message: "recipes.md §5.3: picking '\(resultName)' unwinds to step 2 and inserts the row with an " +
                "empty grams field"
        )
    }
}
