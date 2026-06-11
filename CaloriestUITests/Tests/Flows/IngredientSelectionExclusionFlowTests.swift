import CaloriestShared
import XCTest

final class IngredientSelectionExclusionFlowTests: MockSignedInUITest {

    override var extraArguments: [UITestLaunchArgument] {
        [.seedIngredientHistoryFixture]
    }

    func test_selectionPage_hidesDraftMembers_includingUnderMatchingFilter_perSpec5_3() {
        let nameStep = RecipesTabScreen()
            .open()
            .tapEmptyStateNewRecipe()
        nameStep.typeName("Exclusion Probe")
        let step2 = nameStep.tapNext()

        let firstVisit = step2.tapAddIngredient()
        softAssertTrue(
            firstVisit.ingredientIsListed("Chicken Thigh Raw"),
            message: "Precondition: the seeded history lists Chicken Thigh Raw before it joins the draft"
        )
        firstVisit
            .toggleIngredient(named: "Chicken Thigh Raw")
            .tapAdd()
        softAssertTrue(
            step2.rowNamedIsVisible("Chicken Thigh Raw", timeout: Wait.longTimeout),
            message: "Precondition: the selection landed as a draft row"
        )

        let secondVisit = step2.tapAddIngredient()
        assertExists(
            secondVisit.rootElement,
            message: "recipes.md §5.3: re-opening the selection page over a non-empty draft"
        )
        softAssertTrue(
            secondVisit.ingredientIsAbsent("Chicken Thigh Raw"),
            message: "recipes.md §5.3: 'Already-in-the-recipe ingredients are EXCLUDED from the list' — the draft " +
                "member must not render at all; duplicates are impossible by construction"
        )
        softAssertTrue(
            secondVisit.ingredientIsListed("Yellow Onion"),
            message: "recipes.md §5.3: ingredients NOT in the draft keep rendering"
        )

        secondVisit.typeFilter("Chicken")
        softAssertTrue(
            secondVisit.ingredientIsAbsent("Chicken Thigh Raw"),
            message: "recipes.md §5.3: draft members don't render 'INCLUDING in filter results' — a filter that " +
                "matches the in-recipe ingredient must not resurrect it"
        )
        softAssertTrue(
            secondVisit.emptyStateIsVisible,
            message: "recipes.md §5.3 empty states: with the only match excluded, the filter no-match state shows " +
                "and keeps the Find-new row"
        )
        softAssertTrue(
            secondVisit.findNewRowIsHittable,
            message: "PROTOTYPE_SPEC.md selection: all three empty states keep the Find-new row"
        )
    }

    func test_selectionPage_neverShowsLibraryFoods_namespaceIsolation_perSpec1_2() {
        let nameStep = RecipesTabScreen()
            .open()
            .tapEmptyStateNewRecipe()
        nameStep.typeName("Isolation Probe")
        let selection = nameStep
            .tapNext()
            .tapAddIngredient()
        assertExists(
            selection.rootElement,
            message: "recipes.md §5.3: the selection page opens over the ingredient history"
        )
        softAssertTrue(
            selection.ingredientIsListed("Chicken Thigh Raw"),
            message: "Precondition: the ingredient-history fixture renders"
        )
        softAssertTrue(
            selection.ingredientIsAbsent("Mock Apple"),
            message: "recipes.md §1.2: 'Ingredients never mix with the food library' — the foods fixture catalog " +
                "(Mock Apple et al.) must never surface on the ingredient selection page"
        )
        softAssertTrue(
            selection.ingredientIsAbsent("Mock Milk"),
            message: "recipes.md §1.2 namespace isolation: no library FOOD fixture leaks into the ingredient list"
        )
    }
}
