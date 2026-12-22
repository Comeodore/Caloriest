import XCTest
@testable import Caloriest

@MainActor
final class ProductFormNumbersTests: BaseTestCase {

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = true
    }

    private func form(_ prefill: ProductPrefill = ProductPrefill(name: "Granola")) -> ProductFormViewModel {
        ProductFormViewModel(prefill: prefill, foodRepository: MockFoodRepository())
    }

    private var known: ProductPrefill {
        ProductPrefill(name: "Granola", per100g: ProxyMacros(kcal: 433.33, protein: 9.87, fat: 15.04, carbs: 61.2))
    }

    func test_numbersFor100Grams_areKeptAsTyped() {
        let form = form()
        form.numbers = .init(kcal: "420", protein: "10", fat: "12.5", carbs: "65")
        XCTAssertEqual(form.per100g, CachedMacros(kcal: 420, p: 10, f: 12.5, c: 65))
    }

    func test_numbersForAServing_areStoredFor100Grams() async throws {
        let form = form()
        form.setBasis(.serving)
        form.setServingSize("40")
        form.numbers = .init(kcal: "180", protein: "4", fat: "6", carbs: "26")
        XCTAssertEqual(form.per100g, CachedMacros(kcal: 450, p: 10, f: 15, c: 65))
        let saved = await form.save(uid: "u")
        let item = try XCTUnwrap(saved).cartItem
        XCTAssertEqual(item.per100g.kcal, 450)
        XCTAssertEqual(item.portionGrams, 40, "The serving on the label is the serving of the product")
    }

    func test_caloriesAlone_areEnough() async throws {
        let form = form()
        XCTAssertEqual(form.problem, .noCalories)
        form.numbers.kcal = "250"
        XCTAssertNil(form.problem)
        let saved = await form.save(uid: "u")
        let item = try XCTUnwrap(saved).cartItem
        XCTAssertEqual(item.per100g, CachedMacros(kcal: 250, p: 0, f: 0, c: 0), "An installed version cannot read a missing number")
        XCTAssertTrue(item.per100g.areMacrosUnknown)
    }

    func test_water_mayHaveNoCalories() {
        let form = form()
        form.numbers.kcal = "0"
        XCTAssertNil(form.problem)
        XCTAssertFalse(form.per100g.areMacrosUnknown)
    }

    func test_greyedSave_namesTheFirstMissingThing() {
        let form = form(ProductPrefill())
        XCTAssertEqual(form.problem?.text, "Enter a name")
        form.details.name = "Granola"
        form.setBasis(.serving)
        XCTAssertEqual(form.problem?.text, "Enter the size of a serving")
        form.setServingSize("0.5")
        XCTAssertEqual(form.problem, .noServingSize)
        form.setServingSize("40")
        XCTAssertEqual(form.problem?.text, "Enter the calories")
        form.numbers.kcal = "180"
        XCTAssertNil(form.problem)
    }

    func test_typedNumbers_stayWhenOnlyTheAmountTheyAreForChanges() {
        let form = form()
        form.numbers.kcal = "180"
        form.setBasis(.serving)
        form.setServingSize("40")
        XCTAssertEqual(form.numbers.kcal, "180")
        XCTAssertEqual(form.per100g.kcal, 450)
    }

    func test_knownNumbers_areShownForTheServing_andLoseNothing() {
        let form = form(known)
        form.setBasis(.serving)
        form.setServingSize("4")
        form.setServingSize("40")
        XCTAssertEqual(form.numbers, .init(kcal: "173.3", protein: "3.9", fat: "6", carbs: "24.5"))
        XCTAssertEqual(form.per100g, CachedMacros(kcal: 433.33, p: 9.87, f: 15.04, c: 61.2))
        form.setBasis(.hundred)
        XCTAssertEqual(form.numbers.kcal, "433.3")
        XCTAssertEqual(form.per100g.kcal, 433.33)
    }

    func test_switchingTheAmount_isNotUnsavedWork() {
        let form = form(known)
        form.setBasis(.serving)
        form.setBasis(.hundred)
        XCTAssertFalse(form.hasUnsavedWork)
        form.numbers.fat = "14"
        XCTAssertTrue(form.hasUnsavedWork)
    }

    func test_unlikelyNumbers_areStillQuestioned() {
        let form = form()
        form.setBasis(.serving)
        form.setServingSize("20")
        form.numbers = .init(kcal: "120", protein: "10", fat: "8", carbs: "9")
        XCTAssertEqual(form.doubt, .macrosOverHundred(grams: 135))
    }

    func test_numbersKnownInPart_leaveTheRestEmpty() {
        let form = form(ProductPrefill(name: "Ham", per100g: ProxyMacros(kcal: nil, protein: 18, fat: nil, carbs: nil)))
        XCTAssertEqual(form.numbers, .init(kcal: "", protein: "18", fat: "", carbs: ""))
        XCTAssertEqual(form.problem, .noCalories)
    }
}
