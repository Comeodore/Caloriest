import XCTest
@testable import Caloriest

final class RowSwipeTests: BaseTestCase {

    func test_shortSwipe_closesAgain() {
        var swipe = RowSwipe()
        swipe.settle(at: -37)
        XCTAssertFalse(swipe.isOpen)
        XCTAssertEqual(swipe.offset, 0)
    }

    func test_longSwipe_leavesTheRowOpen_byTheWidthOfTheButton() {
        var swipe = RowSwipe()
        swipe.follow(-60)
        XCTAssertEqual(swipe.offset, -60, "The row follows the finger")
        swipe.settle(at: -60)
        XCTAssertTrue(swipe.isOpen)
        XCTAssertEqual(swipe.offset, -92)
    }

    func test_openRow_closes_whenItIsPulledBack() {
        var swipe = RowSwipe()
        swipe.settle(at: -92)
        swipe.follow(40)
        XCTAssertEqual(swipe.offset, -52, "The finger moves the row from where it stands")
        swipe.settle(at: 60)
        XCTAssertFalse(swipe.isOpen)
        XCTAssertEqual(swipe.offset, 0)
    }

    func test_close_forgetsTheFingerToo() {
        var swipe = RowSwipe()
        swipe.settle(at: -92)
        swipe.follow(-10)
        swipe.close()
        XCTAssertEqual(swipe, RowSwipe())
    }
}
