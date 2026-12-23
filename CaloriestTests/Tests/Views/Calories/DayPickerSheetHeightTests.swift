import SwiftUI
import XCTest
@testable import Caloriest

@MainActor
final class DayPickerSheetHeightTests: BaseTestCase {

    func test_sheet_isJustHighEnoughForItsContent() {
        let sheet = DayPickerSheet(uid: "u1", selected: CalendarDay(year: 2026, month: 11, day: 15)) { _ in }
            .environment(DayClock())
        let needed = UIHostingController(rootView: sheet).sizeThatFits(in: CGSize(width: 402, height: 0)).height
        XCTAssertLessThanOrEqual(needed, DayPickerSheet.height)
        XCTAssertEqual(needed, DayPickerSheet.height, accuracy: 2)
    }
}
