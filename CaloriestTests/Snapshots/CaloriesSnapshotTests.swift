import SwiftUI
import XCTest
@testable import Caloriest

final class CaloriesSnapshotTests: SnapshotTestCase {

    func test_todayWithFood_showsWhatIsLeftAndTheMealsAboveTheTabBar() async throws {
        try await seed(.full)

        try await expectSnapshot(ofScreen: MainTabView(uid: uid), named: "today-with-food")
    }

    func test_detailsOpen_showTheThreeMacrosUnderTheRing() async throws {
        try await seed(.full)
        SnapshotDefaults.set("heroDetailsExpanded", to: true)

        try await expectSnapshot(ofScreen: MainTabView(uid: uid), named: "details-open")
    }

    func test_emptyDay_showsFourMealsWithAddAndZeros() async throws {
        try await seed(.emptyToday)

        try await expectSnapshot(ofScreen: MainTabView(uid: uid), named: "empty-day")
    }

    func test_longNamesAndTotals_stayInsideTheCards() async throws {
        try await seed(.long)

        try await expectSnapshot(ofScreen: MainTabView(uid: uid), named: "long-names-and-totals")
    }

    func test_addSheet_coversTheDiaryWithTheProducts() async throws {
        try await seed(.full)
        let sheet = await AddFoodSheet(
            meal: .lunch,
            uid: uid,
            day: .today(),
            libraryFoods: LocalData.shared.value(.libraryFoods),
            dishes: LocalData.shared.value(.recipes),
            recentDiary: LocalData.shared.value(.recentDiary)
        )

        try await expectSnapshot(ofSheet: sheet, over: MainTabView(uid: uid), named: "add-sheet-products")
    }

    func test_entryEditor_showsTheAmountItsNumbersTheMealAndTheName() async throws {
        try await seed(.full)
        let diary = await LocalData.shared.value(.recentDiary)
        let entry = try XCTUnwrap(diary.first { $0.name == "Вівсяні пластівці" })
        let editor = EditEntryView(entry: entry, uid: uid) {}.presentationDetents([.large])

        try await expectSnapshot(ofSheet: editor, over: MainTabView(uid: uid), named: "entry-editor") { window in
            await self.hideTheKeyboard(in: window)
        }
    }

    func test_dateSheet_marksTheChosenDayAndToday_withDotsUnderTheDaysWithFood() async throws {
        try await seed(.full)
        let sheet = DayPickerSheet(selected: CalendarDay(year: 2026, month: 11, day: 12)) { _ in }

        try await expectSnapshot(ofSheet: sheet, over: MainTabView(uid: uid), named: "date-sheet")
    }

    private func hideTheKeyboard(in window: UIWindow) async {
        func isTyping() -> Bool {
            window.descendants(of: UITextField.self).contains(where: \.isFirstResponder)
        }
        await pollUntil(timeout: 10) { isTyping() }
        window.endEditing(true)
        await pollUntil(timeout: 10) { !isTyping() }
    }
}
