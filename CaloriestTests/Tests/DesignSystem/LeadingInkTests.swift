import UIKit
import XCTest
@testable import Caloriest

@MainActor
final class LeadingInkTests: BaseTestCase {

    func test_leadingInk_aOneStandsFurtherInThanAFour_inEveryBigNumberFont() {
        for font in [AppUIFont.heroNumber, AppUIFont.measureNumber, AppUIFont.paceNumber] {
            XCTAssertGreaterThan(font.leadingInk(of: "1"), font.leadingInk(of: "4"), "\(font.pointSize) pt")
        }
    }

    func test_leadingInk_dependsOnTheFirstDigitOnly() {
        let font = AppUIFont.heroNumber

        XCTAssertEqual(font.leadingInk(of: "1840"), font.leadingInk(of: "1"), accuracy: 0.0001)
        XCTAssertEqual(font.leadingInk(of: "4111"), font.leadingInk(of: "4"), accuracy: 0.0001)
    }

    func test_leadingInk_ofNoText_isZero() {
        XCTAssertEqual(AppUIFont.heroNumber.leadingInk(of: ""), 0)
    }

    func test_opticalShift_putsTheInkOfTheFirstDigitUnderTheCaption() {
        for font in [AppUIFont.heroNumber, AppUIFont.measureNumber, AppUIFont.paceNumber] {
            for digit in 0...9 {
                let ink = font.leadingInk(of: "\(digit)") + font.opticalShift(of: "\(digit)")
                XCTAssertEqual(ink, AppUIFont.captionStemInk, accuracy: 0.0001, "\(digit) at \(font.pointSize) pt")
            }
        }
    }

    func test_opticalShift_dependsOnTheFirstCharacterOnly() {
        let font = AppUIFont.heroNumber

        XCTAssertEqual(font.opticalShift(of: "1840"), font.opticalShift(of: "1"))
        XCTAssertEqual(font.opticalShift(of: "4111"), font.opticalShift(of: "4"))
        XCTAssertEqual(font.opticalShift(of: "87,0"), font.opticalShift(of: "8"))
        XCTAssertEqual(font.opticalShift(of: "100,0"), font.opticalShift(of: "1"))
    }
}
