import SwiftUI
import XCTest
@testable import Caloriest

@MainActor
final class HintFitTests: BaseTestCase {

    private static let oneLine = Font.system(size: 15, weight: .medium)
    private static let twoLines = Font.system(size: 13, weight: .medium)

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = true
    }

    private func size(of text: String, font: Font, width: CGFloat = .infinity) -> CGSize {
        UIHostingController(rootView: Text(text).font(font)).sizeThatFits(in: CGSize(width: width, height: .infinity))
    }

    private func assertFits(_ texts: [String], width: CGFloat, line: UInt = #line) {
        let twoLineHeight = size(of: "A\nA", font: Self.twoLines).height
        for text in texts where size(of: text, font: Self.oneLine).width > width {
            let widestWord = text.split(separator: " ").map { size(of: String($0), font: Self.twoLines).width }.max() ?? 0
            XCTAssertLessThanOrEqual(widestWord, width, "a word of \"\(text)\" is broken", line: line)
            let height = size(of: text, font: Self.twoLines, width: width).height
            XCTAssertLessThanOrEqual(height, twoLineHeight + 0.5, "\"\(text)\" needs a third line", line: line)
        }
    }

    private var atLeast: [String] {
        ["Enter at least 1\(nbsp)g", "Enter at least 1\(nbsp)ml"]
    }

    private var amounts: [String] {
        [false, true].flatMap { isLiquid in
            [NumericLimit.amount(isLiquid: isLiquid).message, FormHint.largestAmount(isLiquid: isLiquid).text]
        }
    }

    private var dailyTargetProblems: [DailyTargetEditorViewModel.Problem] {
        [.noCalories, .noMacro, .macrosOverCalories(9999), .macrosBelowMinimum(1500)]
    }

    private func noTarget(_ goal: Goal, _ kg: Double) throws -> String {
        let draft = OnboardingDraftViewModel()
        draft.goal = goal
        draft.currentKg = kg
        return try XCTUnwrap(draft.noTargetText)
    }

    func test_everyHint_fitsTheSystemBar() throws {
        assertFits([
            try noTarget(.lose, 30), try noTarget(.gain, 220),
            NumericLimit.dailyKcal.message, NumericLimit.macroGrams.message,
            NumericLimit.girth.message, "Enter at least 1 measurement",
            "Couldn't save. Try again.", "Raised to your safe minimum",
            "Enter your weight", "Enter your target weight", "Enter your height"
        ] + dailyTargetProblems.map(\.text), width: 104)
    }

    func test_everyHint_fitsTheHeadersOfTheFoodScreens() {
        assertFits(["Enter an amount", "Enter a name"] + atLeast + amounts, width: 121)
        assertFits(
            ["Enter a name", "Enter the serving size", "Enter the calories"]
                + [NumericLimit.productKcal.message, NumericLimit.macroGrams.message] + amounts,
            width: 158
        )
        assertFits(["Enter an amount", "Enter all amounts"] + atLeast + amounts, width: 224)
    }

    func test_everyHint_fitsTheHeadersOfTheRecipes() {
        assertFits(["Give the recipe a name"], width: 187)
        assertFits(
            ["Add at least one ingredient", "Enter the grams", "Enter the ml", "Up to 40 ingredients", "Couldn't save. Try again."]
                + [FormHint.alreadyInRecipe.text]
                + [false, true].flatMap {
                    [NumericLimit.ingredient(isLiquid: $0).message, NumericLimit.cookedWeight(isLiquid: $0).message]
                },
            width: 224
        )
        assertFits(
            [
                "This recipe was deleted", "Saved without the photo", "Saved with the old photo", "Up to 15 recipes at a time"
            ],
            width: 168
        )
    }

    func test_theDayOfDeletedMeasurements_fitsTheUndoToastOfTheNarrowestPhone() {
        let today = CalendarDay(year: 2026, month: 12, day: 30)
        let days = [today, today.adding(days: -1)] + [2025, 2026].flatMap { year in
            (1...12).map { CalendarDay(year: year, month: $0, day: 23) }
        }
        for day in days {
            let name = day.rowTitle(relativeTo: today)
            let toast = UndoToastOverlay(id: UUID(), name: name, onUndo: {}).fixedSize()
            let width = UIHostingController(rootView: toast).sizeThatFits(in: CGSize(width: CGFloat.infinity, height: .infinity)).width
            XCTAssertLessThanOrEqual(width, 375, "\"\(name)\" is cut")
        }
    }

    func test_everyHint_fitsTheHeaderOfTheOnboarding() throws {
        assertFits([
            "Choose your sex", "Choose how active you are", "Choose a goal", "Couldn't save. Try again.",
            try noTarget(.lose, 30), try noTarget(.gain, 220)
        ], width: 216)
    }
}
