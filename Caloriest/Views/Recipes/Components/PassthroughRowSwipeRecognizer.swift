import SwiftUI
import UIKit

@MainActor
struct PassthroughRowSwipeRecognizer: UIViewRepresentable {

    let onChanged: (CGFloat) -> Void
    let onEnded: (CGFloat, CGFloat) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onChanged: onChanged, onEnded: onEnded)
    }

    func makeUIView(context: Context) -> PassthroughAnchorView {
        let recognizer = SidewaysPanRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handlePan(_:))
        )
        recognizer.delegate = context.coordinator
        recognizer.onTouchGone = context.coordinator.handleTouchGone
        let view = PassthroughAnchorView(recognizer: recognizer)
        context.coordinator.anchorView = view
        return view
    }

    func updateUIView(_ uiView: PassthroughAnchorView, context: Context) {
        context.coordinator.onChanged = onChanged
        context.coordinator.onEnded = onEnded
    }

    static func dismantleUIView(_ uiView: PassthroughAnchorView, coordinator: Coordinator) {
        uiView.detachRecognizer()
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {

        var onChanged: (CGFloat) -> Void
        var onEnded: (CGFloat, CGFloat) -> Void
        weak var anchorView: PassthroughAnchorView?

        private weak var lockedScrollView: UIScrollView?

        init(onChanged: @escaping (CGFloat) -> Void, onEnded: @escaping (CGFloat, CGFloat) -> Void) {
            self.onChanged = onChanged
            self.onEnded = onEnded
        }

        @objc
        func handlePan(_ recognizer: SidewaysPanRecognizer) {
            guard !recognizer.isOver else { return }
            let travel = SwipeGeometry.travel(from: recognizer.touchDown.x, to: recognizer.location(in: nil).x)
            switch recognizer.state {
            case .began:
                lockEnclosingScroll()
                onChanged(travel)
            case .changed:
                onChanged(travel)
            case .ended:
                recognizer.isOver = true
                unlockEnclosingScroll()
                onEnded(travel, recognizer.velocity(in: recognizer.view).x)
            case .cancelled, .failed:
                recognizer.isOver = true
                unlockEnclosingScroll()
                onEnded(0, 0)
            default:
                break
            }
        }

        func handleTouchGone(_ recognizer: SidewaysPanRecognizer) {
            guard !recognizer.isOver else { return }
            recognizer.isOver = true
            if let touchUp = recognizer.touchUp {
                handleFlick(from: recognizer.touchDown, to: touchUp, duration: recognizer.duration)
            } else if lockedScrollView != nil {
                unlockEnclosingScroll()
                onEnded(0, 0)
            }
        }

        func handleFlick(from start: CGPoint, to end: CGPoint, duration: TimeInterval) {
            let hasBegun = lockedScrollView != nil
            unlockEnclosingScroll()
            guard hasBegun || isSwipe(from: start, to: end) else { return }
            onEnded(SwipeGeometry.travel(from: start.x, to: end.x), (end.x - start.x) / max(duration, 0.001))
        }

        private func isSwipe(from start: CGPoint, to end: CGPoint) -> Bool {
            guard let anchor = anchorView,
                  anchor.bounds.contains(anchor.convert(start, from: nil)) else { return false }
            return abs(end.x - start.x) > abs(end.y - start.y) * SwipeGeometry.sidewaysRatio
                && SwipeGeometry.travel(from: start.x, to: end.x) != 0
        }

        private func lockEnclosingScroll() {
            var ancestor = anchorView?.superview
            while let current = ancestor {
                if let scrollView = current as? UIScrollView {
                    scrollView.isScrollEnabled = false
                    lockedScrollView = scrollView
                    return
                }
                ancestor = current.superview
            }
        }

        private func unlockEnclosingScroll() {
            guard let scrollView = lockedScrollView else { return }
            scrollView.isScrollEnabled = true
            lockedScrollView = nil
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            guard let anchor = anchorView, anchor.window != nil else { return false }
            let locationInAnchor = pan.location(in: anchor)
            guard anchor.bounds.insetBy(dx: -2, dy: -2).contains(locationInAnchor) else { return false }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y) * SwipeGeometry.sidewaysRatio
        }
    }
}

class SidewaysPanRecognizer: UIPanGestureRecognizer {

    var onTouchGone: ((SidewaysPanRecognizer) -> Void)?
    var isOver = false
    private(set) var touchDown: CGPoint = .zero
    private(set) var touchUp: CGPoint?
    private(set) var duration: TimeInterval = 0

    private weak var finger: UITouch?
    private var touchDownTime: TimeInterval = 0
    private var touchCount = 0

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        if numberOfTouches == 0, let touch = touches.first {
            finger = touch
            touchDown = touch.location(in: nil)
            touchDownTime = touch.timestamp
            touchUp = nil
            touchCount += 1
            isOver = false
        }
        super.touchesBegan(touches, with: event)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        if let finger, touches.contains(finger), [.possible, .began, .changed].contains(state) {
            touchUp = finger.location(in: nil)
            duration = finger.timestamp - touchDownTime
        }
        super.touchesEnded(touches, with: event)
        reportTouchGone()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesCancelled(touches, with: event)
        reportTouchGone()
    }

    override func reset() {
        super.reset()
        reportTouchGone()
    }

    private func reportTouchGone() {
        let gone = touchCount
        Task { @MainActor in
            guard gone == self.touchCount else { return }
            self.onTouchGone?(self)
        }
    }
}

@MainActor
final class PassthroughAnchorView: UIView {

    private let recognizer: UIGestureRecognizer
    private weak var hostView: UIView?

    init(recognizer: UIGestureRecognizer) {
        self.recognizer = recognizer
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else {
            detachRecognizer()
            return
        }
        guard hostView == nil else { return }
        guard let target = recognizerHostCandidate() else { return }
        target.addGestureRecognizer(recognizer)
        hostView = target
    }

    func detachRecognizer() {
        hostView?.removeGestureRecognizer(recognizer)
        hostView = nil
    }

    private func recognizerHostCandidate() -> UIView? {
        var ancestor = superview
        var fallback = superview
        while let current = ancestor {
            if current is UIScrollView {
                return current
            }
            fallback = current
            ancestor = current.superview
        }
        return fallback
    }
}
