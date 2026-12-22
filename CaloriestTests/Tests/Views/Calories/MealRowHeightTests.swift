import SwiftUI
import XCTest
@testable import Caloriest

@MainActor
final class MealRowHeightTests: BaseTestCase {

    private let width: CGFloat = 343
    private let longName = "Сирок глазурований ванільний з начинкою «Варене згущене молоко» 23% преміум"

    private func height(name: String, proposed: CGFloat) -> CGFloat {
        let row = MealRow(entry: .makeMock(name: name, brand: "Яготинське"), uid: "u", dishes: []) { _ in }
            .environment(DiaryDeletionCoordinator())
        return UIHostingController(rootView: row).sizeThatFits(in: CGSize(width: width, height: proposed)).height
    }

    func test_longName_takesMoreThanOneLine() {
        XCTAssertGreaterThan(height(name: longName, proposed: 1000), height(name: "Milk", proposed: 1000))
    }

    func test_longName_keepsItsHeight_inARowMeasuredForAShorterName() {
        XCTAssertEqual(height(name: longName, proposed: 40), height(name: longName, proposed: 1000), accuracy: 0.5)
    }

    func test_shortName_givesBackTheRoomOfALongerOne() {
        XCTAssertLessThan(height(name: "Milk", proposed: 1000), 100)
    }
}
