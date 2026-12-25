import SwiftUI
import XCTest
@testable import Caloriest

@MainActor
final class AnimatedNumberWidthTests: BaseTestCase {

    private func width(of kg: Double) -> CGFloat {
        let number = AnimatedNumber(
            value: kg,
            font: AppFont.heroRemaining,
            kerning: -0.6,
            opticalFont: AppUIFont.heroNumber
        ) { Quantity.tenths($0) }
        return UIHostingController(rootView: number).sizeThatFits(in: CGSize(width: 400, height: 200)).width
    }

    func test_width_changesOnlyWithTheNumberOfDigits() {
        let twoDigits = width(of: 88.8)
        XCTAssertGreaterThan(twoDigits, 0)
        for kg in [71.1, 79.9, 80.0, 84.4, 99.9] {
            XCTAssertEqual(width(of: kg), twoDigits, accuracy: 0.01, "\(kg)")
        }

        let threeDigits = width(of: 100.0)
        XCTAssertGreaterThan(threeDigits, twoDigits)
        XCTAssertEqual(width(of: 111.1), threeDigits, accuracy: 0.01)
    }
}
