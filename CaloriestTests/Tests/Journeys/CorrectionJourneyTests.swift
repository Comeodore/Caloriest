import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class CorrectionJourneyTests: JourneyTestCase {

    private func phoneWithCheeseInTheDiaryAndInARecipe() async throws -> LocalData {
        let data = try await makeData()
        let cheese = try await ownProduct("Cheese", per100g: CachedMacros(kcal: 100, p: 10, f: 2, c: 8), in: data)
        try await add([(cartItem(cheese), "200")], to: .lunch, on: yesterday, in: data)
        try await add([(cartItem(cheese), "150")], to: .breakfast, on: today, in: data)
        _ = try await saveRecipe("Pancakes", of: [(cheese, "300")], in: data)
        return data
    }

    private func editor(of entry: Caloriest.DiaryEntry, in data: LocalData) async -> EditEntryViewModel {
        let editor = EditEntryViewModel(
            entry: entry,
            diaryRepository: DiaryRepository(data: data),
            foodRepository: FoodRepository(data: data)
        )
        await editor.loadPortion(uid: uid)
        return editor
    }

    private func moveToDinnerAndCorrectTheCalories(updatingPastEntries: Bool, in data: LocalData) async throws {
        let entry = try await unwrapped(entries(on: today, in: data).first)
        let editor = await editor(of: entry, in: data)
        editor.meal = .dinner
        editor.setGramsFromText(250)
        let product = try unwrapped(editor.product, "The editor offers Edit product.")
        let form = try ProductFormViewModel(editing: product, foodId: unwrapped(product.id), foodRepository: FoodRepository(data: data))
        form.numbers.kcal = "200"
        XCTAssertTrue(form.asksAboutPastEntries)
        let saved = try await unwrapped(form.save(uid: uid, updatesPastEntries: updatingPastEntries))
        editor.adopt(saved)
        let isSaved = await editor.commit(uid: uid)
        XCTAssertTrue(isSaved)
    }

    private func assertKcal(
        today expectedToday: Double,
        yesterday expectedYesterday: Double,
        in data: LocalData,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        let todaysRows = await entries(on: today, in: data)
        let yesterdaysRows = await entries(on: yesterday, in: data)
        let library = await data.value(.libraryFoods)
        let recipes = await data.value(.recipes)
        XCTAssertEqual(todaysRows.map(\.meal), [.dinner], file: file, line: line)
        XCTAssertEqual(todaysRows.map(\.grams), [250], file: file, line: line)
        XCTAssertEqual(todaysRows.map(\.cachedMacros.kcal), [expectedToday], file: file, line: line)
        XCTAssertEqual(yesterdaysRows.map(\.cachedMacros.kcal), [expectedYesterday], file: file, line: line)
        XCTAssertEqual(library.map(\.per100g.kcal), [200], file: file, line: line)
        XCTAssertEqual(recipes.map(\.totals.kcal), [600], "A recipe counts with the corrected product.", file: file, line: line)
    }

    func test_editedEntryWithACorrectedProduct_updatingPastEntries_changesEveryDay() async throws {
        let data = try await phoneWithCheeseInTheDiaryAndInARecipe()

        try await moveToDinnerAndCorrectTheCalories(updatingPastEntries: true, in: data)

        await assertKcal(today: 500, yesterday: 400, in: data)
    }

    func test_editedEntryWithACorrectedProduct_keepingPastEntries_leavesTheDiaryAsItWasEaten() async throws {
        let data = try await phoneWithCheeseInTheDiaryAndInARecipe()

        try await moveToDinnerAndCorrectTheCalories(updatingPastEntries: false, in: data)

        await assertKcal(today: 250, yesterday: 200, in: data)
    }

    func test_newAmountAndNameOfARecipesEntry_areOneChange_andTheNameIsOnEveryDay() async throws {
        let data = try await phoneWithCheeseInTheDiaryAndInARecipe()
        let pancakes = try await unwrapped(data.value(.recipes).first)
        for day in [yesterday, today] {
            await add([(.recipe(pancakes), "")], to: .snacks, on: day, in: data)
        }
        let waiting = await data.value(.unsentChanges)
        let editor = try await editor(of: unwrapped(entries(on: yesterday, in: data).last), in: data)

        editor.setGramsFromText(150)
        editor.name = "Pancakes of my mother"
        let isSaved = await editor.commit(uid: uid)

        XCTAssertTrue(isSaved)
        let shown = await (entries(on: yesterday, in: data) + entries(on: today, in: data)).filter { $0.dishId != nil }
        XCTAssertEqual(shown.map(\.name), ["Pancakes of my mother", "Pancakes of my mother"])
        XCTAssertEqual(shown.map(\.grams), [150, 300], "Only the edited entry takes the new amount, the other is the whole recipe.")
        XCTAssertEqual(shown.map(\.cachedMacros.kcal), [150, 300], "The recipe has 100 kcal in 100 g.")
        let recipes = await data.value(.recipes)
        XCTAssertEqual(recipes.map(\.name), ["Pancakes of my mother"])
        let unsent = await data.value(.unsentChanges)
        XCTAssertEqual(unsent, waiting + 1, "The amount and the name are one change.")
    }

    func test_entryOfAReceivedRecipe_keepsTheNameItsAuthorGave_andTakesANewAmount() async throws {
        let data = try await phoneWithCheeseInTheDiaryAndInARecipe()
        let pancakes = try await unwrapped(data.value(.recipes).first)
        try await data.store.receiveWithoutServer(unwrapped(RowID.uuid(pancakes.id)), from: "Anna")
        await add([(.recipe(pancakes), "")], to: .snacks, on: today, in: data)
        let editor = try await editor(of: unwrapped(entries(on: today, in: data).last), in: data)
        XCTAssertFalse(editor.canBeRenamed, "Only the author names the recipe, so the editor does not ask for a name.")

        editor.setGramsFromText(150)
        let isSaved = await editor.commit(uid: uid)

        XCTAssertTrue(isSaved)
        let entry = await entries(on: today, in: data).last
        XCTAssertEqual(entry?.name, "Pancakes")
        XCTAssertEqual(entry?.cachedMacros.kcal, 150, "Half of the 300 g of 100 kcal each.")
    }
}
