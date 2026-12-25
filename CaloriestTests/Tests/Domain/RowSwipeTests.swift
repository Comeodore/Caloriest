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

    func test_shortSwipe_closesAgain() {
        var swipe = makeSwipe()
        swipe.settle(at: -16)
        assertAtRest(swipe)
    }

    func test_longSwipe_leavesTheRowOpen_byTheWidthOfTheButton() {
        var swipe = makeSwipe()
        swipe.follow(-60)
        XCTAssertEqual(swipe.offset, -60, "The row follows the finger")
        swipe.settle(at: -60)
        XCTAssertTrue(swipe.isOpen)
        XCTAssertEqual(swipe.offset, -84)
    }

    func test_openRow_closes_whenItIsPulledBack() {
        var swipe = makeSwipe(isOpen: true)
        swipe.follow(40)
        XCTAssertEqual(swipe.offset, -44, "The finger moves the row from where it stands")
        swipe.settle(at: 60)
        assertAtRest(swipe)
    }

    func test_close_forgetsTheFingerToo() {
        var swipe = makeSwipe(isOpen: true)
        swipe.follow(-10)
        swipe.close()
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
        XCTAssertEqual(before.offset, -84)
    }

    func test_fullSwipe_draggedBackBeforeLettingGo_doesNotDelete() {
        var swipe = makeSwipe()
        swipe.follow(-300)
        swipe.follow(-100)
        XCTAssertFalse(swipe.isStretched)
        XCTAssertEqual(swipe.settle(at: -100), .open)
        XCTAssertEqual(swipe.offset, -84)
    }

    func test_fullSwipe_draggedBack_putsTheRowUnderTheFingerAgain() {
        var swipe = makeSwipe()
        swipe.follow(-300)
        swipe.follow(-100)
        XCTAssertEqual(swipe.offset, -100)
    }

    func test_hardThrowPastTheLine_onlyOpens() {
        var swipe = makeSwipe()
        swipe.follow(-300)
        XCTAssertEqual(swipe.settle(at: -300, speed: -2000), .open)
        XCTAssertTrue(swipe.isOpen)
        XCTAssertFalse(swipe.isStretched)
        XCTAssertEqual(swipe.offset, -84)
    }

    func test_cancelledSwipe_neverDeletes_andReturnsTheRowToWhereItStood() {
        var closed = makeSwipe()
        closed.follow(-300)
        XCTAssertEqual(closed.settle(at: 0), .close)
        assertAtRest(closed)

        var open = makeSwipe(isOpen: true)
        open.follow(-300)
        XCTAssertEqual(open.settle(at: 0), .open)
        XCTAssertEqual(open.offset, -84)
    }

    func test_everyRelease_leavesTheRowClosedOrOpen_orDeletesIt() {
        for isOpen in [false, true] {
            for travel in stride(from: CGFloat(-400), through: 200, by: 7) {
                for speed: CGFloat in [-6000, -2000, -1999, -500, -499, 0, 499, 500, 6000] {
                    var swipe = makeSwipe(isOpen: isOpen)
                    swipe.follow(travel)
                    let release = swipe.settle(at: travel, speed: speed)
                    let name = "open \(isOpen), travel \(travel), speed \(speed)"
                    switch release {
                    case .close:
                        assertAtRest(swipe, name)
                    case .open:
                        XCTAssertTrue(swipe.isOpen, name)
                        XCTAssertFalse(swipe.isStretched, name)
                        XCTAssertEqual(swipe.offset, -84, name)
                    case .delete:
                        XCTAssertFalse(swipe.isOpen, name)
                    }
                }
            }
        }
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

    func test_crossingTheLine_isCountedOnce_inEachDirection() {
        var swipe = makeSwipe()
        let steps: [(travel: CGFloat, crossings: Int)] = [
            (-100, 0), (-279, 0), (-280, 1), (-281, 1), (-350, 1), (-280, 1), (-279, 2), (-200, 2), (-280, 3)
        ]
        for (travel, crossings) in steps {
            swipe.follow(travel)
            XCTAssertEqual(swipe.crossings, crossings, "\(travel)")
        }
        swipe.settle(at: -280)
        swipe.close()
        XCTAssertEqual(swipe.crossings, 3, "letting go and coming back give no haptic")
    }
}
