import SwiftUI
import UIKit
import XCTest
@testable import Caloriest

@MainActor
final class RowSwipeRecognizerTests: BaseTestCase {

    private struct End: Equatable {
        let travel: CGFloat
        let speed: CGFloat
    }

    private final class PlacedPan: SidewaysPanRecognizer {
        var fingerX: CGFloat = 0
        var speed: CGFloat = 0
        private var phase: UIGestureRecognizer.State = .possible

        override var state: UIGestureRecognizer.State {
            get { phase }
            set { phase = newValue }
        }

        override func location(in _: UIView?) -> CGPoint {
            CGPoint(x: fingerX, y: 0)
        }

        override func velocity(in _: UIView?) -> CGPoint {
            CGPoint(x: speed, y: 0)
        }
    }

    private var window: UIWindow!
    private var list: UIScrollView!
    private var row: PassthroughAnchorView!
    private var travels: [CGFloat] = []
    private var ends: [End] = []

    override func setUpWithError() throws {
        try super.setUpWithError()
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        window = UIWindow(windowScene: scene)
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        list = UIScrollView(frame: CGRect(x: 0, y: 200, width: 400, height: 300))
        row = PassthroughAnchorView(recognizer: UIPanGestureRecognizer())
        row.frame = CGRect(x: 0, y: 60, width: 400, height: 60)
        window.rootViewController?.view.addSubview(list)
        list.addSubview(row)
    }

    override func tearDownWithError() throws {
        window.isHidden = true
        row = nil
        list = nil
        window = nil
        try super.tearDownWithError()
    }

    private func makeRowCoordinator() -> PassthroughRowSwipeRecognizer.Coordinator {
        let coordinator = PassthroughRowSwipeRecognizer(
            onChanged: { self.travels.append($0) },
            onEnded: { self.ends.append(End(travel: $0, speed: $1)) }
        ).makeCoordinator()
        coordinator.anchorView = row
        return coordinator
    }

    func test_swipeThatBeginsAndEndsInOneFrame_isActedOn() throws {
        makeRowCoordinator().handleFlick(from: CGPoint(x: 300, y: 290), to: CGPoint(x: 200, y: 290), duration: 0.02)

        let end = try XCTUnwrap(ends.first)
        XCTAssertEqual(ends.count, 1)
        XCTAssertEqual(end.travel, -90)
        XCTAssertEqual(end.speed, -5000, accuracy: 0.001)
        XCTAssertEqual(SwipeGeometry.release(travel: end.travel, speed: end.speed, width: 400, isOpen: false), .open)
    }

    func test_oneFrameMovement_thatIsNoSwipeOnThisRow_isLeftAlone() {
        let coordinator = makeRowCoordinator()
        coordinator.handleFlick(from: CGPoint(x: 300, y: 340), to: CGPoint(x: 200, y: 340), duration: 0.02)
        coordinator.handleFlick(from: CGPoint(x: 300, y: 290), to: CGPoint(x: 260, y: 230), duration: 0.02)
        coordinator.handleFlick(from: CGPoint(x: 300, y: 290), to: CGPoint(x: 295, y: 290), duration: 0.02)
        XCTAssertEqual(ends, [])
    }

    private func send(
        _ state: UIGestureRecognizer.State,
        of pan: SidewaysPanRecognizer,
        to coordinator: PassthroughRowSwipeRecognizer.Coordinator,
        line: UInt = #line
    ) {
        pan.state = state
        XCTAssertEqual(pan.state, state, "the recogniser did not take the state", line: line)
        coordinator.handlePan(pan)
    }

    private func makeTouch() -> PlacedTouch {
        let touch = PlacedTouch()
        touch.pointInWindow = CGPoint(x: 300, y: 290)
        return touch
    }

    func test_swipeTheSystemEnds_isSettledOnce() {
        for state in [UIGestureRecognizer.State.ended, .cancelled] {
            travels = []
            ends = []
            let coordinator = makeRowCoordinator()
            let pan = PlacedPan()
            send(.began, of: pan, to: coordinator)
            XCTAssertFalse(list.isScrollEnabled)
            send(state, of: pan, to: coordinator)
            coordinator.handleTouchGone(pan)
            coordinator.handlePan(pan)

            XCTAssertEqual(travels.count, 1, "state \(state.rawValue)")
            XCTAssertEqual(ends.count, 1, "state \(state.rawValue)")
            XCTAssertTrue(list.isScrollEnabled, "state \(state.rawValue)")
        }
    }

    func test_swipeTheSystemTakesAway_isSettledAsIfItNeverMoved() {
        let coordinator = makeRowCoordinator()
        let pan = PlacedPan()
        send(.began, of: pan, to: coordinator)
        send(.cancelled, of: pan, to: coordinator)

        XCTAssertEqual(ends, [End(travel: 0, speed: 0)])
    }

    func test_swipeTheSystemNeverEnds_isSettledOnce_whenTheFingerIsGone() {
        let coordinator = makeRowCoordinator()
        let pan = PlacedPan()
        send(.began, of: pan, to: coordinator)
        coordinator.handleTouchGone(pan)
        coordinator.handleTouchGone(pan)
        send(.changed, of: pan, to: coordinator)
        send(.ended, of: pan, to: coordinator)

        XCTAssertEqual(travels.count, 1)
        XCTAssertEqual(ends, [End(travel: 0, speed: 0)])
        XCTAssertTrue(list.isScrollEnabled)
    }

    func test_swipeBroughtBackToItsStart_isSettledOnce_evenWhenTheSystemNeverEndsIt() {
        let coordinator = makeRowCoordinator()
        let pan = PlacedPan()
        let touch = makeTouch()
        pan.touchesBegan([touch], with: UIEvent())
        send(.began, of: pan, to: coordinator)
        pan.touchesEnded([touch], with: UIEvent())
        coordinator.handleTouchGone(pan)
        coordinator.handleTouchGone(pan)

        XCTAssertEqual(ends, [End(travel: 0, speed: 0)])
        XCTAssertTrue(list.isScrollEnabled)
    }

    func test_swipeTheSystemEnds_isSettledWithItsTravelAndSpeed() {
        let coordinator = makeRowCoordinator()
        let pan = PlacedPan()
        pan.fingerX = -30
        send(.began, of: pan, to: coordinator)
        pan.fingerX = -60
        send(.changed, of: pan, to: coordinator)
        pan.fingerX = -100
        pan.speed = -300
        send(.ended, of: pan, to: coordinator)

        XCTAssertEqual(travels, [-20, -50])
        XCTAssertEqual(ends, [End(travel: -90, speed: -300)])
    }

    func test_swipeThatFails_isSettledOnce_asIfItNeverMoved() {
        let coordinator = makeRowCoordinator()
        let pan = PlacedPan()
        pan.fingerX = -100
        pan.speed = -3000
        send(.began, of: pan, to: coordinator)
        send(.failed, of: pan, to: coordinator)
        coordinator.handleTouchGone(pan)
        send(.ended, of: pan, to: coordinator)

        XCTAssertEqual(ends, [End(travel: 0, speed: 0)])
        XCTAssertTrue(list.isScrollEnabled)
    }

    func test_quickFlick_isSettledOnce_andTheLateEventsOfTheSystemMoveNothing() {
        let coordinator = makeRowCoordinator()
        let pan = PlacedPan()
        let touch = makeTouch()
        pan.touchesBegan([touch], with: UIEvent())
        touch.pointInWindow.x = 200
        pan.touchesEnded([touch], with: UIEvent())
        coordinator.handleTouchGone(pan)
        XCTAssertEqual(ends.map(\.travel), [-90])

        pan.fingerX = 200
        pan.speed = -5000
        for state in [UIGestureRecognizer.State.began, .changed, .ended] {
            send(state, of: pan, to: coordinator)
        }
        coordinator.handleTouchGone(pan)

        XCTAssertEqual(travels, [])
        XCTAssertEqual(ends.map(\.travel), [-90])
        XCTAssertTrue(list.isScrollEnabled)
    }

    func test_lateEvents_afterTheFingerIsGone_doNotMoveTheRow() {
        let coordinator = makeRowCoordinator()
        let pan = PlacedPan()
        coordinator.handleTouchGone(pan)
        for state in [UIGestureRecognizer.State.began, .changed, .ended] {
            send(state, of: pan, to: coordinator)
        }

        XCTAssertEqual(travels, [])
        XCTAssertEqual(ends, [])
        XCTAssertTrue(list.isScrollEnabled)
    }

    func test_afterATouchSettledByTheMissingFinger_theNextSwipeWorksAgain() {
        let coordinator = makeRowCoordinator()
        let pan = PlacedPan()
        coordinator.handleTouchGone(pan)

        pan.touchesBegan([makeTouch()], with: UIEvent())
        send(.began, of: pan, to: coordinator)
        send(.ended, of: pan, to: coordinator)

        XCTAssertEqual(travels.count, 1)
        XCTAssertEqual(ends.count, 1)
    }

    func test_afterATouchSettledByTheSystem_theNextTouchIsSettledAgain() {
        for state in [UIGestureRecognizer.State.ended, .cancelled] {
            ends = []
            let coordinator = makeRowCoordinator()
            let pan = PlacedPan()
            send(.began, of: pan, to: coordinator)
            send(state, of: pan, to: coordinator)

            pan.touchesBegan([makeTouch()], with: UIEvent())
            coordinator.handlePan(pan)

            XCTAssertEqual(ends.count, 2, "state \(state.rawValue)")
        }
    }

    private func makeOutsideCoordinator(onTouch: @escaping () -> Void = {}) -> TouchOutsideRecognizer.Coordinator {
        let coordinator = TouchOutsideRecognizer(onTouch: onTouch).makeCoordinator()
        coordinator.anchorView = row
        return coordinator
    }

    func test_whileARowIsOpen_onlyTouchesOutsideItCloseIt() {
        let coordinator = makeOutsideCoordinator()
        let points: [(y: CGFloat, closes: Bool)] = [(259, true), (261, false), (319, false), (321, true), (600, true)]
        for (y, closes) in points {
            let touch = PlacedTouch()
            touch.pointInWindow = CGPoint(x: 360, y: y)
            XCTAssertEqual(coordinator.gestureRecognizer(UIGestureRecognizer(), shouldReceive: touch), closes, "y \(y)")
        }
    }

    func test_touchThatClosesARow_holdsBackTaps_butNotScrollingOrAnotherSwipe() {
        let coordinator = makeOutsideCoordinator()
        let touch = UIGestureRecognizer()
        XCTAssertTrue(coordinator.gestureRecognizer(touch, shouldBeRequiredToFailBy: UITapGestureRecognizer()))
        XCTAssertFalse(coordinator.gestureRecognizer(touch, shouldBeRequiredToFailBy: UIPanGestureRecognizer()))
        XCTAssertFalse(coordinator.gestureRecognizer(touch, shouldRecognizeSimultaneouslyWith: UITapGestureRecognizer()))
        XCTAssertTrue(coordinator.gestureRecognizer(touch, shouldRecognizeSimultaneouslyWith: UIPanGestureRecognizer()))
    }
}
