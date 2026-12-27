import XCTest
@testable import Caloriest

final class RowSwipeTests: BaseTestCase {

    private func makeSwipe(isOpen: Bool = false) -> RowSwipe {
        var swipe = RowSwipe()
        swipe.width = 400
        if isOpen { swipe.settle(at: -84) }
        return swipe
    }

    private func assertAtRest(_ swipe: RowSwipe, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(swipe.isOpen, message, file: file, line: line)
        XCTAssertFalse(swipe.isStretched, message, file: file, line: line)
        XCTAssertEqual(swipe.follow, 0, message, file: file, line: line)
        XCTAssertEqual(swipe.stretch, 0, message, file: file, line: line)
    }

    private func offset(of swipe: RowSwipe) -> CGFloat {
        swipe.follow + swipe.stretch
    }

    func test_shortSwipe_closesAgain() {
        var swipe = makeSwipe()
        swipe.settle(at: -16)
        assertAtRest(swipe)
    }

    func test_longSwipe_leavesTheRowOpen_byTheWidthOfTheButton() {
        var swipe = makeSwipe()
        swipe.follow(-60)
        XCTAssertEqual(offset(of: swipe), -60, "The row follows the finger")
        swipe.settle(at: -60)
        XCTAssertTrue(swipe.isOpen)
        XCTAssertEqual(offset(of: swipe), -84)
    }

    func test_openRow_closes_whenItIsPulledBack() {
        var swipe = makeSwipe(isOpen: true)
        swipe.follow(40)
        XCTAssertEqual(offset(of: swipe), -44, "The finger moves the row from where it stands")
        swipe.settle(at: 60)
        assertAtRest(swipe)
    }

    func test_fullSwipe_deletes_fromTheLineOn() {
        var past = makeSwipe()
        past.follow(-280)
        XCTAssertTrue(past.isStretched)
        XCTAssertEqual(past.settle(at: -280), .delete)

        var before = makeSwipe()
        before.follow(-279)
        XCTAssertFalse(before.isStretched)
        XCTAssertEqual(before.settle(at: -279), .open)
        XCTAssertEqual(offset(of: before), -84)
    }

    func test_fullSwipe_draggedBackBeforeLettingGo_doesNotDelete() {
        var swipe = makeSwipe()
        swipe.follow(-300)
        swipe.follow(-100)
        XCTAssertFalse(swipe.isStretched)
        XCTAssertEqual(swipe.settle(at: -100), .open)
        XCTAssertEqual(offset(of: swipe), -84)
    }

    func test_cancelledSwipe_neverDeletes_andReturnsTheRowToWhereItStood() {
        var closed = makeSwipe()
        closed.follow(-300)
        XCTAssertEqual(closed.settle(at: 0), .close)
        assertAtRest(closed)

        var open = makeSwipe(isOpen: true)
        open.follow(-300)
        XCTAssertEqual(open.settle(at: 0), .open)
        XCTAssertEqual(offset(of: open), -84)
    }

    func test_returnedRow_hasNoOffsetAndNoStretchedButton_afterEitherWayOfDeleting() {
        var byFullSwipe = makeSwipe()
        byFullSwipe.follow(-300)
        byFullSwipe.settle(at: -300)
        byFullSwipe.close()
        assertAtRest(byFullSwipe)

        var byButton = makeSwipe(isOpen: true)
        byButton.leave()
        byButton.close()
        assertAtRest(byButton)
    }
}
