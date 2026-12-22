import XCTest
@testable import Caloriest

@MainActor
final class EntryPreviewAmountTests: BaseTestCase {

    private let entry = DiaryEntry.makeMock(
        grams: 150, cachedMacros: CachedMacros(kcal: 300, p: 15, f: 6, c: 45), name: "Rice"
    )
    private let food = Food.makeMock(defaultServingG: 40)

    func test_longPress_showsTheEatenAmountFirst() {
        let card = FoodPreviewCard(entry: entry)
        XCTAssertEqual(card.displayedServing, "150 g")
        XCTAssertEqual(card.displayedKcal, 300)
    }

    func test_otherAmounts_stayAvailable() {
        let hundred = FoodPreviewCard(entry: entry, resolvedFood: food, basis: .per100)
        XCTAssertEqual(hundred.displayedServing, "100 g")
        XCTAssertEqual(hundred.displayedKcal, 200)
        let serving = FoodPreviewCard(entry: entry, resolvedFood: food, basis: .perPortion)
        XCTAssertEqual(serving.displayedServing, "Serving 40 g")
        XCTAssertEqual(serving.displayedKcal, 80)
    }

    func test_servingThatIsNotKnown_fallsBackToTheEatenAmount() {
        XCTAssertEqual(FoodPreviewCard(entry: entry, basis: .perPortion).displayedServing, "150 g")
    }

    func test_choices_nameEveryAmountOnce() {
        XCTAssertEqual(NutritionBasis.entryChoices(eatenGrams: 150, portionGrams: 40), [.eaten, .per100, .perPortion])
        XCTAssertEqual(NutritionBasis.entryChoices(eatenGrams: 100, portionGrams: 40), [.eaten, .perPortion])
        XCTAssertEqual(NutritionBasis.entryChoices(eatenGrams: 40, portionGrams: 40), [.eaten, .per100])
        XCTAssertEqual(NutritionBasis.entryChoices(eatenGrams: 100, portionGrams: nil), [.eaten])
        XCTAssertEqual(NutritionBasis.entryChoices(eatenGrams: 0, portionGrams: nil), [.per100])
    }

    func test_libraryProduct_keepsTheSwitchTheUserChose() {
        let card = FoodPreviewCard(food: food)
        XCTAssertNil(card.eaten)
        XCTAssertNil(card.chosenBasis)
    }
}
