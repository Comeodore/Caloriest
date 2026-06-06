import XCTest
@testable import Caloriest

@MainActor
final class SwipeGeometryTests: BaseTestCase {

    func test_visibleOffset_closedNoDrag_returnsZero() {
        XCTContext.runActivity(named: "base=0 drag=0: combined=0, no rubber, min(0,0)=0") { _ in
            let result = SwipeGeometry.visibleOffset(base: 0, drag: 0)
            XCTAssertEqual(result, 0, accuracy: 0.001)
        }
    }

    func test_visibleOffset_closedDragWithinReveal_returnsExactDelta() {
        XCTContext.runActivity(named: "base=0 drag=-50: combined=-50 < -92 false, min(0,-50)=-50") { _ in
            let result = SwipeGeometry.visibleOffset(base: 0, drag: -50)
            XCTAssertEqual(result, -50, accuracy: 0.001)
        }
    }

    func test_visibleOffset_closedDragExactlyAtReveal_returnsNegativeReveal() {
        XCTContext.runActivity(named: "base=0 drag=-92: combined=-92, -92 < -92 is false, min(0,-92)=-92") { _ in
            let result = SwipeGeometry.visibleOffset(base: 0, drag: -92)
            XCTAssertEqual(result, -92, accuracy: 0.001)
        }
    }

    func test_visibleOffset_closedDragPastReveal_appliesRubberBand() {
        XCTContext.runActivity(named: "base=0 drag=-150: beyond=58, 58*0.14=8.12 < 14, result=-92-8.12=-100.12") { _ in
            let result = SwipeGeometry.visibleOffset(base: 0, drag: -150)
            XCTAssertEqual(result, -100.12, accuracy: 0.01)
        }
    }

    func test_visibleOffset_closedDragFarPastReveal_capsRubberBandAtOver() {
        XCTContext.runActivity(named: "base=0 drag=-300: beyond=208, 208*0.14=29.12 capped at 14, result=-92-14=-106") { _ in
            let result = SwipeGeometry.visibleOffset(base: 0, drag: -300)
            XCTAssertEqual(result, -106, accuracy: 0.001)
        }
    }

    func test_visibleOffset_positiveOrZeroDragFromClosed_clampedToZero() {
        XCTContext.runActivity(named: "base=0 drag=+40: combined=40, min(0,40)=0") { _ in
            let closedResult = SwipeGeometry.visibleOffset(base: 0, drag: 40)
            XCTAssertEqual(closedResult, 0, accuracy: 0.001)
        }
        XCTContext.runActivity(named: "base=-92 drag=+200: combined=108, min(0,108)=0") { _ in
            let revealedResult = SwipeGeometry.visibleOffset(base: -92, drag: 200)
            XCTAssertEqual(revealedResult, 0, accuracy: 0.001)
        }
    }

    func test_visibleOffset_partiallyClosingFromRevealedBase_returnsPartialOffset() {
        XCTContext.runActivity(named: "base=-92 drag=+50: combined=-42, -42 < -92 false, min(0,-42)=-42") { _ in
            let result = SwipeGeometry.visibleOffset(base: -92, drag: 50)
            XCTAssertEqual(result, -42, accuracy: 0.001)
        }
    }

    func test_revealForOffset_fullyRevealedOffset_returns92() {
        XCTContext.runActivity(named: "max(0, -(-92)) = 92") { _ in
            let result = SwipeGeometry.reveal(forOffset: -92)
            XCTAssertEqual(result, 92, accuracy: 0.001)
        }
    }

    func test_revealForOffset_closedOffset_returnsZero() {
        XCTContext.runActivity(named: "max(0, -(0)) = 0") { _ in
            let result = SwipeGeometry.reveal(forOffset: 0)
            XCTAssertEqual(result, 0, accuracy: 0.001)
        }
    }

    func test_revealForOffset_positiveOffset_returnsZero() {
        XCTContext.runActivity(named: "max(0, -(+10)) = max(0, -10) = 0") { _ in
            let result = SwipeGeometry.reveal(forOffset: 10)
            XCTAssertEqual(result, 0, accuracy: 0.001)
        }
    }

    func test_actionContentOpacity_zeroReveal_returnsZero() {
        XCTContext.runActivity(named: "min(1, 0/(92*0.55)) = 0") { _ in
            let result = SwipeGeometry.actionContentOpacity(reveal: 0)
            XCTAssertEqual(result, 0, accuracy: 0.001)
        }
    }

    func test_actionContentOpacity_revealAtFullThreshold_returnsOne() {
        XCTContext.runActivity(named: "reveal=92*0.55=50.6: min(1, 50.6/50.6) = 1.0") { _ in
            let threshold: CGFloat = 92 * 0.55
            let result = SwipeGeometry.actionContentOpacity(reveal: threshold)
            XCTAssertEqual(result, 1.0, accuracy: 0.001)
        }
    }

    func test_actionContentOpacity_fullReveal_clampedToOne() {
        XCTContext.runActivity(named: "reveal=92: 92/(92*0.55)=1.818, min(1,1.818)=1.0") { _ in
            let result = SwipeGeometry.actionContentOpacity(reveal: 92)
            XCTAssertEqual(result, 1.0, accuracy: 0.001)
        }
    }

    func test_actionContentOpacity_halfThreshold_returnsHalf() {
        XCTContext.runActivity(named: "reveal=25.3: 25.3/(92*0.55)=25.3/50.6=0.5") { _ in
            let result = SwipeGeometry.actionContentOpacity(reveal: 25.3)
            XCTAssertEqual(result, 0.5, accuracy: 0.01)
        }
    }

    func test_settlesOpen_dragExactlyAtSnap_returnsTrue() {
        XCTContext.runActivity(named: "-38 <= -38 is true (inclusive boundary)") { _ in
            XCTAssertTrue(SwipeGeometry.settlesOpen(drag: -38))
        }
    }

    func test_settlesOpen_dragOneShortOfSnap_returnsFalse() {
        XCTContext.runActivity(named: "-37 <= -38 is false") { _ in
            XCTAssertFalse(SwipeGeometry.settlesOpen(drag: -37))
        }
    }

    func test_settlesOpen_fullyRevealedDrag_returnsTrue() {
        XCTContext.runActivity(named: "-92 <= -38 is true") { _ in
            XCTAssertTrue(SwipeGeometry.settlesOpen(drag: -92))
        }
    }

    func test_settlesOpen_zeroDrag_returnsFalse() {
        XCTContext.runActivity(named: "0 <= -38 is false") { _ in
            XCTAssertFalse(SwipeGeometry.settlesOpen(drag: 0))
        }
    }
}
