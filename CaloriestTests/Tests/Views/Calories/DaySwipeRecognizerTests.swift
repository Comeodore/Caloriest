import SwiftUI
import UIKit
import XCTest
@testable import Caloriest

@MainActor
final class DaySwipeRecognizerTests: BaseTestCase {

    private enum Outcome: Equatable {
        case turned(Int)
        case cancelled
    }

    private final class Pan: UIPanGestureRecognizer {
        var distance: CGFloat = 0
        var speed: CGPoint = .zero
        private var phase: UIGestureRecognizer.State = .possible

        override var state: UIGestureRecognizer.State {
            get { phase }
            set { phase = newValue }
        }

        override func translation(in _: UIView?) -> CGPoint {
            CGPoint(x: distance, y: 0)
        }

        override func velocity(in _: UIView?) -> CGPoint {
            speed
        }
    }

    private var window: UIWindow!

    override func tearDownWithError() throws {
        window?.rootViewController = nil
        window?.isHidden = true
        window = nil
        try super.tearDownWithError()
    }

    private func outcomes(distance: CGFloat, speed: CGFloat) -> [Outcome] {
        var outcomes: [Outcome] = []
        let coordinator = DaySwipeRecognizer(
            onDrag: { _ in },
            onSwipe: { outcomes.append(.turned($0)) },
            onCancel: { outcomes.append(.cancelled) }
        ).makeCoordinator()
        let pan = Pan()
        pan.distance = distance
        pan.speed = CGPoint(x: speed, y: 0)
        pan.state = .ended
        coordinator.handlePan(pan)
        return outcomes
    }

    private func begins(x: CGFloat, y: CGFloat) -> Bool {
        let coordinator = DaySwipeRecognizer(onDrag: { _ in }, onSwipe: { _ in }, onCancel: {}).makeCoordinator()
        let pan = Pan()
        pan.speed = CGPoint(x: x, y: y)
        return coordinator.gestureRecognizerShouldBegin(pan)
    }

    func test_aLongDrag_turnsTheDay_leftToTheNext_rightToThePrevious() {
        XCTAssertEqual(outcomes(distance: -60, speed: 0), [.turned(1)])
        XCTAssertEqual(outcomes(distance: 60, speed: 0), [.turned(-1)])
    }

    func test_aShortSlowDrag_turnsNothing() {
        XCTAssertEqual(outcomes(distance: -59, speed: -499), [.cancelled])
        XCTAssertEqual(outcomes(distance: 59, speed: 499), [.cancelled])
    }

    func test_aShortQuickDrag_turnsTheDay() {
        XCTAssertEqual(outcomes(distance: -20, speed: -501), [.turned(1)])
        XCTAssertEqual(outcomes(distance: 20, speed: 501), [.turned(-1)])
    }

    func test_aFlickWithoutDistance_turnsTheDayByItsSpeed() {
        XCTAssertEqual(outcomes(distance: 0, speed: -501), [.turned(1)])
        XCTAssertEqual(outcomes(distance: 0, speed: 501), [.turned(-1)])
    }

    func test_aDragThrownBack_turnsNothing() {
        XCTAssertEqual(outcomes(distance: -120, speed: 600), [.cancelled])
        XCTAssertEqual(outcomes(distance: 120, speed: -600), [.cancelled])
    }

    func test_begins_onlyWhenTheMovementIsClearlySideways() {
        XCTAssertTrue(begins(x: 151, y: 100))
        XCTAssertTrue(begins(x: -151, y: -100))
        XCTAssertFalse(begins(x: 149, y: 100))
        XCTAssertFalse(begins(x: -149, y: 100))
        XCTAssertFalse(begins(x: 0, y: 300))
    }

    func test_aTouchOnTheRows_isRefused_anyOtherIsTaken() throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        window = UIWindow(windowScene: scene)
        let screen = VStack(spacing: 0) {
            Color.clear.frame(height: 100)
            Color.clear.frame(height: 150).background(SwipeableRowsArea())
            Color.clear.frame(height: 50)
            Color.clear.frame(height: 150).background(SwipeableRowsArea())
            Spacer(minLength: 0)
        }
        .ignoresSafeArea()
        window.rootViewController = UIHostingController(rootView: screen)
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        let coordinator = DaySwipeRecognizer(onDrag: { _ in }, onSwipe: { _ in }, onCancel: {}).makeCoordinator()
        let recognizer = UIPanGestureRecognizer()
        window.addGestureRecognizer(recognizer)

        let points: [(y: CGFloat, isTaken: Bool)] = [
            (50, true), (101, false), (249, false), (275, true), (301, false), (449, false), (500, true)
        ]
        for (y, isTaken) in points {
            let touch = PlacedTouch()
            touch.pointInWindow = CGPoint(x: window.bounds.midX, y: y)
            XCTAssertEqual(coordinator.gestureRecognizer(recognizer, shouldReceive: touch), isTaken, "y \(y)")
        }
    }
}
